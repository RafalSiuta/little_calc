import 'package:bixcalc/providers/currencies_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/rates_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'converts any instrument pair and switches display currency offline',
    () async {
      SharedPreferences.setMockInitialValues({});
      var requests = 0;
      final online = CurrenciesProvider(
        client: MockClient((request) async {
          requests++;
          expect(request.url.path, '/api/v1/snapshot');
          return http.Response(fixtureSnapshot(), 200);
        }),
      );
      await online.loadCurrencies();
      final engine = online.currencyLogic;
      final gold = online.findByCodeIso('XAU')!;
      final bitcoin = online.findByCodeIso('BTC')!;
      final usd = online.findByCodeIso('USD')!;
      expect(engine.rateDisplay(usd, gold), '1 USD = 0.0004 XAU');
      expect(engine.rateDisplay(gold, bitcoin), '1 XAU = 0.0500 BTC');
      expect(engine.rateDisplay(bitcoin, gold), '1 BTC = 20.0000 XAU');
      await online.setDisplayCurrency('GBP');
      expect(online.priceInDisplayCurrency(gold), '2000');
      expect(requests, 1);
      online.dispose();

      final offline = CurrenciesProvider(
        client: MockClient((request) async {
          requests++;
          return http.Response('offline', 503);
        }),
      );
      await offline.loadCurrencies();
      expect(offline.isOffline, isTrue);
      expect(offline.displayCurrencyCode, 'GBP');
      expect(
        offline.priceInDisplayCurrency(offline.findByCodeIso('BTC')!),
        '40000',
      );
      await offline.setDisplayCurrency('USD');
      expect(
        offline.priceInDisplayCurrency(offline.findByCodeIso('XAU')!),
        '2500',
      );
      await offline.setDisplayCurrency('PLN');
      expect(
        offline.priceInDisplayCurrency(offline.findByCodeIso('XAU')!),
        '10000',
      );
      expect(requests, 2);
      offline.dispose();
    },
  );

  test('empty network snapshot leaves the last good cache usable', () async {
    SharedPreferences.setMockInitialValues({
      CurrenciesProvider.snapshotCacheKey: fixtureSnapshot(),
    });
    final provider = CurrenciesProvider(
      client: MockClient((_) async {
        return http.Response('{"base":"PLN","instruments":[]}', 200);
      }),
    );
    await provider.loadCurrencies();
    expect(provider.isOffline, isTrue);
    final rate = provider.findByCodeIso('XAU')!;
    expect(rate.effectiveDate, '2026-01-02');
    expect(rate.isStale, isTrue);
    provider.dispose();
  });
}
