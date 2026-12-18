import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/constants/categories.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../domain/entities/financial_statistics.dart';
import '../../domain/entities/transaction.dart';
import '../../domain/usecases/calculate_statistics.dart';
import '../bloc/transaction_bloc.dart';
import '../bloc/transaction_event.dart';
import '../bloc/transaction_state.dart';
import '../widgets/chart_widgets.dart';
import '../widgets/responsive_layout.dart';
import '../widgets/state_views.dart';
import 'add_edit_transaction_page.dart';
import 'pdf_preview_page.dart';

/// Halaman statistik keuangan dengan tab Bulanan, 3 Bulan, dan Tahunan,
/// visualisasi grafik interaktif, dan ekspor laporan PDF.
class StatisticsPage extends StatefulWidget {
  const StatisticsPage({super.key});

  @override
  State<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends State<StatisticsPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  late int _selectedYear;
  late int _selectedMonth;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    final now = DateTime.now();
    _selectedYear = now.year;
    _selectedMonth = now.month;
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _resetToToday() {
    final now = DateTime.now();
    setState(() {
      _selectedYear = now.year;
      _selectedMonth = now.month;
    });
  }

  bool get _isCurrentPeriod {
    final now = DateTime.now();
    return _selectedYear == now.year && _selectedMonth == now.month;
  }

  void _previousPeriod(PeriodType type) {
    setState(() {
      if (type == PeriodType.monthly) {
        if (_selectedMonth == 1) {
          _selectedMonth = 12;
          _selectedYear--;
        } else {
          _selectedMonth--;
        }
      } else if (type == PeriodType.threeMonths) {
        if (_selectedMonth <= 3) {
          _selectedMonth = _selectedMonth + 9;
          _selectedYear--;
        } else {
          _selectedMonth -= 3;
        }
      } else {
        _selectedYear--;
      }
    });
  }

  void _nextPeriod(PeriodType type) {
    setState(() {
      if (type == PeriodType.monthly) {
        if (_selectedMonth == 12) {
          _selectedMonth = 1;
          _selectedYear++;
        } else {
          _selectedMonth++;
        }
      } else if (type == PeriodType.threeMonths) {
        if (_selectedMonth >= 10) {
          _selectedMonth = _selectedMonth - 9;
          _selectedYear++;
        } else {
          _selectedMonth += 3;
        }
      } else {
        _selectedYear++;
      }
    });
  }

  PeriodStatistics _computeStats(List<Transaction> transactions, PeriodType type) {
    switch (type) {
      case PeriodType.monthly:
        return FinancialStatisticsCalculator.calculateMonthly(
          allTransactions: transactions,
          year: _selectedYear,
          month: _selectedMonth,
        );
      case PeriodType.threeMonths:
        return FinancialStatisticsCalculator.calculateThreeMonths(
          allTransactions: transactions,
          endYear: _selectedYear,
          endMonth: _selectedMonth,
        );
      case PeriodType.yearly:
        return FinancialStatisticsCalculator.calculateYearly(
          allTransactions: transactions,
          year: _selectedYear,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Statistik Keuangan'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: ResponsiveContainer(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Container(
              height: 44,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF171F33)
                    : const Color(0xFFECEFF6),
                borderRadius: BorderRadius.circular(16),
              ),
              child: TabBar(
                controller: _tabController,
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  color: primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                labelColor: Colors.white,
                unselectedLabelColor:
                    isDark ? Colors.grey.shade300 : Colors.grey.shade700,
                labelStyle: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
                tabs: const [
                  Tab(text: 'Bulanan'),
                  Tab(text: '3 Bulan'),
                  Tab(text: 'Tahunan'),
                ],
              ),
            ),
          ),
        ),
      ),
      body: BlocBuilder<TransactionBloc, TransactionState>(
        builder: (context, state) {
          if (state is TransactionInitial || state is TransactionLoading) {
            return const AppLoadingView(message: 'Lagi nyusun grafik statistikmu...');
          }

          if (state is TransactionError) {
            return AppErrorView(
              title: 'Statistik gagal dimuat',
              message: state.message,
              onRetry: () => context.read<TransactionBloc>().add(LoadTransactions()),
            );
          }

          final allTransactions =
              state is TransactionLoaded ? state.transactions : <Transaction>[];

          return TabBarView(
            controller: _tabController,
            children: [
              _buildPeriodTab(allTransactions, PeriodType.monthly),
              _buildPeriodTab(allTransactions, PeriodType.threeMonths),
              _buildPeriodTab(allTransactions, PeriodType.yearly),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPeriodTab(List<Transaction> allTransactions, PeriodType type) {
    final stats = _computeStats(allTransactions, type);
    final isWide = !ResponsiveBreakpoints.isCompact(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: ResponsiveContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildPeriodSelectorHeader(stats, type),
            const SizedBox(height: 16),

            if (stats.transactionCount == 0) ...[
              AppEmptyView(
                icon: Icons.bar_chart_rounded,
                title: 'Belum ada data di ${stats.periodTitle}',
                subtitle:
                    'Belum ada pemasukan atau pengeluaran yang tercatat di periode ini. Yuk catat atau geser ke periode lain!',
                actionLabel: 'Catat Transaksi',
                onAction: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const AddEditTransactionPage(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 24),
            ] else ...[
              _buildOverviewCards(stats, isWide),
              const SizedBox(height: 16),

              if (stats.comparison != null) ...[
                _buildComparisonCard(stats),
                const SizedBox(height: 16),
              ],

              if (type == PeriodType.yearly &&
                  (stats.highestIncomeMonth != null ||
                      stats.highestExpenseMonth != null)) ...[
                _buildYearlyHighlights(stats),
                const SizedBox(height: 16),
              ],

              _buildExportPdfBanner(stats),
              const SizedBox(height: 18),

              if (isWide && stats.monthlyBreakdown.length > 1)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _buildSectionCard(
                        title: 'Arus Kas per Bulan',
                        subtitle: 'Perbandingan pemasukan & pengeluaran',
                        child: IncomeExpenseBarChart(
                          monthlyStats: stats.monthlyBreakdown,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildSectionCard(
                        title: 'Tren Keuangan',
                        subtitle: 'Pergerakan arus kas periode ini',
                        child: FinancialTrendLineChart(
                          stats: stats.monthlyBreakdown,
                        ),
                      ),
                    ),
                  ],
                )
              else ...[
                _buildSectionCard(
                  title: type == PeriodType.monthly
                      ? 'Perbandingan Pemasukan & Pengeluaran'
                      : 'Pemasukan & Pengeluaran per Bulan',
                  subtitle: 'Sentuh batang grafik untuk lihat nominal detail',
                  child: IncomeExpenseBarChart(
                    monthlyStats: stats.monthlyBreakdown,
                  ),
                ),
                if (stats.monthlyBreakdown.length > 1) ...[
                  const SizedBox(height: 16),
                  _buildSectionCard(
                    title: 'Tren Keuangan',
                    subtitle: 'Pergerakan arus kas selama periode',
                    child: FinancialTrendLineChart(stats: stats.monthlyBreakdown),
                  ),
                ],
              ],
              const SizedBox(height: 16),

              if (isWide && stats.expenseCategories.isNotEmpty)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _buildSectionCard(
                        title: 'Kategori Pengeluaran',
                        subtitle: 'Sentuh bagian donat untuk fokus kategori',
                        child: CategoryDonutChart(
                          categoryStats: stats.expenseCategories,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildCategoryBreakdownList(stats.expenseCategories),
                    ),
                  ],
                )
              else ...[
                _buildSectionCard(
                  title: 'Kategori Pengeluaran',
                  subtitle: 'Distribusi dan proporsi alokasi pengeluaranmu',
                  child: CategoryDonutChart(
                    categoryStats: stats.expenseCategories,
                  ),
                ),
                if (stats.expenseCategories.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _buildCategoryBreakdownList(stats.expenseCategories),
                ],
              ],
              const SizedBox(height: 28),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPeriodSelectorHeader(PeriodStatistics stats, PeriodType type) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left_rounded),
              tooltip: 'Periode Sebelumnya',
              style: IconButton.styleFrom(
                backgroundColor: isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : const Color(0xFFF3F5FA),
              ),
              onPressed: () => _previousPeriod(type),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    stats.periodTitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${DateFormatter.formatNumeric(stats.startDate)} - ${DateFormatter.formatNumeric(stats.endDate)}',
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                    ),
                  ),
                  if (!_isCurrentPeriod) ...[
                    const SizedBox(height: 6),
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: _resetToToday,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .primary
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Kembali ke Bulan Ini',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right_rounded),
              tooltip: 'Periode Berikutnya',
              style: IconButton.styleFrom(
                backgroundColor: isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : const Color(0xFFF3F5FA),
              ),
              onPressed: () => _nextPeriod(type),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewCards(PeriodStatistics stats, bool isWide) {
    final tiles = [
      _buildMetricTile(
        title: 'Pemasukan',
        valueText: CurrencyFormatter.format(stats.totalIncome),
        color: AppTheme.incomeColor,
        icon: Icons.south_west_rounded,
      ),
      _buildMetricTile(
        title: 'Pengeluaran',
        valueText: CurrencyFormatter.format(stats.totalExpense),
        color: AppTheme.expenseColor,
        icon: Icons.north_east_rounded,
      ),
      _buildMetricTile(
        title: 'Saldo Bersih',
        valueText: CurrencyFormatter.format(stats.netBalance),
        color: stats.netBalance >= 0
            ? Theme.of(context).colorScheme.primary
            : AppTheme.expenseColor,
        icon: Icons.account_balance_wallet_rounded,
      ),
      _buildMetricTile(
        title: 'Transaksi',
        valueText: '${stats.transactionCount} Catatan',
        color: AppTheme.secondaryColor,
        icon: Icons.receipt_long_rounded,
      ),
    ];

    if (isWide) {
      return Row(
        children: [
          for (int i = 0; i < tiles.length; i++) ...[
            Expanded(child: tiles[i]),
            if (i < tiles.length - 1) const SizedBox(width: 12),
          ],
        ],
      );
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: tiles[0]),
            const SizedBox(width: 12),
            Expanded(child: tiles[1]),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: tiles[2]),
            const SizedBox(width: 12),
            Expanded(child: tiles[3]),
          ],
        ),
      ],
    );
  }

  Widget _buildMetricTile({
    required String title,
    required String valueText,
    required Color color,
    required IconData icon,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 15, color: color),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              valueText,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: color,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComparisonCard(PeriodStatistics stats) {
    final comp = stats.comparison!;
    final expenseDiff = stats.totalExpense - comp.previousExpense;
    final isExpenseHigher = expenseDiff > 0;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final statusColor =
        isExpenseHigher ? AppTheme.expenseColor : AppTheme.incomeColor;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                isExpenseHigher
                    ? Icons.trending_up_rounded
                    : Icons.trending_down_rounded,
                color: statusColor,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Dibanding Periode Sebelumnya',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    comp.expenseChangePercentage != null
                        ? 'Pengeluaran ${comp.expenseChangePercentage! >= 0 ? "naik" : "turun"} ${comp.expenseChangePercentage!.abs().toStringAsFixed(1)}% (Sebelumnya: ${CurrencyFormatter.format(comp.previousExpense)})'
                        : 'Belum ada data di periode sebelumnya buat dibandingkan.',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildYearlyHighlights(PeriodStatistics stats) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Sorotan Tahun Ini ✨',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
            ),
            const SizedBox(height: 10),
            if (stats.highestIncomeMonth != null && stats.highestIncomeAmount > 0)
              Row(
                children: [
                  const Icon(
                    Icons.emoji_events_rounded,
                    size: 18,
                    color: AppTheme.incomeColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Pemasukan Paling Cuan: ${stats.highestIncomeMonth} (${CurrencyFormatter.format(stats.highestIncomeAmount)})',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            if (stats.highestExpenseMonth != null && stats.highestExpenseAmount > 0) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.local_fire_department_rounded,
                    size: 18,
                    color: AppTheme.expenseColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Pengeluaran Paling Ramai: ${stats.highestExpenseMonth} (${CurrencyFormatter.format(stats.highestExpenseAmount)})',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildExportPdfBanner(PeriodStatistics stats) {
    final primary = Theme.of(context).colorScheme.primary;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Card(
      color: primary.withValues(alpha: isDark ? 0.18 : 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: primary.withValues(alpha: 0.25)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PdfPreviewPage(statistics: stats),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: primary,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.picture_as_pdf_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ekspor Laporan PDF',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                        color: primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Download / cetak ringkasan rapi ${stats.periodTitle}',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.grey.shade300 : Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios_rounded, size: 15, color: primary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11.5,
                color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryBreakdownList(List<CategoryStat> categoryStats) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Rincian Pengeluaran per Kategori',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5),
            ),
            const SizedBox(height: 14),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: categoryStats.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final cat = categoryStats[index];
                final catInfo =
                    AppCategories.getCategoryInfo(cat.categoryName, 'expense');
                final progress = (cat.percentage / 100).clamp(0.0, 1.0);

                return Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: catInfo.color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(catInfo.icon, size: 18, color: catInfo.color),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${catInfo.emoji} ${cat.categoryName}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                              Text(
                                '${cat.count} transaksi • ${cat.percentage.toStringAsFixed(1)}%',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isDark
                                      ? Colors.grey.shade400
                                      : Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          CurrencyFormatter.format(cat.amount),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            color: AppTheme.expenseColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 6,
                        backgroundColor: isDark
                            ? Colors.white.withValues(alpha: 0.06)
                            : const Color(0xFFEEF1F7),
                        valueColor: AlwaysStoppedAnimation<Color>(catInfo.color),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
