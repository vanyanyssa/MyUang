import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/constants/categories.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../domain/entities/transaction.dart';
import '../bloc/transaction_bloc.dart';
import '../bloc/transaction_event.dart';
import '../bloc/transaction_state.dart';
import '../widgets/responsive_layout.dart';
import '../widgets/state_views.dart';
import '../widgets/transaction_tile.dart';
import 'add_edit_transaction_page.dart';

/// Opsi pengurutan daftar transaksi.
enum SortOption { dateDesc, dateAsc, amountDesc, amountAsc }

/// Halaman daftar seluruh transaksi dengan fitur pencarian, filter jenis & kategori,
/// serta pengurutan.
class AllTransactionsPage extends StatefulWidget {
  const AllTransactionsPage({super.key});

  @override
  State<AllTransactionsPage> createState() => _AllTransactionsPageState();
}

class _AllTransactionsPageState extends State<AllTransactionsPage> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedType = 'all'; // 'all', 'income', 'expense'
  String _selectedCategory = 'all'; // 'all' or category name
  SortOption _sortOption = SortOption.dateDesc;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _selectedType = 'all';
      _selectedCategory = 'all';
    });
  }

  void _deleteWithConfirm(Transaction transaction) {
    showDeleteTransactionDialog(
      context: context,
      transaction: transaction,
      onConfirmDelete: () {
        context.read<TransactionBloc>().add(DeleteTransactionEvent(transaction.id));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Transaksi berhasil dihapus')),
        );
      },
    );
  }

  void _openDetail(Transaction transaction) {
    showTransactionDetailSheet(
      context: context,
      transaction: transaction,
      onEdit: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AddEditTransactionPage(transaction: transaction),
          ),
        );
      },
      onDelete: () => _deleteWithConfirm(transaction),
    );
  }

  List<String> get _availableCategories {
    if (_selectedType == 'income') {
      return AppCategories.getIncomeCategoryNames();
    }
    if (_selectedType == 'expense') {
      return AppCategories.getExpenseCategoryNames();
    }
    return {
      ...AppCategories.getExpenseCategoryNames(),
      ...AppCategories.getIncomeCategoryNames(),
    }.toList();
  }

  List<Transaction> _filterAndSort(List<Transaction> transactions) {
    var result = List<Transaction>.from(transactions);

    if (_selectedType != 'all') {
      result = result.where((t) => t.type == _selectedType).toList();
    }

    if (_selectedCategory != 'all') {
      result = result.where((t) => t.category == _selectedCategory).toList();
    }

    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      result = result.where((t) {
        final inNote = t.note.toLowerCase().contains(query);
        final inCat = t.category.toLowerCase().contains(query);
        final inAmount = t.amount.toString().contains(query);
        return inNote || inCat || inAmount;
      }).toList();
    }

    switch (_sortOption) {
      case SortOption.dateDesc:
        result.sort((a, b) => b.date.compareTo(a.date));
        break;
      case SortOption.dateAsc:
        result.sort((a, b) => a.date.compareTo(b.date));
        break;
      case SortOption.amountDesc:
        result.sort((a, b) => b.amount.compareTo(a.amount));
        break;
      case SortOption.amountAsc:
        result.sort((a, b) => a.amount.compareTo(b.amount));
        break;
    }

    return result;
  }

  String _sortLabel(SortOption option) {
    switch (option) {
      case SortOption.dateDesc:
        return 'Terbaru';
      case SortOption.dateAsc:
        return 'Terlama';
      case SortOption.amountDesc:
        return 'Terbesar';
      case SortOption.amountAsc:
        return 'Terkecil';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final categories = _availableCategories;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daftar Transaksi'),
        actions: [
          PopupMenuButton<SortOption>(
            tooltip: 'Urutkan Transaksi',
            initialValue: _sortOption,
            onSelected: (option) {
              setState(() {
                _sortOption = option;
              });
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.sort_rounded,
                      size: 16,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _sortLabel(_sortOption),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: SortOption.dateDesc,
                child: Text('Tanggal: Terbaru'),
              ),
              PopupMenuItem(
                value: SortOption.dateAsc,
                child: Text('Tanggal: Terlama'),
              ),
              PopupMenuItem(
                value: SortOption.amountDesc,
                child: Text('Nominal: Terbesar'),
              ),
              PopupMenuItem(
                value: SortOption.amountAsc,
                child: Text('Nominal: Terkecil'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Search & Filter Panel
          ResponsiveContainer(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Cari catatan, kategori, atau nominal...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {
                                _searchQuery = '';
                              });
                            },
                          )
                        : null,
                    isDense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                  onChanged: (val) {
                    setState(() {
                      _searchQuery = val.trim();
                    });
                  },
                ),
                const SizedBox(height: 10),
                // Type filter chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildTypeChip('Semua', 'all', null),
                      const SizedBox(width: 8),
                      _buildTypeChip('Pemasukan', 'income', AppTheme.incomeColor),
                      const SizedBox(width: 8),
                      _buildTypeChip('Pengeluaran', 'expense', AppTheme.expenseColor),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                // Category filter chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildCategoryChip('Semua Kategori', 'all'),
                      ...categories.map(
                        (cat) => Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: _buildCategoryChip(cat, cat),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // List area
          Expanded(
            child: BlocBuilder<TransactionBloc, TransactionState>(
              builder: (context, state) {
                if (state is TransactionInitial || state is TransactionLoading) {
                  return const AppLoadingView(message: 'Memuat riwayat transaksimu...');
                }

                if (state is TransactionError) {
                  return AppErrorView(
                    title: 'Gagal memuat transaksi',
                    message: state.message,
                    onRetry: () =>
                        context.read<TransactionBloc>().add(LoadTransactions()),
                  );
                }

                if (state is TransactionLoaded) {
                  final filtered = _filterAndSort(state.transactions);

                  if (filtered.isEmpty) {
                    final isDbEmpty = state.transactions.isEmpty;
                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: ResponsiveContainer(
                        child: AppEmptyView(
                          icon: isDbEmpty
                              ? Icons.receipt_long_rounded
                              : Icons.filter_alt_off_rounded,
                          title: isDbEmpty
                              ? 'Belum Ada Transaksi'
                              : 'Nggak Ketemu Nih',
                          subtitle: isDbEmpty
                              ? 'Catat pemasukan atau pengeluaran pertamamu biar riwayatnya muncul di sini.'
                              : 'Coba ubah kata kunci pencarian atau reset filter kategori.',
                          actionLabel:
                              isDbEmpty ? 'Tambah Transaksi' : 'Reset Filter',
                          onAction: isDbEmpty
                              ? () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => const AddEditTransactionPage(),
                                    ),
                                  );
                                }
                              : _resetFilters,
                        ),
                      ),
                    );
                  }

                  final filteredTotal = filtered.fold<double>(
                    0.0,
                    (sum, t) => sum + (t.isIncome ? t.amount : -t.amount),
                  );

                  return ResponsiveContainer(
                    child: Column(
                      children: [
                        // Ringkasan filter
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${filtered.length} transaksi ditampilkan',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: isDark
                                      ? Colors.grey.shade400
                                      : Colors.grey.shade600,
                                ),
                              ),
                              Text(
                                'Selisih: ${filteredTotal >= 0 ? '+' : '-'}${CurrencyFormatter.format(filteredTotal.abs())}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: filteredTotal >= 0
                                      ? AppTheme.incomeColor
                                      : AppTheme.expenseColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: ListView.separated(
                            padding: const EdgeInsets.only(bottom: 92),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final tx = filtered[index];
                              return TransactionTile(
                                transaction: tx,
                                showQuickActions: true,
                                onTap: () => _openDetail(tx),
                                onEdit: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          AddEditTransactionPage(transaction: tx),
                                    ),
                                  );
                                },
                                onDelete: () => _deleteWithConfirm(tx),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return const AppLoadingView();
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_transactions',
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AddEditTransactionPage()),
          );
        },
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }

  Widget _buildTypeChip(String label, String value, Color? activeColor) {
    final isSelected = _selectedType == value;
    final color = activeColor ?? Theme.of(context).colorScheme.primary;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      showCheckmark: false,
      onSelected: (_) {
        setState(() {
          _selectedType = value;
          _selectedCategory = 'all';
        });
      },
      selectedColor: color.withValues(alpha: 0.16),
      side: BorderSide(
        color: isSelected
            ? color
            : Theme.of(context).dividerColor.withValues(alpha: 0.2),
      ),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        color: isSelected ? color : null,
      ),
    );
  }

  Widget _buildCategoryChip(String label, String value) {
    final isSelected = _selectedCategory == value;
    final primary = Theme.of(context).colorScheme.primary;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      onSelected: (_) {
        setState(() {
          _selectedCategory = value;
        });
      },
      selectedColor: primary.withValues(alpha: 0.14),
      labelStyle: TextStyle(
        fontSize: 11.5,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        color: isSelected ? primary : null,
      ),
    );
  }
}
