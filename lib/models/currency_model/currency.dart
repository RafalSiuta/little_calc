enum CurrencyCategory { currency, metal, crypto }

class Currency {
  const Currency({
    required this.id,
    required this.countryName,
    required this.valueName,
    required this.qty,
    required this.codeIso,
    required this.symbol,
    required this.flagImg,
    required this.currencyValues,
    this.category = 'currency',
    this.unit = 'one',
    this.rateProvider,
    this.effectiveDate,
    this.fetchedAt,
    this.expiresAt,
    this.purgeAfter,
  });

  final String id;
  final String countryName;
  final String valueName;
  final int qty;
  final String codeIso;
  final String symbol;
  final String flagImg;
  final List<CurrencyValue> currencyValues;

  final String category;
  final String unit;
  final String? rateProvider;
  final String? effectiveDate;
  final DateTime? fetchedAt;
  final DateTime? expiresAt;
  final DateTime? purgeAfter;

  bool get isAvailable => purgeAfter?.isAfter(DateTime.now()) ?? true;
  bool get isStale => !(expiresAt?.isAfter(DateTime.now()) ?? true);

  factory Currency.fromJson(Map<String, dynamic> json) {
    return Currency(
      id: json['id'] as String? ?? '',
      countryName: json['country_name'] as String? ?? '',
      valueName: json['value_name'] as String? ?? '',
      qty: json['qty'] as int? ?? 1,
      codeIso: json['code_iso'] as String? ?? '',
      symbol: json['symbol'] as String? ?? '',
      flagImg: json['flag_img'] as String? ?? '',
      currencyValues: (json['currency_values'] as List<dynamic>? ?? [])
          .map((item) => CurrencyValue.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'country_name': countryName,
      'value_name': valueName,
      'qty': qty,
      'code_iso': codeIso,
      'symbol': symbol,
      'flag_img': flagImg,
      'currency_values': [for (final value in currencyValues) value.toJson()],
    };
  }
}

class CurrencyValue {
  const CurrencyValue({
    required this.id,
    required this.date,
    required this.value,
  });

  final String id;
  final String date;
  final String value;

  double get numericValue {
    return double.tryParse(value.replaceAll(',', '.')) ?? 0;
  }

  factory CurrencyValue.fromJson(Map<String, dynamic> json) {
    return CurrencyValue(
      id: json['id'] as String? ?? '',
      date: json['date'] as String? ?? '',
      value: json['value'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {'id': id, 'date': date, 'value': value};
  }
}
