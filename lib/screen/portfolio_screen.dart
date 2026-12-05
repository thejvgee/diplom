import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/holding.dart';
import '../providers/mse_market_provider.dart';
import '../providers/portfolio_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

class PortfolioScreen extends StatefulWidget {
  @override
  _PortfolioScreenState createState() => _PortfolioScreenState();
}

class _PortfolioScreenState extends State<PortfolioScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String selectedTimeRange = '1M';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Миний багц'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Тойм'),
            Tab(text: 'Хөрөнгө'),
            Tab(text: 'Гүйцэтгэл'),
          ],
        ),
      ),
      body: Consumer<PortfolioProvider>(
        builder: (context, portfolio, _) {
          return TabBarView(
            controller: _tabController,
            children: [
              _buildOverviewTab(portfolio),
              _buildAssetsTab(portfolio),
              _buildPerformanceTab(portfolio),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddCashDialog(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Цэнэглэх'),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Тойм
  // ---------------------------------------------------------------------------

  Widget _buildOverviewTab(PortfolioProvider portfolio) {
    final holdings = portfolio.holdings;
    final total = portfolio.totalValue;
    final invested = portfolio.holdingsValue;
    final totalCost = holdings.fold<double>(0, (s, h) => s + h.totalCost);
    final pl = invested - totalCost;
    final plFraction = totalCost > 0 ? pl / totalCost : 0.0;

    final mseUpdated = context.watch<MseMarketProvider>().lastUpdated;
    final lastUpdated = mseUpdated == null
        ? '—'
        : "${mseUpdated.hour}:${mseUpdated.minute.toString().padLeft(2, '0')}";

    final sorted = List<Holding>.from(holdings)
      ..sort((a, b) => b.profitLossPercentage.compareTo(a.profitLossPercentage));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        _HeroCard(
          total: total,
          pl: holdings.isEmpty ? null : pl,
          plFraction: plFraction,
          dayChange: portfolio.dayChange,
          invested: invested,
          cash: portfolio.cashBalance,
          count: holdings.length,
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8, right: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Icon(Icons.schedule_rounded,
                  size: 13, color: Theme.of(context).colorScheme.onSurfaceVariant),
              const SizedBox(width: 4),
              Text('Ханш шинэчлэгдсэн: $lastUpdated',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
        if (holdings.isEmpty)
          _EmptyHoldings()
        else ...[
          const SectionHeader('Хөрөнгийн хуваарилалт'),
          SurfaceCard(child: _AllocationView(portfolio: portfolio)),
          SectionHeader(
            'Миний хувьцаанууд',
            subtitle: 'Ашгийн хувиар эрэмбэлсэн',
            trailing: TextButton(
              onPressed: () => _tabController.animateTo(1),
              child: const Text('Бүгд'),
            ),
          ),
          SurfaceCard(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                for (var i = 0; i < sorted.length; i++) ...[
                  if (i > 0) const Divider(indent: 66, endIndent: 12),
                  AssetRow(
                    symbol: sorted[i].symbol,
                    name: sorted[i].symbol,
                    caption:
                        '${Fmt.count(sorted[i].quantity)} ширхэг · ${Fmt.mnt(sorted[i].effectivePrice)}',
                    price: Fmt.mnt(sorted[i].currentValue),
                    change: sorted[i].profitLossPercentage / 100,
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Хөрөнгө
  // ---------------------------------------------------------------------------

  Widget _buildAssetsTab(PortfolioProvider portfolio) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        SurfaceCard(
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.gainSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.account_balance_wallet_rounded,
                    color: AppColors.gain),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Бэлэн мөнгө',
                        style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text('Хувьцаа авахад ашиглах боломжтой',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant)),
                  ],
                ),
              ),
              Text(Fmt.mnt(portfolio.cashBalance),
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700)),
            ],
          ),
        ),
        SectionHeader('Хувьцаанууд',
            subtitle: '${portfolio.holdings.length} төрлийн хувьцаа'),
        if (portfolio.holdings.isEmpty) _EmptyHoldings(),
        ...portfolio.holdings.map(_buildHoldingCard),
      ],
    );
  }

  Widget _buildHoldingCard(Holding h) {
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 14),
      child: Column(
        children: [
          AssetRow(
            symbol: h.symbol,
            name: h.symbol,
            caption: 'Дундаж өртөг ${Fmt.mnt(h.averageCost)}',
            price: Fmt.mnt(h.effectivePrice),
            change: h.profitLossPercentage / 100,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
            child: Row(
              children: [
                Expanded(child: StatTile('Ширхэг', Fmt.count(h.quantity))),
                Expanded(child: StatTile('Үнэлгээ', Fmt.mnt(h.currentValue))),
                Expanded(
                  child: StatTile('Ашиг/алдагдал', Fmt.signedMnt(h.profitLoss),
                      valueColor: AppColors.change(h.profitLoss)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Гүйцэтгэл
  // ---------------------------------------------------------------------------

  static const Map<String, int> _rangeDays = {
    '1W': 7,
    '1M': 30,
    '3M': 90,
    '1Y': 365,
    'Бүгд': 100000,
  };

  Widget _buildPerformanceTab(PortfolioProvider portfolio) {
    final days = _rangeDays[selectedTimeRange] ?? 30;
    final cutoff = DateTime.now().subtract(Duration(days: days));
    final points =
        portfolio.valueHistory.where((p) => p.day.isAfter(cutoff)).toList();
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final r in _rangeDays.keys)
              ChoiceChip(
                label: Text(r),
                selected: selectedTimeRange == r,
                showCheckmark: false,
                labelStyle: TextStyle(
                  color: selectedTimeRange == r ? Colors.white : null,
                  fontWeight: FontWeight.w600,
                ),
                onSelected: (_) => setState(() => selectedTimeRange = r),
              ),
          ],
        ),
        const SizedBox(height: 8),
        SurfaceCard(
          padding: const EdgeInsets.fromLTRB(8, 20, 16, 8),
          child: SizedBox(
            height: 240,
            child: points.length < 2
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.show_chart_rounded, size: 40, color: muted),
                          const SizedBox(height: 8),
                          Text(
                            'Багцын үнэлгээний түүх хуримтлагдаж байна.\n'
                            'Апп-ыг өдөр бүр нээхэд график бүрдэнэ.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: muted),
                          ),
                        ],
                      ),
                    ),
                  )
                : _buildValueChart(points),
          ),
        ),
        const SectionHeader('Гүйцэтгэлийн дүгнэлт'),
        SurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              _buildPerformanceItem('Өнөөдөр', portfolio.dayChange, portfolio.totalValue),
              const Divider(),
              _buildPerformanceItem(
                  'Сүүлийн 7 хоног', portfolio.changeSince(7), portfolio.totalValue),
              const Divider(),
              _buildPerformanceItem(
                  'Сүүлийн сар', portfolio.changeSince(30), portfolio.totalValue),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildValueChart(List<ValuePoint> points) {
    final values = points.map((p) => p.value).toList();
    final minV = values.reduce((a, b) => a < b ? a : b);
    final maxV = values.reduce((a, b) => a > b ? a : b);
    final pad = (maxV - minV).abs() < 1 ? maxV * 0.01 + 1 : (maxV - minV) * 0.1;
    final color = AppColors.change(values.last - values.first);
    final step = (points.length / 4).ceilToDouble();
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final labelStyle = TextStyle(fontSize: 10, color: muted);

    return LineChart(
      LineChartData(
        minY: minV - pad,
        maxY: maxV + pad,
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            tooltipBgColor: AppColors.brandDark,
            getTooltipItems: (spots) => spots
                .map((s) => LineTooltipItem(Fmt.mnt(s.y),
                    const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)))
                .toList(),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (var i = 0; i < points.length; i++)
                FlSpot(i.toDouble(), points[i].value)
            ],
            isCurved: true,
            preventCurveOverShooting: true,
            color: color,
            barWidth: 2.5,
            dotData: FlDotData(show: points.length < 15),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0.0)],
              ),
            ),
          ),
        ],
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 44,
              getTitlesWidget: (value, meta) => value == meta.max || value == meta.min
                  ? const SizedBox.shrink()
                  : Text(Fmt.mnt(value, compact: true), style: labelStyle),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 22,
              interval: step,
              getTitlesWidget: (value, meta) {
                final i = value.toInt();
                if (i < 0 || i >= points.length) return const SizedBox.shrink();
                final d = points[i].day;
                return Text('${d.month}/${d.day}', style: labelStyle);
              },
            ),
          ),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        gridData: FlGridData(
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => FlLine(
            color: Theme.of(context).colorScheme.outlineVariant,
            strokeWidth: 1,
            dashArray: [4, 4],
          ),
        ),
        borderData: FlBorderData(show: false),
      ),
    );
  }

  /// change == null → өгөгдөл хараахан хүрэлцэхгүй
  Widget _buildPerformanceItem(String period, double? change, double total) {
    final t = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    Widget trailing;
    if (change == null) {
      trailing = Text('Түүх хүрэлцэхгүй', style: t.bodySmall?.copyWith(color: muted));
    } else {
      final base = total - change;
      final fraction = base > 0 ? change / base : 0.0;
      trailing = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(Fmt.signedMnt(change),
              style: t.titleSmall?.copyWith(
                  color: AppColors.change(change), fontWeight: FontWeight.w700)),
          const SizedBox(width: 8),
          ChangePill(fraction, dense: true),
        ],
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Expanded(child: Text(period, style: t.bodyLarge)),
          trailing,
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Данс цэнэглэх
  // ---------------------------------------------------------------------------

  void _showAddCashDialog(BuildContext context) {
    final amountController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Дансаа цэнэглэх'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amountController,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Дүн',
                suffixText: '₮',
                prefixIcon: Icon(Icons.payments_outlined),
              ),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                for (final v in [100000, 500000, 1000000])
                  ActionChip(
                    label: Text('+${Fmt.mnt(v, compact: v >= 1000000)}'),
                    onPressed: () => amountController.text = '$v',
                  ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Цуцлах'),
          ),
          FilledButton(
            onPressed: () {
              final amount = double.tryParse(amountController.text.replaceAll(',', ''));
              if (amount != null && amount > 0) {
                Provider.of<PortfolioProvider>(context, listen: false).addCash(amount);
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('${Fmt.mnt(amount)} таны дансанд нэмэгдлээ')),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Зөв дүн оруулна уу')),
                );
              }
            },
            child: const Text('Нэмэх'),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Бүрэлдэхүүнүүд
// -----------------------------------------------------------------------------

/// Багцын нийт үнэлгээг харуулах градиент карт.
class _HeroCard extends StatelessWidget {
  final double total;
  final double? pl;
  final double plFraction;
  final double? dayChange;
  final double invested;
  final double cash;
  final int count;

  const _HeroCard({
    required this.total,
    required this.pl,
    required this.plFraction,
    required this.dayChange,
    required this.invested,
    required this.cash,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.hero,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.brand.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Чимэглэлийн тойрог
          Positioned(
            right: -40,
            top: -50,
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.07),
              ),
            ),
          ),
          Positioned(
            right: 40,
            bottom: -70,
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.05),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('Нийт үнэлгээ',
                        style: t.bodyMedium?.copyWith(color: Colors.white70)),
                    const Spacer(),
                    if (dayChange != null) _GlassPill(
                      icon: Icons.today_rounded,
                      text: 'Өнөөдөр ${Fmt.signedMnt(dayChange!)}',
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    Fmt.mnt(total),
                    style: t.headlineMedium?.copyWith(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                if (pl != null)
                  _GlassPill(
                    icon: pl! >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                    text: '${Fmt.signedMnt(pl!)}  (${Fmt.pct(plFraction)})',
                    color: pl! > 0
                        ? const Color(0xFF7CF0B0)
                        : pl! < 0
                            ? const Color(0xFFFFB4B6)
                            : Colors.white,
                  ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Expanded(child: StatTile('Хувьцаа', Fmt.mnt(invested, compact: true), light: true)),
                      Expanded(child: StatTile('Бэлэн мөнгө', Fmt.mnt(cash, compact: true), light: true)),
                      Expanded(child: StatTile('Төрөл', '$count', light: true)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassPill extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  const _GlassPill({required this.icon, required this.text, this.color = Colors.white});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(text,
              style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// Цагираг диаграм + тайлбар.
class _AllocationView extends StatefulWidget {
  final PortfolioProvider portfolio;
  const _AllocationView({required this.portfolio});

  @override
  State<_AllocationView> createState() => _AllocationViewState();
}

class _AllocationViewState extends State<_AllocationView> {
  int _touched = -1;

  @override
  Widget build(BuildContext context) {
    final holdings = widget.portfolio.holdings;
    final cash = widget.portfolio.cashBalance;
    final total = widget.portfolio.totalValue;
    if (total <= 0) return const SizedBox.shrink();

    final cashColor = Theme.of(context).colorScheme.outlineVariant;
    final ranked = holdings.where((h) => h.currentValue > 0).toList()
      ..sort((a, b) => b.currentValue.compareTo(a.currentValue));
    final items = <(String, double, Color)>[
      for (var i = 0; i < ranked.length; i++)
        (ranked[i].symbol, ranked[i].currentValue, AppColors.series(i)),
      if (cash > 0) ('Бэлэн мөнгө', cash, cashColor),
    ]..sort((a, b) => b.$2.compareTo(a.$2));

    final t = Theme.of(context).textTheme;
    final selected = _touched >= 0 && _touched < items.length ? items[_touched] : null;

    return Row(
      children: [
        SizedBox(
          width: 140,
          height: 140,
          child: Stack(
            alignment: Alignment.center,
            children: [
              PieChart(
                PieChartData(
                  sectionsSpace: 2,
                  centerSpaceRadius: 46,
                  startDegreeOffset: -90,
                  pieTouchData: PieTouchData(
                    touchCallback: (event, response) {
                      if (!event.isInterestedForInteractions ||
                          response?.touchedSection == null) {
                        if (_touched != -1) setState(() => _touched = -1);
                        return;
                      }
                      setState(() =>
                          _touched = response!.touchedSection!.touchedSectionIndex);
                    },
                  ),
                  sections: [
                    for (var i = 0; i < items.length; i++)
                      PieChartSectionData(
                        color: items[i].$3,
                        value: items[i].$2,
                        title: '',
                        radius: i == _touched ? 24 : 20,
                      ),
                  ],
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    selected == null ? '${holdings.length}' : Fmt.pct(selected.$2 / total, signed: false, digits: 1),
                    style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    selected == null ? 'хувьцаа' : selected.$1,
                    style: t.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            children: [
              for (final item in items.take(6))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                            color: item.$3, borderRadius: BorderRadius.circular(3)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(item.$1,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
                      ),
                      Text(Fmt.pct(item.$2 / total, signed: false, digits: 1),
                          style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EmptyHoldings extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SurfaceCard(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.brandSoft,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(Icons.rocket_launch_rounded, color: AppColors.brand),
          ),
          const SizedBox(height: 12),
          Text('Анхны хувьцаагаа аваарай',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            '"Зах зээл" хэсгээс МХБ-ийн хувьцааг сонгож, багцаа бүрдүүлээрэй.',
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
