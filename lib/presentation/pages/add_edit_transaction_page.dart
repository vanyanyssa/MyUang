import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/categories.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatter.dart';
import '../../data/services/local_receipt_storage_service.dart';
import '../../domain/entities/sync_status.dart';
import '../../domain/entities/transaction.dart';
import '../bloc/transaction_bloc.dart';
import '../bloc/transaction_event.dart';
import '../widgets/receipt_picker_widget.dart';
import '../widgets/responsive_layout.dart';

/// Halaman form untuk menambah atau mengubah transaksi dengan pemilih kategori
/// visual, chip nominal cepat, lampiran foto bukti transaksi, dan validasi input.
class AddEditTransactionPage extends StatefulWidget {
  final Transaction? transaction;

  const AddEditTransactionPage({super.key, this.transaction});

  bool get isEditing => transaction != null;

  @override
  State<AddEditTransactionPage> createState() => _AddEditTransactionPageState();
}

class _AddEditTransactionPageState extends State<AddEditTransactionPage> {
  final _formKey = GlobalKey<FormState>();
  final _receiptStorage = LocalReceiptStorageService();

  late final TextEditingController _amountController;
  late final TextEditingController _noteController;

  late final String _draftId;
  late String _type;
  late String _category;
  late DateTime _date;
  String? _imagePath;
  String? _receiptUrl;
  String? _receiptStoragePath;

  static const _quickNominalPresets = [
    (label: '10rb', value: 10000),
    (label: '25rb', value: 25000),
    (label: '50rb', value: 50000),
    (label: '100rb', value: 100000),
    (label: '500rb', value: 500000),
  ];

  @override
  void initState() {
    super.initState();
    final tx = widget.transaction;
    if (tx != null) {
      _draftId = tx.id;
      _type = tx.type;
      _category = tx.category;
      _date = tx.date;
      _imagePath = tx.imagePath;
      _receiptUrl = tx.receiptUrl;
      _receiptStoragePath = tx.receiptStoragePath;
      _amountController = TextEditingController(
        text: tx.amount.truncateToDouble() == tx.amount
            ? tx.amount.toInt().toString()
            : tx.amount.toString().replaceAll('.', ','),
      );
      _noteController = TextEditingController(text: tx.note);
    } else {
      _draftId = const Uuid().v4();
      _type = 'expense';
      _category = AppCategories.getExpenseCategoryNames().first;
      _date = DateTime.now();
      _amountController = TextEditingController();
      _noteController = TextEditingController();
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  List<TransactionCategory> get _currentCategoryItems {
    return _type == 'income'
        ? AppCategories.incomeCategories
        : AppCategories.expenseCategories;
  }

  double? _parseAmount(String raw) {
    final cleaned = raw
        .replaceAll('.', '')
        .replaceAll(',', '.')
        .replaceAll('Rp', '')
        .replaceAll(' ', '')
        .trim();
    final value = double.tryParse(cleaned);
    if (value == null || !value.isFinite) return null;
    return value;
  }

  Future<void> _selectDate() async {
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: 'Pilih Tanggal Transaksi',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );

    if (selectedDate != null) {
      setState(() {
        _date = DateTime(
          selectedDate.year,
          selectedDate.month,
          selectedDate.day,
          _date.hour,
          _date.minute,
        );
      });
    }
  }

  void _setQuickDate(int daysOffset) {
    final now = DateTime.now();
    final target = now.subtract(Duration(days: daysOffset));
    setState(() {
      _date = DateTime(target.year, target.month, target.day, now.hour, now.minute);
    });
  }

  Future<void> _removeReceipt() async {
    final oldPath = _imagePath;
    setState(() {
      _imagePath = null;
      _receiptUrl = null;
      _receiptStoragePath = null;
    });
    await _receiptStorage.deleteLocalReceipt(oldPath);
  }

  void _saveTransaction() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final amount = _parseAmount(_amountController.text);
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nominal harus lebih besar dari 0 ya!'),
          backgroundColor: AppTheme.expenseColor,
        ),
      );
      return;
    }

    final note = _noteController.text.trim();
    final now = DateTime.now();

    if (widget.isEditing) {
      final updated = widget.transaction!.copyWith(
        type: _type,
        amount: amount,
        category: _category,
        note: note,
        date: _date,
        imagePath: _imagePath,
        clearImagePath: _imagePath == null,
        receiptUrl: _receiptUrl,
        clearReceiptUrl: _receiptUrl == null,
        receiptStoragePath: _receiptStoragePath,
        clearReceiptStoragePath: _receiptStoragePath == null,
        syncStatus: SyncStatus.pending,
        updatedAt: now,
      );
      context.read<TransactionBloc>().add(UpdateTransactionEvent(updated));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sip! Transaksi berhasil diperbarui ✨'),
          backgroundColor: AppTheme.incomeColor,
        ),
      );
    } else {
      final newTransaction = Transaction(
        id: _draftId,
        type: _type,
        amount: amount,
        category: _category,
        note: note,
        date: _date,
        imagePath: _imagePath,
        receiptUrl: _receiptUrl,
        receiptStoragePath: _receiptStoragePath,
        syncStatus: SyncStatus.pending,
        updatedAt: now,
      );
      context.read<TransactionBloc>().add(AddTransactionEvent(newTransaction));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Mantap! Transaksi berhasil dicatat 🎉'),
          backgroundColor: AppTheme.incomeColor,
        ),
      );
    }

    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isIncome = _type == 'income';
    final categories = _currentCategoryItems;
    final accentColor = isIncome ? AppTheme.incomeColor : AppTheme.expenseColor;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (!categories.any((c) => c.name == _category)) {
      _category = categories.first.name;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Ubah Transaksi' : 'Catat Transaksi'),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: ResponsiveContainer(
            maxWidth: 680,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Pill Type Switcher
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF171F33)
                        : const Color(0xFFECEFF6),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _TypeToggleButton(
                          label: 'Pemasukan',
                          emoji: '💸',
                          isSelected: isIncome,
                          activeColor: AppTheme.incomeColor,
                          onTap: () {
                            setState(() {
                              _type = 'income';
                              if (!AppCategories.getIncomeCategoryNames()
                                  .contains(_category)) {
                                _category =
                                    AppCategories.getIncomeCategoryNames().first;
                              }
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _TypeToggleButton(
                          label: 'Pengeluaran',
                          emoji: '🛒',
                          isSelected: !isIncome,
                          activeColor: AppTheme.expenseColor,
                          onTap: () {
                            setState(() {
                              _type = 'expense';
                              if (!AppCategories.getExpenseCategoryNames()
                                  .contains(_category)) {
                                _category =
                                    AppCategories.getExpenseCategoryNames().first;
                              }
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // 2. Nominal Card + Quick Presets
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isIncome
                              ? 'Dapat pemasukan berapa nih?'
                              : 'Keluar uang berapa nih?',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _amountController,
                          keyboardType:
                              const TextInputType.numberWithOptions(decimal: true),
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: accentColor,
                          ),
                          decoration: InputDecoration(
                            prefixText: 'Rp ',
                            prefixStyle: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: accentColor,
                            ),
                            hintText: '0',
                            prefixIcon: Icon(
                              isIncome
                                  ? Icons.south_west_rounded
                                  : Icons.north_east_rounded,
                              color: accentColor,
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Nominal wajib diisi ya';
                            }
                            final val = _parseAmount(value);
                            if (val == null) {
                              return 'Format nominal nggak valid';
                            }
                            if (val <= 0) {
                              return 'Nominal harus lebih dari 0';
                            }
                            if (val > 1000000000000) {
                              return 'Nominal terlalu besar';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _quickNominalPresets.map((preset) {
                            return ActionChip(
                              label: Text(
                                '+ ${preset.label}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              onPressed: () {
                                final current =
                                    _parseAmount(_amountController.text) ?? 0;
                                final next = current.toInt() + preset.value;
                                _amountController.text = next.toString();
                              },
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // 3. Visual Category Picker
                const Text(
                  'Pilih Kategori',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: categories.map((cat) {
                    final isSelected = _category == cat.name;
                    return InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () {
                        setState(() {
                          _category = cat.name;
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? cat.color.withValues(alpha: isDark ? 0.25 : 0.14)
                              : Theme.of(context).cardTheme.color,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: isSelected
                                ? cat.color
                                : (isDark
                                    ? const Color(0xFF26314A)
                                    : const Color(0xFFE2E8F0)),
                            width: isSelected ? 2 : 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(cat.icon, size: 18, color: cat.color),
                            const SizedBox(width: 8),
                            Text(
                              cat.name,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight:
                                    isSelected ? FontWeight.w800 : FontWeight.w600,
                                color: isSelected ? cat.color : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),

                // 4. Date Picker + Quick Chips
                const Text(
                  'Tanggal Transaksi',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
                const SizedBox(height: 10),
                Card(
                  child: InkWell(
                    onTap: _selectDate,
                    borderRadius: BorderRadius.circular(22),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 15,
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .primary
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.calendar_month_rounded,
                              size: 20,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              DateFormatter.formatWithDay(_date),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const Icon(Icons.edit_calendar_rounded, size: 18),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    ActionChip(
                      label: const Text('Hari Ini'),
                      onPressed: () => _setQuickDate(0),
                    ),
                    ActionChip(
                      label: const Text('Kemarin'),
                      onPressed: () => _setQuickDate(1),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // 5. Optional Note
                const Text(
                  'Catatan Singkat (Opsional)',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _noteController,
                  maxLines: 3,
                  maxLength: 160,
                  decoration: const InputDecoration(
                    hintText: 'Contoh: Kopi susu + roti bakar bareng temen',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 14),

                // 6. Foto Bukti Transaksi (Receipt)
                ReceiptPickerWidget(
                  transactionId: _draftId,
                  imagePath: _imagePath,
                  receiptUrl: _receiptUrl,
                  onImageChanged: (newPath) {
                    setState(() {
                      _imagePath = newPath;
                      // Reset URL lama jika user mengganti foto agar SyncService upload ulang
                      _receiptUrl = null;
                      _receiptStoragePath = null;
                    });
                  },
                  onRemoveReceipt: _removeReceipt,
                ),
                const SizedBox(height: 24),

                // 7. Save CTA
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton.icon(
                    onPressed: _saveTransaction,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accentColor,
                    ),
                    icon: Icon(
                      widget.isEditing
                          ? Icons.check_circle_rounded
                          : Icons.save_rounded,
                    ),
                    label: Text(
                      widget.isEditing ? 'Simpan Perubahan' : 'Simpan Catatan',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TypeToggleButton extends StatelessWidget {
  final String label;
  final String emoji;
  final bool isSelected;
  final Color activeColor;
  final VoidCallback onTap;

  const _TypeToggleButton({
    required this.label,
    required this.emoji,
    required this.isSelected,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? activeColor : Colors.transparent,
          borderRadius: BorderRadius.circular(15),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: activeColor.withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 15)),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14,
                color: isSelected
                    ? Colors.white
                    : Theme.of(context).textTheme.bodyMedium?.color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
