import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/categories.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../domain/entities/budget.dart';
import '../../domain/entities/sync_status.dart';
import '../../domain/entities/transaction.dart';
import '../../domain/usecases/budget_usecases.dart';
import '../bloc/budget/budget_bloc.dart';
import '../bloc/budget/budget_event.dart';
import '../bloc/budget/budget_state.dart';
import '../bloc/transaction_bloc.dart';
import '../bloc/transaction_state.dart';
import '../widgets/responsive_layout.dart';
import '../widgets/state_views.dart';

/// Halaman pengelolaan Anggaran Bulanan per kategori pengeluaran.
class BudgetsPage extends StatefulWidget {
  const BudgetsPage({super.key});

  @override
  State<BudgetsPage> createState() => _BudgetsPageState();
}

class _BudgetsPageState extends State<BudgetsPage> {
  late int _month;
  late int _year;
  final _calculator = const CalculateBudgetUsage();

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = now.month;
    _year = now.year;
    context.read<BudgetBloc>().add(LoadBudgets(month: _month, year: _year));
  }

  void _changeMonth(int delta) {
    final target = DateTime(_year, _month + delta, 1);
    setState(() {
      _month = target.month;
      _year = target.year;
    });
    context.read<BudgetBloc>().add(LoadBudgets(month: _month, year: _year));
  }

  void _openAddOrEditBudget([Budget? existing]) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AddEditBudgetPage(
          budget: existing,
          initialMonth: _month,
          initialYear: _year,
        ),
      ),
    );
  }

  Future<void> _confirmDelete(Budget budget) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text(
          'Hapus Anggaran?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Yakin mau hapus anggaran "${budget.category}" untuk ${DateFormatter.getMonthName(budget.month)} ${budget.year}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.expenseColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (ok == true && mounted) {
      context.read<BudgetBloc>().add(
            DeleteBudgetEvent(
              id: budget.id,
              month: _month,
              year: _year,
            ),
          );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Anggaran berhasil dihapus')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Anggaran Bulanan'),
      ),
      body: BlocListener<BudgetBloc, BudgetState>(
        listener: (context, state) {
          if (state is BudgetError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: AppTheme.expenseColor,
              ),
            );
            context
                .read<BudgetBloc>()
                .add(LoadBudgets(month: _month, year: _year));
          }
        },
        child: Column(
        children: [
          ResponsiveContainer(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chevron_left_rounded),
                      tooltip: 'Bulan Sebelumnya',
                      onPressed: () => _changeMonth(-1),
                    ),
                    Expanded(
                      child: Text(
                        '${DateFormatter.getMonthName(_month)} $_year',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right_rounded),
                      tooltip: 'Bulan Berikutnya',
                      onPressed: () => _changeMonth(1),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: BlocBuilder<TransactionBloc, TransactionState>(
              builder: (context, txState) {
                final transactions = txState is TransactionLoaded
                    ? txState.transactions
                    : <Transaction>[];

                return BlocBuilder<BudgetBloc, BudgetState>(
                  builder: (context, budgetState) {
                    if (budgetState is BudgetInitial ||
                        budgetState is BudgetLoading) {
                      return const AppLoadingView(
                        message: 'Menghitung anggaran bulan ini...',
                      );
                    }

                    if (budgetState is BudgetError) {
                      return AppErrorView(
                        title: 'Gagal memuat anggaran',
                        message: budgetState.message,
                        onRetry: () => context
                            .read<BudgetBloc>()
                            .add(LoadBudgets(month: _month, year: _year)),
                      );
                    }

                    final budgets = budgetState is BudgetLoaded
                        ? budgetState.budgets
                        : <Budget>[];

                    if (budgets.isEmpty) {
                      return SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: ResponsiveContainer(
                          child: AppEmptyView(
                            icon: Icons.account_balance_wallet_outlined,
                            title:
                                'Belum ada anggaran di ${DateFormatter.getMonthName(_month)} $_year',
                            subtitle:
                                'Pasang batas pengeluaran per kategori biar jajanmu tetap terkontrol setiap bulan.',
                            actionLabel: 'Buat Anggaran',
                            onAction: () => _openAddOrEditBudget(),
                          ),
                        ),
                      );
                    }

                    final usages = _calculator(
                      budgets: budgets,
                      transactions: transactions,
                    );

                    final totalBudget = budgets.fold<double>(
                      0.0,
                      (sum, b) => sum + b.amount,
                    );
                    final totalSpent = usages.fold<double>(
                      0.0,
                      (sum, u) => sum + u.spentAmount,
                    );

                    return ResponsiveContainer(
                      child: ListView(
                        padding: const EdgeInsets.only(bottom: 96),
                        children: [
                          // Ringkasan Total Anggaran Bulan Ini
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: _BudgetSummaryCell(
                                      label: 'Total Batas',
                                      value: CurrencyFormatter.format(totalBudget),
                                      color: Theme.of(context).colorScheme.primary,
                                    ),
                                  ),
                                  Container(
                                    height: 28,
                                    width: 1,
                                    color: isDark
                                        ? Colors.white12
                                        : Colors.grey.shade200,
                                  ),
                                  Expanded(
                                    child: _BudgetSummaryCell(
                                      label: 'Terpakai',
                                      value: CurrencyFormatter.format(totalSpent),
                                      color: totalSpent > totalBudget
                                          ? AppTheme.expenseColor
                                          : AppTheme.incomeColor,
                                    ),
                                  ),
                                  Container(
                                    height: 28,
                                    width: 1,
                                    color: isDark
                                        ? Colors.white12
                                        : Colors.grey.shade200,
                                  ),
                                  Expanded(
                                    child: _BudgetSummaryCell(
                                      label: 'Sisa Total',
                                      value: CurrencyFormatter.format(
                                        totalBudget - totalSpent,
                                      ),
                                      color: (totalBudget - totalSpent) >= 0
                                          ? AppTheme.secondaryColor
                                          : AppTheme.expenseColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          ...usages.map(
                            (usage) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: BudgetCard(
                                usage: usage,
                                onEdit: () => _openAddOrEditBudget(usage.budget),
                                onDelete: () => _confirmDelete(usage.budget),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_budgets',
        onPressed: () => _openAddOrEditBudget(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah Anggaran'),
      ),
    );
  }
}

class _BudgetSummaryCell extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _BudgetSummaryCell({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: Colors.grey),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu progress anggaran per kategori lengkap dengan indikator hampir habis / melewati batas.
class BudgetCard extends StatelessWidget {
  final BudgetUsage usage;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const BudgetCard({
    super.key,
    required this.usage,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final catInfo = AppCategories.getCategoryInfo(usage.budget.category, 'expense');
    final progress = (usage.usagePercentage / 100).clamp(0.0, 1.0);

    final (badgeText, badgeColor) = switch (usage.status) {
      BudgetAlertStatus.safe => ('Aman 👍', AppTheme.incomeColor),
      BudgetAlertStatus.warning => ('Hampir Habis ⚠️', AppTheme.warningColor),
      BudgetAlertStatus.exceeded => ('Melewati Batas 🔥', AppTheme.expenseColor),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: catInfo.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(catInfo.icon, color: catInfo.color, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${catInfo.emoji} ${usage.budget.category}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Batas: ${CurrencyFormatter.format(usage.budget.amount)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    badgeText,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: badgeColor,
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (action) {
                    if (action == 'edit') onEdit();
                    if (action == 'delete') onDelete();
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Ubah')),
                    PopupMenuItem(value: 'delete', child: Text('Hapus')),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 9,
                backgroundColor: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : const Color(0xFFEEF1F7),
                valueColor: AlwaysStoppedAnimation<Color>(badgeColor),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Terpakai: ${CurrencyFormatter.format(usage.spentAmount)} (${usage.usagePercentage.toStringAsFixed(0)}%)',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                Text(
                  usage.remainingAmount >= 0
                      ? 'Sisa: ${CurrencyFormatter.format(usage.remainingAmount)}'
                      : 'Lebih: ${CurrencyFormatter.format(usage.remainingAmount.abs())}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: usage.remainingAmount >= 0
                        ? AppTheme.incomeColor
                        : AppTheme.expenseColor,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Halaman tambah/ubah anggaran bulanan untuk kategori pengeluaran tertentu.
class AddEditBudgetPage extends StatefulWidget {
  final Budget? budget;
  final int initialMonth;
  final int initialYear;

  const AddEditBudgetPage({
    super.key,
    this.budget,
    required this.initialMonth,
    required this.initialYear,
  });

  bool get isEditing => budget != null;

  @override
  State<AddEditBudgetPage> createState() => _AddEditBudgetPageState();
}

class _AddEditBudgetPageState extends State<AddEditBudgetPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  late String _category;
  late int _month;
  late int _year;

  @override
  void initState() {
    super.initState();
    final existing = widget.budget;
    if (existing != null) {
      _category = existing.category;
      _month = existing.month;
      _year = existing.year;
      _amountController = TextEditingController(
        text: existing.amount.truncateToDouble() == existing.amount
            ? existing.amount.toInt().toString()
            : existing.amount.toString(),
      );
    } else {
      _category = AppCategories.getExpenseCategoryNames().first;
      _month = widget.initialMonth;
      _year = widget.initialYear;
      _amountController = TextEditingController();
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final cleaned = _amountController.text
        .replaceAll('.', '')
        .replaceAll(',', '.')
        .replaceAll('Rp', '')
        .trim();
    final amount = double.tryParse(cleaned);
    if (amount == null || amount <= 0) return;

    final now = DateTime.now();
    final budget = Budget(
      id: widget.budget?.id ?? const Uuid().v4(),
      userId: widget.budget?.userId,
      category: _category,
      amount: amount,
      month: _month,
      year: _year,
      createdAt: widget.budget?.createdAt ?? now,
      updatedAt: now,
      syncStatus: SyncStatus.pending,
    );

    context.read<BudgetBloc>().add(SaveBudgetEvent(budget));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Ubah Anggaran' : 'Buat Anggaran Bulanan'),
      ),
      body: BlocListener<BudgetBloc, BudgetState>(
        listener: (context, state) {
          if (state is BudgetError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: AppTheme.expenseColor,
              ),
            );
          }
        },
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: ResponsiveContainer(
            maxWidth: 620,
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Periode: ${DateFormatter.getMonthName(_month)} $_year',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Kategori Pengeluaran',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: AppCategories.expenseCategories.map((cat) {
                              final selected = _category == cat.name;
                              return ChoiceChip(
                                label: Text('${cat.emoji} ${cat.name}'),
                                selected: selected,
                                showCheckmark: false,
                                onSelected: widget.isEditing
                                    ? null
                                    : (_) => setState(() => _category = cat.name),
                                selectedColor: cat.color.withValues(
                                  alpha: isDark ? 0.25 : 0.16,
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 20),
                          const Text(
                            'Batas Nominal Anggaran (Rp)',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _amountController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              prefixText: 'Rp ',
                              hintText: '500000',
                              prefixIcon: Icon(Icons.savings_outlined),
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return 'Nominal anggaran wajib diisi';
                              }
                              final cleaned = val
                                  .replaceAll('.', '')
                                  .replaceAll(',', '.')
                                  .replaceAll('Rp', '')
                                  .trim();
                              final parsed = double.tryParse(cleaned);
                              if (parsed == null || parsed <= 0) {
                                return 'Masukkan nominal lebih dari 0';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: _save,
                      icon: const Icon(Icons.check_circle_rounded),
                      label: Text(
                        widget.isEditing ? 'Perbarui Anggaran' : 'Simpan Anggaran',
                      ),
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
