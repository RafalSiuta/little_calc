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
    for (final logic in _converters.values) {
      logic.addListener(notifyListeners);
    }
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
  final _converters = {
    for (final category in CurrencyCategory.values) category: CurrencyLogic(),
  };
  CurrencyCategory _conversionCategory = CurrencyCategory.currency;

  CurrencyCategory get conversionCategory => _conversionCategory;
  CurrencyLogic get currencyLogic => converterFor(_conversionCategory);
  CurrencyLogic converterFor(CurrencyCategory category) =>
      _converters[category]!;

  void selectConversionCategory(CurrencyCategory category) {
    if (category == _conversionCategory) return;
    _conversionCategory = category;
    notifyListeners();
  }

  List<Currency> _instruments = [];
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
    final target = findByCodeIso(code);
    if (target?.category != CurrencyCategory.currency.name) return;
    final previous = _displayCurrencyCode;
    _displayCurrencyCode = code;
    for (final category in [CurrencyCategory.metal, CurrencyCategory.crypto]) {
      final logic = converterFor(category);
      if (logic.targetCurrency?.codeIso == previous) {
        logic.updateCurrencies(base: logic.baseCurrency, target: target);
      }
    }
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

  Currency? get baseCurrency => currencyLogic.baseCurrency;
  Currency? get targetCurrency => currencyLogic.targetCurrency;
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
    currencyLogic.setBaseCurrency(currency);
  }

  void setTargetCurrency(Currency currency) {
    currencyLogic.setTargetCurrency(currency);
  }

  void swapCurrencies() {
    final base = baseCurrency;
    final target = targetCurrency;
    if (base == null || target == null) {
      return;
    }

    currencyLogic.updateCurrencies(base: target, target: base);
  }

  void toggleActiveDisplay({required bool next}) {
    currencyLogic.toggleActiveDisplay(next: next);
  }

  String valueForCurrency(Currency currency, {CurrencyCategory? category}) {
    final logic = converterFor(category ?? _conversionCategory);
    final source = logic.activeCurrency;
    if (source == null) return '—';
    return CurrencyLogic.conversion.convert(
          logic.activeInputDisplay,
          source,
          currency,
          decimalPlaces: currencyDecimalPlaces(),
          fixed: true,
        ) ??
        '—';
  }

  Currency? get selectedCurrency => currencyLogic.activeCurrency;

  void selectCurrency(Currency currency) {
    currencyLogic.selectCurrency(currency);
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
    _instruments = List.unmodifiable(currencies);
    final available = instruments;
    final byCode = {for (final item in available) item.codeIso: item};
    final pln = byCode['PLN'];
    for (final entry in _converters.entries) {
      final category = entry.key;
      final logic = entry.value;
      final isCurrency = category == CurrencyCategory.currency;
      final base =
          byCode[logic.baseCurrency?.codeIso] ??
          (isCurrency
              ? byCode['USD'] ?? pln
              : available
                    .where((item) => item.category == category.name)
                    .firstOrNull);
      final target =
          byCode[logic.targetCurrency?.codeIso] ??
          (isCurrency ? pln : byCode[_displayCurrencyCode] ?? pln);
      logic.updateCurrencies(base: base, target: target);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _client.close();
    for (final logic in _converters.values) {
      logic
        ..removeListener(notifyListeners)
        ..dispose();
    }
    super.dispose();
  }
}
