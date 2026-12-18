import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../domain/entities/financial_statistics.dart';

/// Kartu ringkasan arus kas bulan berjalan lengkap dengan indikator kesehatan rasio
/// pengeluaran terhadap pemasukan.
class MonthlyHealthCard extends StatelessWidget {
  final PeriodStatistics stats;

  const MonthlyHealthCard({super.key, required this.stats});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ratio = stats.totalIncome > 0
        ? (stats.totalExpense / stats.totalIncome).clamp(0.0, 1.0)
        : (stats.totalExpense > 0 ? 1.0 : 0.0);

    final status = _resolveHealthStatus(stats, ratio);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.calendar_month_rounded,
                    size: 18,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bulan Ini (${stats.periodTitle})',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${stats.transactionCount} transaksi tercatat',
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: status.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    status.label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: status.color,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Progress rasio pengeluaran vs pemasukan
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 8,
                backgroundColor: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : const Color(0xFFEEF1F7),
                valueColor: AlwaysStoppedAnimation<Color>(status.color),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              status.caption,
              style: TextStyle(
                fontSize: 11,
                color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _MonthMetricPill(
                    label: 'Pemasukan',
                    value: CurrencyFormatter.format(stats.totalIncome),
                    color: AppTheme.incomeColor,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MonthMetricPill(
                    label: 'Pengeluaran',
                    value: CurrencyFormatter.format(stats.totalExpense),
                    color: AppTheme.expenseColor,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MonthMetricPill(
                    label: 'Sisa Bulan Ini',
                    value: CurrencyFormatter.format(stats.netBalance),
                    color: stats.netBalance >= 0
                        ? Theme.of(context).colorScheme.primary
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

  _HealthStatus _resolveHealthStatus(PeriodStatistics stats, double ratio) {
    if (stats.transactionCount == 0) {
      return const _HealthStatus(
        label: 'Baru Mulai ✨',
        caption: 'Yuk catat pemasukan atau jajanmu bulan ini.',
        color: AppTheme.primaryColor,
      );
    }
    if (stats.totalIncome == 0 && stats.totalExpense > 0) {
      return const _HealthStatus(
        label: 'Belum Ada Masuk 👀',
        caption: 'Pengeluaran sudah jalan, pemasukan bulan ini masih kosong.',
        color: AppTheme.warningColor,
      );
    }
    if (ratio <= 0.5) {
      return _HealthStatus(
        label: 'Hemat Banget ✨',
        caption: 'Terpakai ${(ratio * 100).toStringAsFixed(0)}% dari pemasukan bulan ini.',
        color: AppTheme.incomeColor,
      );
    }
    if (ratio <= 0.8) {
      return _HealthStatus(
        label: 'Masih Aman 👍',
        caption: 'Terpakai ${(ratio * 100).toStringAsFixed(0)}% dari pemasukan bulan ini.',
        color: AppTheme.secondaryColor,
      );
    }
    if (ratio < 1.0) {
      return _HealthStatus(
        label: 'Agak Ketat ⚡',
        caption: 'Sudah ${(ratio * 100).toStringAsFixed(0)}% terpakai, yuk jaga ritme!',
        color: AppTheme.warningColor,
      );
    }
    return const _HealthStatus(
      label: 'Over Budget 🔥',
      caption: 'Pengeluaran bulan ini melebihi pemasukan.',
      color: AppTheme.expenseColor,
    );
  }
}

class _HealthStatus {
  final String label;
  final String caption;
  final Color color;

  const _HealthStatus({
    required this.label,
    required this.caption,
    required this.color,
  });
}

class _MonthMetricPill extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MonthMetricPill({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.04) : const Color(0xFFF8F9FC),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: color,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
