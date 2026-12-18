import 'package:flutter/material.dart';

import '../../core/constants/categories.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../domain/entities/sync_status.dart';
import '../../domain/entities/transaction.dart';
import 'receipt_picker_widget.dart';

/// Kartu transaksi reusable untuk halaman Beranda maupun Daftar Transaksi.
class TransactionTile extends StatelessWidget {
  final Transaction transaction;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final bool showQuickActions;

  const TransactionTile({
    super.key,
    required this.transaction,
    this.onTap,
    this.onEdit,
    this.onDelete,
    this.showQuickActions = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final catInfo = AppCategories.getCategoryInfo(transaction.category, transaction.type);
    final amountColor =
        transaction.isIncome ? AppTheme.incomeColor : AppTheme.expenseColor;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: catInfo.color.withValues(alpha: isDark ? 0.2 : 0.12),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(catInfo.icon, color: catInfo.color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            '${catInfo.emoji} ${transaction.category}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (transaction.hasReceipt) ...[
                          const SizedBox(width: 6),
                          Icon(
                            Icons.attach_file_rounded,
                            size: 14,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      transaction.note.isNotEmpty
                          ? '${DateFormatter.formatMedium(transaction.date)} • ${transaction.note}'
                          : DateFormatter.formatMedium(transaction.date),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: amountColor.withValues(alpha: isDark ? 0.18 : 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${transaction.isIncome ? '+' : '-'}${CurrencyFormatter.format(transaction.amount)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                        color: amountColor,
                      ),
                    ),
                  ),
                  if (showQuickActions) ...[
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (onEdit != null)
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: onEdit,
                            child: Padding(
                              padding: const EdgeInsets.all(5),
                              child: Icon(
                                Icons.edit_rounded,
                                size: 16,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          ),
                        if (onDelete != null) ...[
                          const SizedBox(width: 2),
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: onDelete,
                            child: const Padding(
                              padding: EdgeInsets.all(5),
                              child: Icon(
                                Icons.delete_outline_rounded,
                                size: 16,
                                color: AppTheme.expenseColor,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Menampilkan dialog konfirmasi hapus transaksi secara konsisten.
Future<void> showDeleteTransactionDialog({
  required BuildContext context,
  required Transaction transaction,
  required VoidCallback onConfirmDelete,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: const Text(
        'Hapus Catatan Ini?',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
      content: Text(
        'Kamu yakin mau hapus transaksi "${transaction.category}" sebesar '
        '${CurrencyFormatter.format(transaction.amount)}? Data yang dihapus nggak bisa dikembalikan lagi.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Nggak Jadi'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.expenseColor,
            foregroundColor: Colors.white,
          ),
          onPressed: () {
            Navigator.pop(ctx);
            onConfirmDelete();
          },
          child: const Text('Ya, Hapus'),
        ),
      ],
    ),
  );
}

/// Menampilkan bottom sheet detail transaksi beserta foto bukti dan status sinkronisasi.
Future<void> showTransactionDetailSheet({
  required BuildContext context,
  required Transaction transaction,
  required VoidCallback onEdit,
  required VoidCallback onDelete,
}) {
  final isIncome = transaction.isIncome;
  final catInfo = AppCategories.getCategoryInfo(transaction.category, transaction.type);
  final accentColor = isIncome ? AppTheme.incomeColor : AppTheme.expenseColor;
  final isDark = Theme.of(context).brightness == Brightness.dark;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) {
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade400.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: catInfo.color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(catInfo.icon, color: catInfo.color, size: 26),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${catInfo.emoji} ${transaction.category}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: accentColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                isIncome ? 'Pemasukan' : 'Pengeluaran',
                                style: TextStyle(
                                  color: accentColor,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                            _SyncBadgeChip(status: transaction.syncStatus),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${isIncome ? '+' : '-'}${CurrencyFormatter.format(transaction.amount)}',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: accentColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.04)
                      : const Color(0xFFF6F7FB),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: [
                    _DetailInfoRow(
                      icon: Icons.calendar_today_rounded,
                      label: 'Tanggal',
                      value: DateFormatter.formatWithDay(transaction.date),
                    ),
                    const Divider(height: 20),
                    _DetailInfoRow(
                      icon: Icons.notes_rounded,
                      label: 'Catatan',
                      value: transaction.note.isNotEmpty
                          ? transaction.note
                          : '(Nggak ada catatan tambahan)',
                    ),
                    const Divider(height: 20),
                    _DetailInfoRow(
                      icon: Icons.tag_rounded,
                      label: 'ID Catatan',
                      value: transaction.id,
                    ),
                  ],
                ),
              ),
              if (transaction.hasReceipt) ...[
                const SizedBox(height: 16),
                const Text(
                  'Foto Bukti Transaksi',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: () => showReceiptPreviewDialog(
                    context,
                    imagePath: transaction.imagePath,
                    receiptUrl: transaction.receiptUrl,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: ReceiptImageView(
                      imagePath: transaction.imagePath,
                      receiptUrl: transaction.receiptUrl,
                      height: 160,
                      width: double.infinity,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.edit_rounded, size: 18),
                      label: const Text('Ubah'),
                      onPressed: () {
                        Navigator.pop(ctx);
                        onEdit();
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.expenseColor.withValues(alpha: 0.12),
                        foregroundColor: AppTheme.expenseColor,
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('Hapus'),
                      onPressed: () {
                        Navigator.pop(ctx);
                        onDelete();
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _SyncBadgeChip extends StatelessWidget {
  final SyncStatus status;

  const _SyncBadgeChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      SyncStatus.synced => ('Tersinkron', AppTheme.incomeColor),
      SyncStatus.pending => ('Menunggu Sync', AppTheme.warningColor),
      SyncStatus.failed => ('Gagal Sync', AppTheme.expenseColor),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 10.5,
        ),
      ),
    );
  }
}

class _DetailInfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailInfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 16,
          color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 82,
          child: Text(
            label,
            style: TextStyle(
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
              fontSize: 12,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ),
      ],
    );
  }
}
