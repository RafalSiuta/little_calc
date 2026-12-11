import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/currency_model/currency.dart';
import '../utils/currency_logic/currency_logic.dart';
import 'rates_snapshot.dart';

class CurrenciesProvider extends ChangeNotifier {
  CurrenciesProvider({http.Client? client, Uri? snapshotUri})
    : _client = client ?? http.Client(),
      _snapshotUri = snapshotUri ?? _defaultSnapshotUri() {
    currencyLogic.addListener(_handleCurrencyLogicChange);
    loadCurrencies();
  }

  static const snapshotCacheKey = 'rates.snapshot.v1';
  static const _displayCurrencyKey = 'rates.displayCurrency';
  final http.Client _client;
  final Uri _snapshotUri;
  Future<void>? _pendingLoad;
  bool _disposed = false;
  bool _offline = false;
  String _displayCurrencyCode = 'PLN';

  static Uri _defaultSnapshotUri() {
    const configured = String.fromEnvironment('BIXCALC_API_URL');
    final host = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? '10.0.2.2'
        : '127.0.0.1';
    final base = configured.isEmpty ? 'http://$host:8000' : configured;
    return Uri.parse(base).resolve('/api/v1/snapshot');
  }

  static const List<int> supportedCurrencyDecimalPlaces = [2, 3, 4];
  final CurrencyLogic currencyLogic = CurrencyLogic();

  List<Currency> _instruments = [];
  Currency? _baseCurrency;
  Currency? _targetCurrency;
  bool _isLoading = false;
  String? _errorMessage;

  List<Currency> get instruments =>
      _instruments.where((item) => item.isAvailable).toList(growable: false);
  List<Currency> get currencies => instruments
      .where((item) => item.category == 'currency')
      .toList(growable: false);
  bool get isOffline => _offline;
  String get displayCurrencyCode => _displayCurrencyCode;
  Currency? get displayCurrency => findByCodeIso(_displayCurrencyCode);

  Future<void> setDisplayCurrency(String code) async {
    if (!currencies.any((item) => item.codeIso == code)) return;
    _displayCurrencyCode = code;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_displayCurrencyKey, code);
  }

  String priceInDisplayCurrency(Currency instrument) {
    final destination = displayCurrency;
    if (destination == null) return '—';
    return CurrencyLogic.conversion.convert(
          '1',
          instrument,
          destination,
          decimalPlaces: 8,
        ) ??
        '—';
  }

  Currency? get baseCurrency => _baseCurrency;
  Currency? get targetCurrency => _targetCurrency;
  CurrencyActiveDisplay get isActiveDisplay => currencyLogic.activeDisplay;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  int currencyDecimalPlaces() {
    return 4;
  }

  String formatCurrencyValue(String value) {
    final pln = findByCodeIso('PLN');
    if (pln == null) return value;
    final formatted = CurrencyLogic.conversion.convert(
      value,
      pln,
      pln,
      decimalPlaces: currencyDecimalPlaces(),
      fixed: true,
    );
    if (double.tryParse(formatted ?? '') == 0 &&
        (double.tryParse(value) ?? 0) != 0) {
      return value;
    }
    return formatted ?? value;
  }

  Future<void> loadCurrencies() => _pendingLoad ??= _loadCurrencies()
      .whenComplete(() => _pendingLoad = null);

  Future<void> _loadCurrencies() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      if (_disposed) return;
      _displayCurrencyCode = prefs.getString(_displayCurrencyKey) ?? 'PLN';
      final cached = prefs.getString(snapshotCacheKey);
      if (cached != null) {
        try {
          final cleaned = RatesSnapshot.withoutExpiredRows(cached);
          final snapshot = RatesSnapshot.decode(cleaned);
          if (_instruments.isEmpty) _setCurrencies(snapshot.instruments);
          if (cleaned != cached) {
            await prefs.setString(snapshotCacheKey, cleaned);
          }
        } catch (_) {
          await prefs.remove(snapshotCacheKey);
        }
      }
    } catch (_) {
      // Preferences can be unavailable while a network snapshot still works.
    }

    try {
      if (_disposed) return;
      final response = await _client
          .get(_snapshotUri)
          .timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) {
        throw StateError('HTTP ${response.statusCode}');
      }
      final body = RatesSnapshot.withoutExpiredRows(response.body);
      final snapshot = RatesSnapshot.decode(body);
      if (!snapshot.instruments.any((item) => item.codeIso != 'PLN')) {
        throw StateError('Empty rates snapshot');
      }
      if (_disposed) return;
      _offline = false;
      _setCurrencies(snapshot.instruments);
      try {
        await prefs?.setString(snapshotCacheKey, body);
      } catch (_) {
        // Keep the valid in-memory snapshot when disk is unavailable.
      }
    } catch (_) {
      _offline = _instruments.isNotEmpty;
      _errorMessage = 'rates.unavailable';
    } finally {
      _isLoading = false;
      if (!_disposed) notifyListeners();
    }
  }

  void setBaseCurrency(Currency currency) {
    if (_baseCurrency?.codeIso == currency.codeIso) {
      currencyLogic.setActiveDisplay(CurrencyActiveDisplay.base);
      return;
    }

    _baseCurrency = currency;
    _syncCurrencyLogic();
    currencyLogic.setActiveDisplay(CurrencyActiveDisplay.base);
    notifyListeners();
  }

  void setTargetCurrency(Currency currency) {
    if (_targetCurrency?.codeIso == currency.codeIso) {
      currencyLogic.setActiveDisplay(CurrencyActiveDisplay.target);
      return;
    }

    _targetCurrency = currency;
    _syncCurrencyLogic();
    currencyLogic.setActiveDisplay(CurrencyActiveDisplay.target);
    notifyListeners();
  }

  void swapCurrencies() {
    final base = _baseCurrency;
    final target = _targetCurrency;
    if (base == null || target == null) {
      return;
    }

    _baseCurrency = target;
    _targetCurrency = base;
    _syncCurrencyLogic();
    notifyListeners();
  }

  void toggleActiveDisplay({required bool next}) {
    currencyLogic.toggleActiveDisplay(next: next);
  }

  String valueForCurrency(Currency currency) {
    final source = currencyLogic.activeCurrency;
    if (source == null) return '—';
    return CurrencyLogic.conversion.convert(
          currencyLogic.activeInputDisplay,
          source,
          currency,
          decimalPlaces: currencyDecimalPlaces(),
          fixed: true,
        ) ??
        '—';
  }

  Currency? get selectedCurrency =>
      currencyLogic.activeDisplay == CurrencyActiveDisplay.target
      ? _targetCurrency
      : _baseCurrency;

  void selectCurrency(Currency currency) {
    if (currencyLogic.activeDisplay == CurrencyActiveDisplay.target) {
      setTargetCurrency(currency);
    } else {
      setBaseCurrency(currency);
    }
  }

  Currency? findByCodeIso(String codeIso) {
    for (final currency in instruments) {
      if (currency.codeIso == codeIso) {
        return currency;
      }
    }

    return null;
  }

  void _setCurrencies(List<Currency> currencies) {
    if (_disposed) return;
    final oldBase = _baseCurrency?.codeIso;
    final oldTarget = _targetCurrency?.codeIso;
    _instruments = List.unmodifiable(currencies);
    _baseCurrency =
        (oldBase == null ? null : findByCodeIso(oldBase)) ??
        findByCodeIso('USD') ??
        findByCodeIso('PLN');
    _targetCurrency =
        (oldTarget == null ? null : findByCodeIso(oldTarget)) ??
        findByCodeIso('PLN');
    _syncCurrencyLogic();
    notifyListeners();
  }

  void _syncCurrencyLogic() {
    final base = _baseCurrency;
    final target = _targetCurrency;
    if (base == null || target == null) {
      return;
    }

    currencyLogic.updateCurrencies(base: base, target: target);
  }

  void _handleCurrencyLogicChange() {
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _client.close();
    currencyLogic
      ..removeListener(_handleCurrencyLogicChange)
      ..dispose();
    super.dispose();
  }
}
