import 'package:flutter/material.dart';

import '../../utils/internationalization/i18n_extension.dart';
import '../../models/currency_model/currency.dart';
import '../../utils/styles/dimensions/dimensions.dart';
import '../../utils/styles/theme.dart';

class CurrencyChoiceDisplay extends StatefulWidget {
  const CurrencyChoiceDisplay({
    Key? key,
    required this.currency,
    this.currencies = const [],
    required this.valueSymbol,
    required this.value,
    required this.label,
    this.isActive = false,
    this.onSelected,
    required this.onActivated,
  }) : super(key: key);

  final Currency currency;
  final List<Currency> currencies;
  final String valueSymbol;
  final String value;
  final String label;
  final bool isActive;
  final ValueChanged<Currency>? onSelected;
  final VoidCallback onActivated;

  @override
  State<CurrencyChoiceDisplay> createState() => _CurrencyChoiceDisplayState();
}

class _CurrencyChoiceDisplayState extends State<CurrencyChoiceDisplay> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.calcTheme;
    final canChoose = widget.isActive && widget.onSelected != null;
    final valueStyle = theme.numButtonNumberTextStyle.copyWith(
      color: widget.isActive ? theme.accent : theme.accent2,
    );
    final choice = _CurrencyChoice(
      currency: widget.currency,
      label: widget.label,
      showDropdown: canChoose,
    );
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: widget.onActivated,
        onHover: (hovered) => setState(() => _isHovered = hovered),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: _isHovered ? theme.accentFill : Colors.transparent,
            border: widget.isActive
                ? Border(
                    bottom: BorderSide(
                      color: theme.accent,
                      width: theme.borderThickness,
                    ),
                  )
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (!canChoose)
                Flexible(child: choice)
              else
                Flexible(
                  child: PopupMenuButton<Currency>(
                    color: theme.background,
                    tooltip: context.tr('actions.choose_currency'),
                    onSelected: widget.onSelected,
                    itemBuilder: (context) => [
                      for (final item in widget.currencies)
                        PopupMenuItem<Currency>(
                          value: item,
                          child: Row(
                            children: [
                              CurrencyFlag(currency: item),
                              const SizedBox(width: 8),
                              Text(
                                item.codeIso,
                                style: theme.settingsCardTextStyle,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  context.tr(
                                    'currency.countries.${item.codeIso}',
                                    fallback: item.countryName,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.settingsCardValueTextStyle,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                    child: choice,
                  ),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.end,
                    spacing: 10,
                    children: [
                      Text(widget.value, maxLines: 1, style: valueStyle, textAlign: TextAlign.end,),
                      if (widget.valueSymbol.isNotEmpty)
                        Text(
                          widget.valueSymbol,
                          maxLines: 1,
                          style: valueStyle, textAlign: TextAlign.end
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CurrencyFlag extends StatelessWidget {
  const CurrencyFlag({
    Key? key,
    required this.currency,
    this.width = 26,
    this.height = 16,
  }) : super(key: key);
  final Currency currency;
  final double width;
  final double height;

  static const _metalImages = {
    'XAG': 'Ag — srebro',
    'XAU': 'Au — złoto',
    'XCU': 'Cu — miedź',
    'XPD': 'Pd — palladium',
    'XPT': 'Pt — platyna',
    'XTI': 'Ti — tytan',
  };

  static const _cryptoImages = {
    'BTC': 'Bitcoin',
    'ETH': 'Ethereum',
    'LTC': 'Litecoin',
    'SOL': 'Solana',
    'USDT': 'Tether',
  };

  @override
  Widget build(BuildContext context) {
    final theme = context.calcTheme;
    final metal = _metalImages[currency.codeIso];
    final asset = switch (currency.category) {
      'metal' => metal == null ? '' : 'metals_img/$metal.png',
      'crypto' =>
        'crypto_img/${_cryptoImages[currency.codeIso] ?? 'Altcoin'}.png',
      _ => currency.flagImg,
    };
    final isFlag = currency.category == 'currency';

    if (!isFlag) {
      return SizedBox(
        width: width,
        height: height,
        child: asset.isEmpty
            ? Icon(Icons.diamond_outlined, size: height, color: theme.text)
            : Image.asset('assets/data/$asset', fit: BoxFit.contain),
      );
    }
    if (asset.isEmpty) return SizedBox(width: width, height: height);
    return Container(
      width: width,
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: theme.unselected),
      child: Image.asset(
        'assets/data/$asset',
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => ColoredBox(color: theme.unselected),
      ),
    );
  }
}

class _CurrencyChoice extends StatelessWidget {
  const _CurrencyChoice({
    required this.currency,
    required this.label,
    required this.showDropdown,
  });
  final Currency currency;
  final String label;
  final bool showDropdown;
  @override
  Widget build(BuildContext context) {
    final theme = context.calcTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CurrencyFlag(currency: currency),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                currency.codeIso,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.displaySmallTextStyle.copyWith(
                  color: theme.text,
                  fontSize: theme.numButtonNumberTextStyle.fontSize,
                ),
              ),
            ),
            if (showDropdown) ...[
              const SizedBox(width: 5),
              Icon(
                Icons.arrow_drop_down,
                color: theme.text,
                size: AppDimens.baseIconSize,
              ),
            ],
          ],
        ),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.displaySmallTextStyle.copyWith(color: theme.text),
        ),
      ],
    );
  }
}
