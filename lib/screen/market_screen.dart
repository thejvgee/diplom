import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/holding.dart';
import '../models/mse_quote.dart';
import '../providers/crypto_market_provider.dart';
import '../ai_engine/advisor_engine.dart';
import '../providers/advisor_provider.dart';
import '../providers/mse_market_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/signal_explanation.dart';
import '../widgets/ui.dart';
import '../providers/portfolio_provider.dart';
import '../services/crypto_service.dart';

class MarketScreen extends StatefulWidget {
  @override
  _MarketScreenState createState() => _MarketScreenState();
}

class _MarketScreenState extends State<MarketScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool isRefreshing = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  Future<void> _refreshCurrentTab() async {
    if (isRefreshing) return;
    setState(() => isRefreshing = true);
    try {
      if (_tabController.index == 1) {
        await context.read<CryptoMarketProvider>().refresh();
      } else {
        // Хувьцаа болон тойм хоёулаа MSE-ийн ханшаас
        await context.read<MseMarketProvider>().refresh();
      }
    } finally {
      if (mounted) setState(() => isRefreshing = false);
    }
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
        title: const Text('Зах зээл'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Хувьцаа'),
            Tab(text: 'Крипто'),
            Tab(text: 'Тойм'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Шинэчлэх',
            icon: isRefreshing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
            onPressed: isRefreshing ? null : _refreshCurrentTab,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshCurrentTab,
        child: TabBarView(
          controller: _tabController,
          children: [
            _buildStocksTab(key: const PageStorageKey('stocks-tab')),
            _buildCryptoTab(key: const PageStorageKey('crypto-tab')),
            _buildSummaryTab(key: const PageStorageKey('summary-tab')),
          ],
        ),
      ),
    );
  }

  static final NumberFormat _money = NumberFormat('#,##0.##', 'en_US');
  static final NumberFormat _count = NumberFormat('#,##0', 'en_US');
  static final NumberFormat _compact = NumberFormat.compact(locale: 'en_US');

  Color get _muted => Theme.of(context).colorScheme.onSurfaceVariant;

  /// Хувьцааны таб: Монголын хөрөнгийн биржийн бодит ханш (open.mse.mn).
  Widget _buildStocksTab({Key? key}) {
    return Consumer<MseMarketProvider>(
      builder: (context, mse, _) {
        final q = _query.trim().toLowerCase();
        final stocks = mse.visibleSecurities
            .where((s) =>
                q.isEmpty ||
                s.symbol.toLowerCase().contains(q) ||
                s.name.toLowerCase().contains(q))
            .toList();
        if (mse.isLoading && mse.visibleSecurities.isEmpty) {
          return ListView(
            key: key,
            physics: const AlwaysScrollableScrollPhysics(),
            children: const [
              SizedBox(height: 160),
              Center(child: CircularProgressIndicator()),
              SizedBox(height: 12),
              Center(child: Text('MSE-ээс ханш татаж байна...')),
            ],
          );
        }

        return ListView.builder(
          key: key,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          itemCount: stocks.length + 1 + (stocks.isEmpty ? 1 : 0),
          itemBuilder: (context, index) {
            if (index == 0) return _buildMseHeader(mse);
            if (stocks.isEmpty) {
              return Padding(
                padding: const EdgeInsets.only(top: 48),
                child: Center(
                  child: Text('"$_query" олдсонгүй', style: TextStyle(color: _muted)),
                ),
              );
            }
            final security = stocks[index - 1];
            final quote = mse.quoteFor(security.symbol);
            final price = quote?.price ?? 0;
            return SurfaceCard(
              margin: const EdgeInsets.symmetric(vertical: 4),
              padding: const EdgeInsets.symmetric(vertical: 2),
              onTap: () => _showStockDetails(security),
              child: AssetRow(
                symbol: security.symbol,
                name: security.name,
                price: price > 0 ? Fmt.mnt(price) : '—',
                change: quote == null ? null : quote.changePercent / 100,
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildMseHeader(MseMarketProvider mse) {
    final marketOpen = mse.isMarketOpen && !mse.isSnapshot;
    final updated = mse.lastUpdated;
    final snapshotTime = mse.snapshotTime;
    final updatedText = mse.isSnapshot
        ? (snapshotTime == null
            ? ''
            : ' · ${DateFormat('MM/dd HH:mm').format(snapshotTime)}')
        : updated == null
            ? ''
            : ' · ${DateFormat('HH:mm:ss').format(updated)}';
    final statusText = mse.isSnapshot
        // Вэб: GitHub Actions өдөрт нэг удаа (хаалтын дараа) нийтэлнэ.
        ? 'Өдрийн хаалтын ханш'
        : marketOpen
            ? 'Арилжаа нээлттэй · 1 мин тутам'
            : 'Арилжаа хаалттай';
    final statusColor = marketOpen ? AppColors.gain : _muted;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(
            hintText: 'Хувьцаа хайх (жиш: APU, Хаан)',
            prefixIcon: const Icon(Icons.search_rounded),
            isDense: true,
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(() => _query = ''),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                  Text(statusText,
                      style: TextStyle(
                          color: statusColor, fontWeight: FontWeight.w600, fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text('open.mse.mn$updatedText',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: _muted)),
            ),
            if (mse.isRefreshing)
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
          ],
        ),
        if (mse.error != null) ...[
          const SizedBox(height: 8),
          Text(mse.error!, style: const TextStyle(color: AppColors.loss, fontSize: 12)),
        ],
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<int>(
            showSelectedIcon: false,
            segments: [
              for (final c in [1, 2, 3])
                ButtonSegment(value: c, label: Text('${['I', 'II', 'III'][c - 1]} ангилал')),
            ],
            selected: {mse.category},
            onSelectionChanged: (s) => mse.setCategory(s.first),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  /// Хувьцааны дэлгэрэнгүй: бүх арилжааны үзүүлэлт + 3 сарын график.
  void _showStockDetails(MseSecurity security) {
    final mse = context.read<MseMarketProvider>();
    final historyFuture = mse.historyFor(security.symbol);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        builder: (ctx, scrollController) => Consumer<MseMarketProvider>(
          builder: (ctx, mse, _) {
            final q = mse.quoteFor(security.symbol);
            final t = Theme.of(ctx).textTheme;
            return ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
              children: [
                Row(
                  children: [
                    SymbolAvatar(security.symbol, size: 48),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(security.symbol,
                              style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                          Text(
                            '${security.name}${q != null && q.isin.isNotEmpty ? ' · ${q.isin}' : ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodySmall?.copyWith(color: _muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                if (q == null)
                  const Text('Ханш хараахан ирээгүй байна.')
                else ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        Fmt.mnt(q.price),
                        style: t.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w800, letterSpacing: -0.8),
                      ),
                      const SizedBox(width: 10),
                      ChangePill(q.changePercent / 100),
                    ],
                  ),
                  if (q.change != 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text('Өмнөх хаалтаас ${Fmt.signedMnt(q.change)}',
                          style: t.bodySmall?.copyWith(color: AppColors.change(q.change))),
                    ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: AppColors.gain),
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Авах'),
                          onPressed: q.price <= 0
                              ? null
                              : () => _showTradeDialog(
                                    context: context,
                                    symbol: security.symbol,
                                    name: security.name,
                                    currentPrice: q.price,
                                    isBuy: true,
                                  ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.lossSoft,
                            foregroundColor: AppColors.loss,
                          ),
                          icon: const Icon(Icons.remove_rounded),
                          label: const Text('Зарах'),
                          onPressed: q.price <= 0
                              ? null
                              : () => _showTradeDialog(
                                    context: context,
                                    symbol: security.symbol,
                                    name: security.name,
                                    currentPrice: q.price,
                                    isBuy: false,
                                  ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 24),
                Text('Сүүлийн 3 сарын хаалтын ханш', style: t.titleMedium),
                const SizedBox(height: 12),
                SizedBox(
                  height: 200,
                  child: FutureBuilder<List<MseDailyBar>>(
                    future: historyFuture,
                    builder: (ctx, snap) {
                      if (snap.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snap.hasError) {
                        return Center(
                            child: Text('График татаж чадсангүй: ${snap.error}'));
                      }
                      return _buildHistoryChart(snap.data ?? []);
                    },
                  ),
                ),
                if (q != null) ...[
                  const SizedBox(height: 24),
                  Text('Арилжааны үзүүлэлт', style: t.titleMedium),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: _statGrid([
                      ('Өмнөх хаалт', Fmt.mnt(q.previousClose)),
                      ('Нээлт', Fmt.mnt(q.open)),
                      ('Өдрийн доод', Fmt.mnt(q.dayLow)),
                      ('Өдрийн дээд', Fmt.mnt(q.dayHigh)),
                      ('VWAP', Fmt.mnt(q.vwap)),
                      ('Хэлцэл', _count.format(q.trades)),
                      ('Авах дээд', '${_money.format(q.bidPrice)} × ${_count.format(q.bidQty)}'),
                      ('Зарах доод', '${_money.format(q.askPrice)} × ${_count.format(q.askQty)}'),
                      ('Ширхэг', _count.format(q.volume)),
                      ('Арилжааны дүн', Fmt.mnt(q.turnover, compact: true)),
                      ('52 д/х доод', Fmt.mnt(q.week52Low)),
                      ('52 д/х дээд', Fmt.mnt(q.week52High)),
                      ('Зах зээлийн үнэлгээ', '${_compact.format(q.marketCap)}₮'),
                    ]),
                  ),
                ],
                _buildAiSection(ctx, security.symbol),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _statGrid(List<(String, String)> items) {
    final t = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, c) {
        final w = (c.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final (label, value) in items)
              SizedBox(
                width: w,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: t.labelSmall?.copyWith(color: _muted)),
                    const SizedBox(height: 2),
                    Text(value, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  /// Хувьцааны дэлгэрэнгүй дээрх AI-ийн дүгнэлт ба тайлбарын график.
  Widget _buildAiSection(BuildContext ctx, String symbol) {
    final advisor = ctx.watch<AdvisorProvider>();
    final signals = advisor.signals;
    final signal = signals?.signalFor(symbol);
    if (signals == null || signal == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Row(
          children: [
            Icon(Icons.info_outline_rounded, size: 16, color: _muted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'AI дохио алга: III ангилал эсвэл арилжааны түүх хангалтгүй.',
                style: TextStyle(fontSize: 12, color: _muted),
              ),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, size: 18, color: AppColors.brand),
              const SizedBox(width: 6),
              Text('AI шинжилгээ', style: Theme.of(ctx).textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: 10),
          SurfaceCard(
            margin: EdgeInsets.zero,
            child: SignalExplanation(
              signal: signal,
              baseRate: AdvisorEngine(signals).baseRate,
            ),
          ),
        ],
      ),
    );
  }

  LineChartData _lineData(
    List<double> values, {
    Widget Function(double, TitleMeta)? bottom,
    double? bottomInterval,
    LineTouchTooltipData? tooltip,
  }) {
    final color = AppColors.change(values.last - values.first);
    final labelStyle = TextStyle(fontSize: 10, color: _muted);
    return LineChartData(
      gridData: FlGridData(
        drawVerticalLine: false,
        getDrawingHorizontalLine: (_) => FlLine(
          color: Theme.of(context).colorScheme.outlineVariant,
          strokeWidth: 1,
          dashArray: [4, 4],
        ),
      ),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 42,
            getTitlesWidget: (v, meta) => v == meta.max || v == meta.min
                ? const SizedBox.shrink()
                : Text(_compact.format(v), style: labelStyle),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: bottom != null,
            reservedSize: 22,
            interval: bottomInterval,
            getTitlesWidget: bottom == null
                ? defaultGetTitle
                : (v, meta) => DefaultTextStyle.merge(style: labelStyle, child: bottom(v, meta)),
          ),
        ),
      ),
      lineTouchData: LineTouchData(touchTooltipData: tooltip ?? LineTouchTooltipData(
        tooltipBgColor: AppColors.brandDark,
      )),
      lineBarsData: [
        LineChartBarData(
          spots: [for (var i = 0; i < values.length; i++) FlSpot(i.toDouble(), values[i])],
          isCurved: true,
          preventCurveOverShooting: true,
          color: color,
          barWidth: 2.2,
          dotData: const FlDotData(show: false),
          belowBarData: BarAreaData(
            show: true,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [color.withValues(alpha: 0.2), color.withValues(alpha: 0.0)],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHistoryChart(List<MseDailyBar> allBars) {
    final cutoff = DateTime.now().subtract(const Duration(days: 92));
    var bars = allBars.where((b) => b.date.isAfter(cutoff)).toList();
    if (bars.length < 2) {
      // Сүүлийн 3 сард арилжаа бага байсан бол сүүлийн 60 арилжааг харуулна.
      bars = allBars.length > 60 ? allBars.sublist(allBars.length - 60) : allBars;
    }
    if (bars.length < 2) {
      return Center(
          child: Text('Арилжааны түүх хангалтгүй байна', style: TextStyle(color: _muted)));
    }

    return LineChart(
      _lineData(
        bars.map((b) => b.close).toList(),
        bottomInterval: (bars.length / 4).ceilToDouble(),
        bottom: (value, meta) {
          final i = value.toInt();
          if (i < 0 || i >= bars.length) return const SizedBox.shrink();
          return Text(DateFormat('MM/dd').format(bars[i].date));
        },
        tooltip: LineTouchTooltipData(
          tooltipBgColor: AppColors.brandDark,
          getTooltipItems: (spots) => spots
              .map((s) => LineTooltipItem(
                    '${DateFormat('yyyy-MM-dd').format(bars[s.x.toInt()].date)}\n'
                    '${Fmt.mnt(s.y)}',
                    const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                  ))
              .toList(),
        ),
      ),
    );
  }

  /// Крипто таб: Binance-ийн бодит ханш, төгрөгөөр.
  Widget _buildCryptoTab({Key? key}) {
    return Consumer<CryptoMarketProvider>(
      builder: (context, crypto, _) {
        final quotes = crypto.quotes;
        final rate = crypto.usdMnt;
        final updated = crypto.lastUpdated;
        return ListView(
          key: key,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Row(
              children: [
                Icon(Icons.currency_exchange_rounded, size: 14, color: _muted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Binance · 1\$ = ${rate == null ? '—' : _money.format(rate)}₮'
                    '${updated == null ? '' : ' · ${DateFormat('HH:mm:ss').format(updated)}'}',
                    style: TextStyle(fontSize: 12, color: _muted),
                  ),
                ),
              ],
            ),
            if (crypto.error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(crypto.error!,
                    style: const TextStyle(color: AppColors.loss, fontSize: 12)),
              ),
            if (quotes.isEmpty && crypto.error == null)
              const Padding(
                padding: EdgeInsets.only(top: 120),
                child: Center(child: CircularProgressIndicator()),
              ),
            const SizedBox(height: 4),
            for (final q in quotes)
              _buildCryptoCard(q, crypto.priceMnt(q.symbol), crypto.hourlyCloses(q.symbol)),
          ],
        );
      },
    );
  }

  Widget _buildCryptoCard(CryptoQuote q, double price, List<double>? closes) {
    final canTrade = price > 0;
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AssetRow(
            symbol: q.symbol,
            name: q.name,
            caption: '${q.name} · 24ц \$${_money.format(q.lowUsd)}–\$${_money.format(q.highUsd)}',
            price: canTrade ? Fmt.mnt(price) : '—',
            change: q.changePercent / 100,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 12, 0),
            child: SizedBox(
              height: 120,
              child: closes == null || closes.length < 2
                  ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                  : LineChart(_lineData(closes)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: AppColors.gain, minimumSize: const Size(0, 40)),
                    onPressed: !canTrade
                        ? null
                        : () => _showTradeDialog(
                              context: context,
                              symbol: q.symbol,
                              name: q.name,
                              currentPrice: price,
                              isBuy: true,
                            ),
                    child: const Text('Авах'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.lossSoft,
                      foregroundColor: AppColors.loss,
                      minimumSize: const Size(0, 40),
                    ),
                    onPressed: !canTrade
                        ? null
                        : () => _showTradeDialog(
                              context: context,
                              symbol: q.symbol,
                              name: q.name,
                              currentPrice: price,
                              isBuy: false,
                            ),
                    child: const Text('Зарах'),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'TradingView дээр нээх',
                  icon: const Icon(Icons.open_in_new_rounded, size: 20),
                  onPressed: () => launchUrl(
                    Uri.parse('https://www.tradingview.com/chart/?symbol=BINANCE:${q.symbol}USDT'),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Тойм таб: татсан бодит ханшаас өнөөдрийн зах зээлийн тоймыг гаргана.
  Widget _buildSummaryTab({Key? key}) {
    return Consumer<MseMarketProvider>(
      builder: (context, mse, _) {
        final quotes = [
          for (final s in mse.visibleSecurities)
            if (mse.quoteFor(s.symbol) != null) mse.quoteFor(s.symbol)!
        ];
        if (quotes.isEmpty) {
          return ListView(
            key: key,
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              const SizedBox(height: 160),
              Center(
                child: mse.isLoading
                    ? const CircularProgressIndicator()
                    : const Text('Ханшийн мэдээлэл алга'),
              ),
            ],
          );
        }
        final traded = quotes.where((q) => q.tradedToday).toList();
        final gainers = [...traded]
          ..sort((a, b) => b.changePercent.compareTo(a.changePercent));
        final losers = [...traded]
          ..sort((a, b) => a.changePercent.compareTo(b.changePercent));
        final active = [...traded]
          ..sort((a, b) => b.turnover.compareTo(a.turnover));
        final up = traded.where((q) => q.change > 0).length;
        final down = traded.where((q) => q.change < 0).length;
        final flat = traded.length - up - down;
        final turnover = traded.fold<double>(0, (a, q) => a + q.turnover);
        const cats = ['I', 'II', 'III'];
        // Вэб хувилбарт ханш нь нийтлэгдсэн snapshot-ийн цагийнх.
        final updated = mse.snapshotTime ?? mse.lastUpdated;

        return ListView(
          key: key,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: AppColors.hero,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${cats[mse.category - 1]} ангилал · ${quotes.length} хувьцаа'
                    '${updated == null ? '' : ' · ${DateFormat('MM/dd HH:mm').format(updated)}'}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  Text('Арилжааны дүн',
                      style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  Text(Fmt.mnt(turnover, compact: true),
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6)),
                  const SizedBox(height: 14),
                  // Өссөн / буурсан харьцааны зурвас
                  if (traded.isNotEmpty)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: SizedBox(
                        height: 8,
                        child: Row(
                          children: [
                            if (up > 0) Expanded(flex: up, child: Container(color: const Color(0xFF5BE49B))),
                            if (flat > 0) Expanded(flex: flat, child: Container(color: Colors.white38)),
                            if (down > 0) Expanded(flex: down, child: Container(color: const Color(0xFFFF8A8E))),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: StatTile('Арилжсан', '${traded.length}', light: true)),
                      Expanded(child: StatTile('Өссөн', '$up', light: true, valueColor: const Color(0xFF7CF0B0))),
                      Expanded(child: StatTile('Буурсан', '$down', light: true, valueColor: const Color(0xFFFFB4B6))),
                      Expanded(child: StatTile('Хэвээр', '$flat', light: true)),
                    ],
                  ),
                ],
              ),
            ),
            _summaryList('Хамгийн их өссөн', Icons.trending_up_rounded,
                gainers.where((q) => q.change > 0).take(5), mse),
            _summaryList('Хамгийн их буурсан', Icons.trending_down_rounded,
                losers.where((q) => q.change < 0).take(5), mse),
            _summaryList('Хамгийн идэвхтэй', Icons.local_fire_department_rounded,
                active.take(5), mse,
                showTurnover: true),
          ],
        );
      },
    );
  }

  Widget _summaryList(
    String title,
    IconData icon,
    Iterable<MseQuote> items,
    MseMarketProvider mse, {
    bool showTurnover = false,
  }) {
    final list = items.toList();
    if (list.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title,
            trailing: Icon(icon, size: 20, color: _muted)),
        SurfaceCard(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              for (var i = 0; i < list.length; i++) ...[
                if (i > 0) const Divider(indent: 66, endIndent: 12),
                AssetRow(
                  symbol: list[i].symbol,
                  name: mse.securityFor(list[i].symbol)?.name ?? '',
                  price: showTurnover
                      ? Fmt.mnt(list[i].turnover, compact: true)
                      : Fmt.mnt(list[i].price),
                  change: list[i].changePercent / 100,
                  onTap: () {
                    final sec = mse.securityFor(list[i].symbol);
                    if (sec != null) _showStockDetails(sec);
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// Авах/зарах цонх.
  void _showTradeDialog({
    required BuildContext context,
    required String symbol,
    required String name,
    required double currentPrice,
    required bool isBuy,
  }) {
    final portfolioProvider = Provider.of<PortfolioProvider>(context, listen: false);
    final TextEditingController quantityController = TextEditingController();
    final action = isBuy ? 'Авах' : 'Зарах';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: Text(
              '$action $name ($symbol)',
              overflow: TextOverflow.ellipsis,
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Одоогийн ханш: ${Fmt.mnt(currentPrice)}'),
                SizedBox(height: 8),
                Text(isBuy
                    ? 'Дансны үлдэгдэл: ${Fmt.mnt(portfolioProvider.cashBalance)}'
                    : 'Эзэмшиж буй: ${Fmt.count(_getQuantityOwned(portfolioProvider, symbol))} ширхэг'),
                SizedBox(height: 16),
                TextField(
                  controller: quantityController,
                  decoration: InputDecoration(
                    labelText: '${isBuy ? 'Авах' : 'Зарах'} ширхэг',
                    prefixIcon: Icon(Icons.numbers_rounded),
                  ),
                  keyboardType: TextInputType.numberWithOptions(decimal: true),
                  onChanged: (value) {
                    setState(() {}); // Update the UI when quantity changes
                  },
                ),
                SizedBox(height: 8),
                Builder(
                  builder: (context) {
                    final quantity = double.tryParse(quantityController.text) ?? 0;
                    final totalValue = quantity * currentPrice;
                    final canAfford = isBuy
                        ? portfolioProvider.cashBalance >= totalValue
                        : _getQuantityOwned(portfolioProvider, symbol) >= quantity;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Нийт үнэ: ${Fmt.mnt(totalValue)}',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        if (isBuy && quantity > 0) Text(
                          'Үлдэгдэл: ${Fmt.mnt(portfolioProvider.cashBalance - totalValue)}',
                          style: TextStyle(
                            color: canAfford ? AppColors.gain : AppColors.loss,
                          ),
                        ),
                        if (!canAfford && quantity > 0) Text(
                          isBuy ? 'Үлдэгдэл хүрэлцэхгүй байна' : 'Хангалттай хувьцаа байхгүй байна',
                          style: TextStyle(color: AppColors.loss),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                child: Text('Цуцлах'),
                onPressed: () {
                  Navigator.of(ctx).pop();
                },
              ),
              Builder(
                builder: (context) {
                  final quantity = double.tryParse(quantityController.text) ?? 0;
                  final totalValue = quantity * currentPrice;
                  final canAfford = isBuy
                      ? portfolioProvider.cashBalance >= totalValue
                      : _getQuantityOwned(portfolioProvider, symbol) >= quantity;

                  return FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: isBuy ? AppColors.gain : AppColors.loss,
                    ),
                    child: Text(action),
                    onPressed: quantity > 0 && canAfford ? () async {
                      // Арилжааны цонхыг хаахаас өмнө дэлгэцийн (State)
                      // context-оос авна. Хаагдсан цонхны context-ийг await-ийн
                      // дараа ашиглавал "deactivated widget" алдаа гарна.
                      final screenContext = this.context;
                      final navigator = Navigator.of(screenContext);
                      final messenger = ScaffoldMessenger.of(screenContext);
                      Navigator.of(ctx).pop();

                      // Show loading indicator
                      showDialog(
                        context: screenContext,
                        barrierDismissible: false,
                        builder: (BuildContext context) {
                          return Dialog(
                            child: Padding(
                              padding: const EdgeInsets.all(20.0),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircularProgressIndicator(),
                                  SizedBox(width: 20),
                                  Text('${isBuy ? 'Худалдан авалт' : 'Заралт'} боловсруулж байна...'),
                                ],
                              ),
                            ),
                          );
                        },
                      );

                      try {
                        // Execute the trade
                        final success = isBuy
                            ? await portfolioProvider.buyStock(symbol, quantity, currentPrice)
                            : await portfolioProvider.sellStock(symbol, quantity, currentPrice);

                        // Close loading dialog
                        navigator.pop();

                        if (success) {
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text('Амжилттай ${isBuy ? 'худалдан авлаа' : 'зарлаа'}'),
                              backgroundColor: AppColors.gain,
                            ),
                          );
                        } else {
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(isBuy
                                  ? 'Худалдан авалт амжилтгүй боллоо'
                                  : 'Заралт амжилтгүй боллоо'),
                              backgroundColor: AppColors.loss,
                            ),
                          );
                        }
                      } catch (e) {
                        navigator.pop();
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text('Алдаа гарлаа: $e'),
                            backgroundColor: AppColors.loss,
                          ),
                        );
                      }
                    } : null,
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }

  double _getQuantityOwned(PortfolioProvider provider, String symbol) {
    final holding = provider.holdings.firstWhere(
          (h) => h.symbol == symbol,
      orElse: () => Holding(symbol: symbol, quantity: 0, averageCost: 0),
    );
    return holding.quantity;
  }
}
