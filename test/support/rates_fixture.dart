import 'dart:convert';

String fixtureSnapshot() => jsonEncode({
  'base': 'PLN',
  'instruments': [
    _rate('PLN', '1'),
    _rate('USD', '4'),
    _rate('GBP', '5'),
    _rate('XAU', '10000', category: 'metal'),
    _rate('BTC', '200000', category: 'crypto'),
  ],
});

Map<String, dynamic> _rate(
  String symbol,
  String price, {
  String category = 'currency',
}) => {
  'symbol': symbol,
  'name': symbol,
  'category': category,
  'price': price,
  'quote_currency': 'PLN',
  'unit': category == 'metal' ? 'troy_ounce' : 'one',
  'provider': symbol == 'PLN'
      ? 'identity'
      : category == 'currency'
      ? 'nbp'
      : 'frankfurter',
  'effective_date': symbol == 'PLN' ? null : '2026-01-02',
  'fetched_at': symbol == 'PLN' ? null : '2026-01-02T09:00:00Z',
  'expires_at': symbol == 'PLN' ? null : '2026-01-05T00:00:00Z',
};
