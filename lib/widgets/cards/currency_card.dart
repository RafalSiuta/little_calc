import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../utils/internationalization/i18n_extension.dart';
import '../../models/currency_model/currency.dart';
import '../../utils/custom_icons/bixcalc_icons.dart';
import '../../utils/styles/theme.dart';
import '../displays/currency_choice_display.dart';

class CurrencyCard extends StatefulWidget {
  const CurrencyCard({
    Key? key,
    required this.currency,
    required this.value,
    required this.isActive,
    this.onTap,
  }) : super(key: key);

  final Currency currency;
  final String value;
  final bool isActive;
  final VoidCallback? onTap;

  @override
  State<CurrencyCard> createState() => _CurrencyCardState();
}

class _CurrencyCardState extends State<CurrencyCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.calcTheme;
    final values = widget.currency.currencyValues;
    final hasTrend = values.length >= 2;
    final isRising =
        values.length < 2 ||
        values.last.numericValue >= values[values.length - 2].numericValue;
    final valueColor = isRising ? theme.accent : theme.error;

    return Align(
      alignment: Alignment.topCenter,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          onHover: (hovered) => setState(() => _isHovered = hovered),
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          hoverColor: Colors.transparent,
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 82, maxWidth: 406),
            padding: EdgeInsets.symmetric(vertical: theme.basePadding),
            decoration: BoxDecoration(
              color: _isHovered ? theme.accentFill : Colors.transparent,
              border: Border(
                bottom: BorderSide(
                  color: widget.isActive
                      ? theme.accent
                      : _isHovered
                      ? Colors.transparent
                      : theme.borderDark,
                  width: theme.borderThickness,
                ),
              ),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) => Row(
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth / 3,
                    ),
                    child: _CurrencyCardLabel(
                      currency: widget.currency,
                      showDropdown: widget.isActive || _isHovered,
                    ),
                  ),
                  if (!hasTrend)
                    const Spacer()
                  else
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: theme.basePadding,
                        ),
                        child: SizedBox(
                          height: 33,
                          child: _CurrencyChart(
                            values: values,
                            color: valueColor,
                          ),
                        ),
                      ),
                    ),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth * 0.45,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.end,
                      spacing: 5,
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              '${widget.currency.symbol} ${widget.value}',
                              style: theme.numButtonNumberTextStyle.copyWith(
                                color: valueColor,
                              ),
                            ),
                          ),
                        ),
                        if (hasTrend)
                          Icon(
                            isRising
                                ? BixCalcIcons.arrow_up
                                : BixCalcIcons.arrow_down,
                            color: theme.unselected,
                            size: 24,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CurrencyCardLabel extends StatelessWidget {
  const _CurrencyCardLabel({
    required this.currency,
    required this.showDropdown,
  });
  final Currency currency;
  final bool showDropdown;

  @override
  Widget build(BuildContext context) {
    final theme = context.calcTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 5,
          children: [
            CurrencyFlag(currency: currency),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  currency.codeIso,
                  style: theme.numButtonNumberTextStyle.copyWith(
                    color: theme.text,
                  ),
                ),
              ),
            ),
            if (showDropdown)
              Icon(Icons.arrow_drop_down, color: theme.text, size: 24),
          ],
        ),
        Text(
          context.tr(
            'currency.names.${currency.codeIso}',
            fallback: currency.valueName,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.displaySmallTextStyle.copyWith(color: theme.text),
        ),
      ],
    );
  }
}

class _CurrencyChart extends StatelessWidget {
  const _CurrencyChart({required this.values, required this.color});
  final List<CurrencyValue> values;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final chartValues = values.length > 5
        ? values.sublist(values.length - 5)
        : values;
    final spots = <FlSpot>[
      for (var i = 0; i < chartValues.length; i++)
        FlSpot(i.toDouble(), chartValues[i].numericValue),
    ];
    if (spots.length < 2) return const SizedBox.shrink();
    return LineChart(
      LineChartData(
        minX: 0,
        maxX: (spots.length - 1).toDouble(),
        gridData: const FlGridData(show: false),
        titlesData: const FlTitlesData(show: false),
        borderData: FlBorderData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            barWidth: 1,
            color: color,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(show: false),
          ),
        ],
      ),
    );
  }
}
