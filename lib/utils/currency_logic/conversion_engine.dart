import '../../models/currency_model/currency.dart';

class ConversionEngine {
  const ConversionEngine();

  String? convert(
    String amount,
    Currency source,
    Currency target, {
    int decimalPlaces = 10,
    bool fixed = false,
  }) {
    final input = _parse(amount);
    final from = _price(source);
    final to = _price(target);
    if (input == null || from == null || to == null) return null;

    final numerator = input.$1 * from.$1 * to.$2 * BigInt.from(target.qty);
    final denominator = input.$2 * from.$2 * to.$1 * BigInt.from(source.qty);
    final scale = BigInt.from(10).pow(decimalPlaces);
    final scaled = numerator.abs() * scale;
    final rounded =
        (scaled ~/ denominator) +
        ((scaled.remainder(denominator) * BigInt.two >= denominator)
            ? BigInt.one
            : BigInt.zero);
    final sign = numerator.isNegative && rounded != BigInt.zero ? '-' : '';
    if (decimalPlaces == 0) return '$sign$rounded';
    final whole = rounded ~/ scale;
    var decimal = rounded
        .remainder(scale)
        .toString()
        .padLeft(decimalPlaces, '0');
    if (!fixed) decimal = decimal.replaceFirst(RegExp(r'0+$'), '');
    return decimal.isEmpty ? '$sign$whole' : '$sign$whole.$decimal';
  }

  static bool isPositive(String value) {
    final parsed = _parse(value);
    return parsed != null && parsed.$1 > BigInt.zero;
  }

  (BigInt, BigInt)? _price(Currency instrument) {
    if (!instrument.isAvailable ||
        instrument.currencyValues.isEmpty ||
        instrument.qty <= 0) {
      return null;
    }
    final value = _parse(instrument.currencyValues.last.value);
    return value != null && value.$1 > BigInt.zero ? value : null;
  }

  static final _decimal = RegExp(
    r'^([+-]?)([0-9]+)(?:\.([0-9]*))?(?:[eE]([+-]?[0-9]+))?$',
  );

  static (BigInt, BigInt)? _parse(String text) {
    if (text.length > 200) return null;
    final match = _decimal.firstMatch(text.replaceAll(',', '.'));
    if (match == null) return null;
    final fraction = match[3] ?? '';
    final exponent = int.tryParse(match[4] ?? '0');
    if (exponent == null || exponent.abs() > 200) return null;
    final unscaled = BigInt.parse('${match[1]}${match[2]}$fraction');
    final shift = fraction.length - exponent;
    if (shift < 0) return (unscaled * BigInt.from(10).pow(-shift), BigInt.one);
    return (unscaled, BigInt.from(10).pow(shift));
  }
}
