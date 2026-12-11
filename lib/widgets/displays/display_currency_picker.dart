import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/currencies_provider.dart';
import '../../utils/internationalization/i18n_extension.dart';

class DisplayCurrencyPicker extends StatelessWidget {
  const DisplayCurrencyPicker({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CurrenciesProvider>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: Text(context.tr('rates.display_currency'))),
            const SizedBox(width: 8),
            DropdownButton<String>(
              value: provider.displayCurrency?.codeIso,
              hint: Text(provider.displayCurrencyCode),
              items: [
                for (final item in provider.currencies)
                  DropdownMenuItem(
                    value: item.codeIso,
                    child: Text(item.codeIso),
                  ),
              ],
              onChanged: provider.currencies.isEmpty
                  ? null
                  : (code) {
                      if (code != null) provider.setDisplayCurrency(code);
                    },
            ),
          ],
        ),
        if (provider.displayCurrency == null && provider.instruments.isNotEmpty)
          Text(context.tr('rates.display_currency_unavailable')),
      ],
    );
  }
}
