import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/entities/financial_statistics.dart';
import '../../domain/entities/transaction.dart';
import '../../domain/usecases/calculate_statistics.dart';
import '../bloc/budget/budget_bloc.dart';
import '../bloc/budget/budget_event.dart';
import '../bloc/sync/sync_cubit.dart';
import '../bloc/theme_cubit.dart';
import '../bloc/transaction_bloc.dart';
import '../bloc/transaction_event.dart';
import '../bloc/transaction_state.dart';
import '../widgets/balance_hero_card.dart';
import '../widgets/chart_widgets.dart';
import '../widgets/monthly_health_card.dart';
import '../widgets/responsive_layout.dart';
import '../widgets/state_views.dart';
import '../widgets/sync_status_badge.dart';
import '../widgets/transaction_tile.dart';
import 'add_edit_transaction_page.dart';
import 'all_transactions_page.dart';
import 'budgets_page.dart';
import 'pdf_preview_page.dart';
import 'settings_page.dart';
import 'statistics_page.dart';

/// Halaman utama aplikasi dengan navigasi responsif (Bottom NavigationBar pada
/// layar sempit dan NavigationRail pada layar lebar).
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    context.read<TransactionBloc>().add(LoadTransactions());
    context.read<BudgetBloc>().add(LoadBudgets(month: now.month, year: now.year));
    context.read<SyncCubit>().syncNow();
  }

  void _onTabSelected(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  static const _destinations = [
    (
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
      label: 'Beranda',
    ),
    (
      icon: Icons.receipt_long_outlined,
      selectedIcon: Icons.receipt_long_rounded,
      label: 'Transaksi',
    ),
    (
      icon: Icons.savings_outlined,
      selectedIcon: Icons.savings_rounded,
      label: 'Anggaran',
    ),
    (
      icon: Icons.bar_chart_outlined,
      selectedIcon: Icons.bar_chart_rounded,
      label: 'Statistik',
    ),
    (
      icon: Icons.tune_outlined,
      selectedIcon: Icons.tune_rounded,
      label: 'Pengaturan',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final pages = [
      _DashboardView(onNavigateToTab: _onTabSelected),
      const AllTransactionsPage(),
      const BudgetsPage(),
      const StatisticsPage(),
      const SettingsPage(),
    ];

    final useRail = MediaQuery.sizeOf(context).width >= 840;

    return Scaffold(
      body: useRail
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: _currentIndex,
                  onDestinationSelected: _onTabSelected,
                  labelType: NavigationRailLabelType.all,
                  leading: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppTheme.primaryColor, Color(0xFF7C3AED)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.account_balance_wallet_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                  ),
                  destinations: _destinations
                      .map(
                        (d) => NavigationRailDestination(
                          icon: Icon(d.icon),
                          selectedIcon: Icon(d.selectedIcon),
                          label: Text(d.label),
                        ),
                      )
                      .toList(),
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: IndexedStack(
                    index: _currentIndex,
                    children: pages,
                  ),
                ),
              ],
            )
          : IndexedStack(
              index: _currentIndex,
              children: pages,
            ),
      bottomNavigationBar: useRail
          ? null
          : Container(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? const Color(0xFF26314A)
                        : const Color(0xFFE8ECF4),
                  ),
                ),
              ),
              child: NavigationBar(
                selectedIndex: _currentIndex,
                onDestinationSelected: _onTabSelected,
                destinations: _destinations
                    .map(
                      (d) => NavigationDestination(
                        icon: Icon(d.icon),
                        selectedIcon: Icon(d.selectedIcon),
                        label: d.label,
                      ),
                    )
                    .toList(),
              ),
            ),
    );
  }
}

class _DashboardView extends StatelessWidget {
  final ValueChanged<int> onNavigateToTab;

  const _DashboardView({required this.onNavigateToTab});

  String _greetingText() {
    final hour = DateTime.now().hour;
    if (hour < 11) return 'Selamat pagi! ☀️';
    if (hour < 15) return 'Selamat siang! 🌤️';
    if (hour < 18) return 'Selamat sore! 🌅';
    return 'Selamat malam! 🌙';
  }

  Future<void> _refreshTransactions(BuildContext context) async {
    final bloc = context.read<TransactionBloc>();
    final budgetBloc = context.read<BudgetBloc>();
    final syncCubit = context.read<SyncCubit>();
    final now = DateTime.now();
    await syncCubit.syncNow();
    bloc.add(LoadTransactions());
    budgetBloc.add(LoadBudgets(month: now.month, year: now.year));
    try {
      await bloc.stream
          .firstWhere((s) => s is TransactionLoaded || s is TransactionError)
          .timeout(const Duration(seconds: 4));
    } catch (_) {
      // Abaikan timeout agar indikator refresh tetap tertutup rapi
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isTabletOrLarger = !ResponsiveBreakpoints.isCompact(context);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppTheme.primaryColor, Color(0xFF7C3AED)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.account_balance_wallet_rounded,
                color: Colors.white,
                size: 19,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'MyUang',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                  ),
                  Text(
                    _greetingText(),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          const Padding(
            padding: EdgeInsets.only(right: 2),
            child: Center(child: SyncStatusBadge(compact: true)),
          ),
          IconButton(
            icon: Icon(
              isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            ),
            tooltip: isDark ? 'Ganti ke Tema Terang' : 'Ganti ke Tema Gelap',
            onPressed: () {
              context
                  .read<ThemeCubit>()
                  .setTheme(isDark ? ThemeMode.light : ThemeMode.dark);
            },
          ),
          IconButton(
            icon: const Icon(Icons.tune_rounded),
            tooltip: 'Pengaturan',
            onPressed: () => onNavigateToTab(4),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: BlocBuilder<TransactionBloc, TransactionState>(
        builder: (context, state) {
          if (state is TransactionInitial || state is TransactionLoading) {
            return const AppLoadingView(message: 'Lagi ngitung saldo & catatanmu...');
          }

          if (state is TransactionError) {
            return AppErrorView(
              message: state.message,
              onRetry: () => context.read<TransactionBloc>().add(LoadTransactions()),
            );
          }

          final transactions =
              state is TransactionLoaded ? state.transactions : <Transaction>[];

          final totalIncome = transactions
              .where((t) => t.isIncome)
              .fold<double>(0.0, (sum, t) => sum + t.amount);

          final totalExpense = transactions
              .where((t) => t.isExpense)
              .fold<double>(0.0, (sum, t) => sum + t.amount);

          final cumulativeBalance = totalIncome - totalExpense;

          final currentMonthStats = FinancialStatisticsCalculator.calculateMonthly(
            allTransactions: transactions,
            year: now.year,
            month: now.month,
          );

          final recentTransactions = transactions.take(5).toList();

          return RefreshIndicator(
            onRefresh: () => _refreshTransactions(context),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(top: 12, bottom: 96),
              child: ResponsiveContainer(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isTabletOrLarger)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 11,
                            child: Column(
                              children: [
                                BalanceHeroCard(
                                  balance: cumulativeBalance,
                                  totalIncome: totalIncome,
                                  totalExpense: totalExpense,
                                ),
                                const SizedBox(height: 16),
                                _buildQuickActionButtons(context, currentMonthStats),
                              ],
                            ),
                          ),
                          const SizedBox(width: 18),
                          Expanded(
                            flex: 10,
                            child: Column(
                              children: [
                                MonthlyHealthCard(stats: currentMonthStats),
                                if (currentMonthStats.totalIncome > 0 ||
                                    currentMonthStats.totalExpense > 0) ...[
                                  const SizedBox(height: 16),
                                  _buildCompactChartCard(context, currentMonthStats),
                                ],
                              ],
                            ),
                          ),
                        ],
                      )
                    else ...[
                      BalanceHeroCard(
                        balance: cumulativeBalance,
                        totalIncome: totalIncome,
                        totalExpense: totalExpense,
                      ),
                      const SizedBox(height: 16),
                      _buildQuickActionButtons(context, currentMonthStats),
                      const SizedBox(height: 18),
                      MonthlyHealthCard(stats: currentMonthStats),
                      if (currentMonthStats.totalIncome > 0 ||
                          currentMonthStats.totalExpense > 0) ...[
                        const SizedBox(height: 18),
                        _buildCompactChartCard(context, currentMonthStats),
                      ],
                    ],
                    const SizedBox(height: 22),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'Catatan Terbaru ✨',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                          ),
                        ),
                        if (transactions.isNotEmpty)
                          TextButton.icon(
                            onPressed: () => onNavigateToTab(1),
                            icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                            iconAlignment: IconAlignment.end,
                            label: const Text('Lihat Semua'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (recentTransactions.isEmpty)
                      AppEmptyView(
                        icon: Icons.savings_rounded,
                        title: 'Dompetmu masih bersih nih!',
                        subtitle:
                            'Yuk mulai catat pemasukan atau jajan harianmu biar keuangan makin terkontrol.',
                        actionLabel: 'Catat Pertama',
                        onAction: () => _openAddTransaction(context),
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: recentTransactions.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final tx = recentTransactions[index];
                          return TransactionTile(
                            transaction: tx,
                            onTap: () => _openDetail(context, tx),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_dashboard',
        onPressed: () => _openAddTransaction(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Catat Transaksi',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  void _openAddTransaction(BuildContext context, [Transaction? tx]) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AddEditTransactionPage(transaction: tx),
      ),
    );
  }

  void _openDetail(BuildContext context, Transaction tx) {
    showTransactionDetailSheet(
      context: context,
      transaction: tx,
      onEdit: () => _openAddTransaction(context, tx),
      onDelete: () {
        showDeleteTransactionDialog(
          context: context,
          transaction: tx,
          onConfirmDelete: () {
            context.read<TransactionBloc>().add(DeleteTransactionEvent(tx.id));
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Catatan transaksi berhasil dihapus')),
            );
          },
        );
      },
    );
  }

  Widget _buildQuickActionButtons(
    BuildContext context,
    PeriodStatistics currentMonthStats,
  ) {
    return Row(
      children: [
        Expanded(
          child: _QuickActionPill(
            icon: Icons.add_circle_rounded,
            label: 'Catat Baru',
            color: AppTheme.primaryColor,
            onTap: () => _openAddTransaction(context),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _QuickActionPill(
            icon: Icons.savings_rounded,
            label: 'Anggaran',
            color: AppTheme.secondaryColor,
            onTap: () => onNavigateToTab(2),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _QuickActionPill(
            icon: Icons.pie_chart_rounded,
            label: 'Statistik',
            color: const Color(0xFF8B5CF6),
            onTap: () => onNavigateToTab(3),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _QuickActionPill(
            icon: Icons.picture_as_pdf_rounded,
            label: 'PDF',
            color: const Color(0xFFF97316),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PdfPreviewPage(statistics: currentMonthStats),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCompactChartCard(BuildContext context, PeriodStatistics stats) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Arus Kas Bulan Ini',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 2),
            Text(
              'Sentuh batang grafik untuk lihat detail nominal',
              style: TextStyle(
                fontSize: 11,
                color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 14),
            IncomeExpenseBarChart(monthlyStats: stats.monthlyBreakdown),
          ],
        ),
      ),
    );
  }
}

class _QuickActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionPill({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: isDark ? 0.2 : 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(height: 7),
              Text(
                label,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
