import 'package:flutter/material.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:provider/provider.dart';

import '../../models/currency_model/currency.dart';
import '../../providers/currencies_provider.dart';
import '../../utils/currency_logic/currency_logic.dart';
import '../../utils/custom_icons/bixcalc_icons.dart';
import '../../utils/internationalization/i18n_extension.dart';
import '../../utils/styles/dimensions/dimensions.dart';
import '../../utils/styles/theme.dart';
import '../../utils/system/system_helper.dart';
import '../../widgets/animations/calculation_completion.dart';
import '../../widgets/animations/display_motion.dart';
import '../../widgets/animations/staggered_entrance.dart';
import '../../widgets/buttons/option_icon_button.dart';
import '../../widgets/cards/currency_card.dart';
import '../../widgets/displays/currency_choice_display.dart';
import '../../widgets/displays/currency_equation_display.dart';
import '../../widgets/displays/date_header.dart';
import '../../widgets/nav/calc_tab_bar/calc_tab_bar.dart';

class CurrencyPage extends StatefulWidget {
  const CurrencyPage({
    super.key,
    required this.isExpanded,
    required this.keyboardHeight,
    required this.onToggleLayout,
  });

  final bool isExpanded;
  final double keyboardHeight;
  final VoidCallback onToggleLayout;

  @override
  State<CurrencyPage> createState() => _CurrencyPageState();
}

class _CurrencyPageState extends State<CurrencyPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: CurrencyCategory.values.length,
      initialIndex: context.read<CurrenciesProvider>().conversionCategory.index,
      vsync: this,
    )..addListener(_onTabChanged);
  }

  @override
  void dispose() {
    _tabController
      ..removeListener(_onTabChanged)
      ..dispose();
    super.dispose();
  }

  void _onTabChanged() {
    context.read<CurrenciesProvider>().selectConversionCategory(
      CurrencyCategory.values[_tabController.index],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        DisplayMotion(
          startScale: 1,
          child: CalcTabBar(
            controller: _tabController,
            tabs: [
              context.tr('pages.currencies'),
              context.tr('pages.commodities'),
              context.tr('pages.crypto'),
            ],
            trailing: OptionIconButton(
              icon: SystemHelper.isMobileSystem && widget.isExpanded
                  ? BixCalcIcons.calculator_simple
                  : BixCalcIcons.chart_line_up,
              tooltip: widget.isExpanded
                  ? context.tr('actions.hide_currencies')
                  : context.tr('actions.show_currencies'),
              isActive: SystemHelper.isDesktopSystem && widget.isExpanded,
              usePressedAccent: true,
              onPressed: widget.onToggleLayout,
            ),
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              for (final category in CurrencyCategory.values)
                _CurrenciesTab(
                  category: category,
                  isExpanded: widget.isExpanded,
                  keyboardHeight: widget.keyboardHeight,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CurrenciesTab extends StatelessWidget {
  const _CurrenciesTab({
    required this.category,
    required this.isExpanded,
    required this.keyboardHeight,
  });

  final CurrencyCategory category;
  final bool isExpanded;
  final double keyboardHeight;

  @override
  Widget build(BuildContext context) {
    final theme = context.calcTheme;
    final provider = context.watch<CurrenciesProvider>();
    final allInstruments = provider.instruments;
    final instruments = allInstruments
        .where((item) => item.category == category.name)
        .toList();
    final logic = provider.converterFor(category);
    final base = logic.baseCurrency;
    final target = logic.targetCurrency;

    if (instruments.isEmpty ||
        base == null ||
        !base.isAvailable ||
        target == null ||
        !target.isAvailable) {
      return Padding(
        padding: EdgeInsets.fromLTRB(
          theme.basePadding,
          theme.basePadding,
          theme.basePadding,
          keyboardHeight + theme.basePadding,
        ),
        child: Center(
          child: provider.isLoading
              ? const CircularProgressIndicator()
              : _RatesStatus(provider: provider, unavailable: true),
        ),
      );
    }

    final converter = _CurrencyConverter(
      base: base,
      target: target,
      baseOptions: instruments,
      targetOptions: allInstruments,
      logic: logic,
      provider: provider,
      keyboardHeight: keyboardHeight,
    );
    if (!isExpanded) return converter;

    final list = _CurrenciesList(
      instruments: instruments,
      category: category,
      logic: logic,
      keyboardInset: SystemHelper.isMobileSystem ? keyboardHeight : 0,
    );
    if (SystemHelper.isMobileSystem) return list;

    return Padding(
      padding: EdgeInsets.only(top: theme.basePadding),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: DisplayMotion(startScale: 1, child: list)),
          Expanded(child: converter),
        ],
      ),
    );
  }
}

class _CurrenciesList extends StatelessWidget {
  const _CurrenciesList({
    required this.instruments,
    required this.category,
    required this.logic,
    required this.keyboardInset,
  });

  final List<Currency> instruments;
  final CurrencyCategory category;
  final CurrencyLogic logic;
  final double keyboardInset;

  @override
  Widget build(BuildContext context) {
    final theme = context.calcTheme;
    final provider = context.read<CurrenciesProvider>();
    final selected = logic.activeCurrency;
    final selectedInCategory =
        selected != null && selected.category == category.name;
    final ordered = [
      if (selectedInCategory) selected,
      ...instruments.where((item) => item.codeIso != selected?.codeIso),
    ];
    final latestDate = instruments
        .map((item) => item.effectiveDate)
        .nonNulls
        .fold<String?>(null, (latest, date) {
          return latest == null || date.compareTo(latest) > 0 ? date : latest;
        });
    final date = DateTime.tryParse(latestDate ?? '');

    return AnimationLimiter(
      child: ListView.builder(
        key: PageStorageKey(category),
        padding: EdgeInsets.fromLTRB(
          theme.basePadding,
          theme.basePadding,
          theme.basePadding,
          theme.basePadding + keyboardInset,
        ),
        itemCount: ordered.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Row(
              children: [
                if (date != null) DateHeader(date: date),
                Expanded(child: _RatesStatus(provider: provider)),
              ],
            );
          }

          final item = ordered[index - 1];
          return StaggeredEntrance(
            position: index - 1,
            child: CurrencyCard(
              currency: item,
              value: provider.valueForCurrency(item, category: category),
              isActive: item.codeIso == selected?.codeIso,
              onTap: () => logic.selectCurrency(item),
            ),
          );
        },
      ),
    );
  }
}

class _CurrencyConverter extends StatelessWidget {
  const _CurrencyConverter({
    required this.base,
    required this.target,
    required this.baseOptions,
    required this.targetOptions,
    required this.logic,
    required this.provider,
    required this.keyboardHeight,
  });

  final Currency base;
  final Currency target;
  final List<Currency> baseOptions;
  final List<Currency> targetOptions;
  final CurrencyLogic logic;
  final CurrenciesProvider provider;
  final double keyboardHeight;

  @override
  Widget build(BuildContext context) {
    final theme = context.calcTheme;
    final activeDisplay = logic.activeDisplay;
    final result = logic.resultDisplay;

    String currencyLabel(Currency currency, bool isSource) {
      final name = context.tr(
        'currency.names.${currency.codeIso}',
        fallback: currency.valueName,
      );
      return context.tr(
        isSource ? 'currency.from' : 'currency.to',
        args: {
          'currency': currency.unit == 'troy_ounce' ? '$name (oz t)' : name,
        },
      );
    }

    return Padding(
      padding: EdgeInsets.all(
        theme.basePadding,
      ).add(EdgeInsets.only(bottom: keyboardHeight)),
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          primary: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: theme.basePadding,
                children: [
                  DisplayMotion(
                    child: CurrencyChoiceDisplay(
                      currency: base,
                      currencies: baseOptions,
                      valueSymbol: base.symbol,
                      value: provider.formatCurrencyValue(
                        logic.baseValueDisplay,
                      ),
                      label: logic.baseLabel(
                        base,
                        target,
                        builder: currencyLabel,
                      ),
                      isActive: activeDisplay == CurrencyActiveDisplay.base,
                      onSelected: logic.setBaseCurrency,
                      onActivated: () =>
                          logic.setActiveDisplay(CurrencyActiveDisplay.base),
                    ),
                  ),
                  DisplayMotion(
                    position: 1,
                    child: CurrencyChoiceDisplay(
                      currency: target,
                      currencies: targetOptions,
                      valueSymbol: target.symbol,
                      value: provider.formatCurrencyValue(
                        logic.targetValueDisplay,
                      ),
                      label: logic.targetLabel(
                        base,
                        target,
                        builder: currencyLabel,
                      ),
                      isActive: activeDisplay == CurrencyActiveDisplay.target,
                      onSelected: logic.setTargetCurrency,
                      onActivated: () =>
                          logic.setActiveDisplay(CurrencyActiveDisplay.target),
                    ),
                  ),
                  DisplayMotion(
                    position: 2,
                    child: EquationAfterEquals(
                      equation: logic.equationDisplay,
                      completedCalculations: logic.completedCalculations,
                      builder: (visibleEquation) => EquationAppearance(
                        hasEquation: visibleEquation.isNotEmpty,
                        child: CurrencyEquationDisplay(
                          equationDisplay: visibleEquation,
                          isActive:
                              activeDisplay == CurrencyActiveDisplay.equation,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: DisplayMotion(
                      position: 3,
                      child: ResultAfterEquals(
                        completedCalculations: logic.completedCalculations,
                        child: _CurrencyResult(
                          symbol: (logic.resultCurrency ?? target).symbol,
                          value: result == 'Error'
                              ? context.tr('errors.generic')
                              : provider.formatCurrencyValue(result),
                        ),
                      ),
                    ),
                  ),
                  DisplayMotion(
                    position: 3,
                    startScale: 1,
                    child: _CurrencyInfoDisplay(
                      rateDisplay: logic.rateDisplay(
                        base,
                        target,
                        decimalPlaces: provider.currencyDecimalPlaces(),
                      ),
                      logic: logic,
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

class _CurrencyResult extends StatelessWidget {
  const _CurrencyResult({required this.symbol, required this.value});

  final String symbol;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = context.calcTheme;
    return ShaderMask(
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [theme.accent, theme.accent2],
      ).createShader(bounds),
      blendMode: BlendMode.srcIn,
      child: Row(
        spacing: 10,
        children: [
          Flexible(
            flex: 1,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(symbol, style: theme.displayLargeTextStyle),
            ),
          ),
          Expanded(
            flex: 4,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(value, style: theme.displayLargeTextStyle),
            ),
          ),
        ],
      ),
    );
  }
}

class _CurrencyInfoDisplay extends StatelessWidget {
  const _CurrencyInfoDisplay({required this.rateDisplay, required this.logic});

  final String rateDisplay;
  final CurrencyLogic logic;

  @override
  Widget build(BuildContext context) {
    final theme = context.calcTheme;
    return Row(
      spacing: AppDimens.currentItemSpacing(),
      children: [
        Icon(BixCalcIcons.square_info, color: theme.accent, size: 12),
        Expanded(
          child: Text(
            rateDisplay,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.displaySmallTextStyle.copyWith(color: theme.accent),
          ),
        ),
        OptionIconButton(
          icon: BixCalcIcons.arrow_up,
          tooltip: context.tr('actions.previous_value'),
          isActive: false,
          usePressedAccent: true,
          onPressed: () => logic.toggleActiveDisplay(next: false),
        ),
        OptionIconButton(
          icon: BixCalcIcons.arrow_down,
          tooltip: context.tr('actions.next_value'),
          isActive: false,
          usePressedAccent: true,
          onPressed: () => logic.toggleActiveDisplay(next: true),
        ),
      ],
    );
  }
}

class _RatesStatus extends StatelessWidget {
  const _RatesStatus({required this.provider, this.unavailable = false});

  final CurrenciesProvider provider;
  final bool unavailable;

  @override
  Widget build(BuildContext context) {
    final message = unavailable
        ? 'rates.unavailable'
        : provider.isOffline
        ? 'rates.offline'
        : provider.errorMessage;
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (message != null)
          Flexible(
            child: Text(
              context.tr(message),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        IconButton(
          tooltip: context.tr('rates.refresh'),
          onPressed: provider.isLoading ? null : provider.loadCurrencies,
          icon: const Icon(Icons.refresh),
        ),
      ],
    );
  }
}
