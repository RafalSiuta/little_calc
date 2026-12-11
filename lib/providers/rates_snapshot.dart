import 'dart:convert';

import '../models/currency_model/currency.dart';
import '../utils/currency_logic/conversion_engine.dart';

class RatesSnapshot {
  const RatesSnapshot(this.instruments);

  final List<Currency> instruments;

  factory RatesSnapshot.decode(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    if (json['base'] != 'PLN') throw const FormatException('Expected PLN');
    final items = json['instruments'] as List<dynamic>;
    final instruments = <Currency>[];
    final symbols = <String>{};
    for (final item in items) {
      final row = item as Map<String, dynamic>;
      final code = row['symbol'] as String;
      final price = row['price'] as String;
      final category = row['category'] as String;
      final provider = row['provider'] as String;
      final unit = row['unit'] as String;
      if (!symbols.add(code) ||
          row['quote_currency'] != 'PLN' ||
          !const {'currency', 'metal', 'crypto'}.contains(category) ||
          !const {'one', 'troy_ounce'}.contains(unit) ||
          (category == 'metal') != (unit == 'troy_ounce') ||
          !ConversionEngine.isPositive(price)) {
        throw FormatException('Invalid instrument: $code');
      }
      final date = row['effective_date'] as String?;
      final fetched = row['fetched_at'] as String?;
      final expires = row['expires_at'] as String?;
      final purge = row['purge_after'] as String?;
      if (code != 'PLN' &&
          (date == null || fetched == null || expires == null)) {
        throw FormatException('Missing rate dates for $code');
      }
      final flag = row['flag_code'] as String?;
      instruments.add(
        Currency(
          id: '$category:$code',
          countryName: row['name'] as String,
          valueName: row['name'] as String,
          qty: 1,
          codeIso: code,
          symbol: code == 'PLN' ? 'zł' : code,
          flagImg: flag == null ? '' : 'flags_img/$flag.png',
          category: category,
          unit: unit,
          rateProvider: provider,
          effectiveDate: date,
          fetchedAt: fetched == null ? null : DateTime.parse(fetched),
          expiresAt: expires == null ? null : DateTime.parse(expires),
          purgeAfter: purge == null ? null : DateTime.parse(purge),
          currencyValues: [
            CurrencyValue(id: code, date: date ?? '', value: price),
          ],
        ),
      );
    }
    if (!symbols.contains('PLN')) {
      throw const FormatException('Missing PLN identity');
    }
    return RatesSnapshot(List.unmodifiable(instruments));
  }

  static String withoutExpiredRows(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    final rows = json['instruments'] as List<dynamic>;
    final now = DateTime.now();
    rows.removeWhere((item) {
      final purge = (item as Map<String, dynamic>)['purge_after'] as String?;
      return purge != null && !DateTime.parse(purge).isAfter(now);
    });
    return jsonEncode(json);
  }
}
