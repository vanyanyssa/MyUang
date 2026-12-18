import 'sync_status.dart';

/// Entity anggaran pengeluaran bulanan per kategori.
class Budget {
  final String id;
  final String? userId;
  final String category;
  final double amount;
  final int month; // 1-12
  final int year;
  final DateTime createdAt;
  final DateTime updatedAt;
  final SyncStatus syncStatus;
  final DateTime? deletedAt;

  const Budget({
    required this.id,
    this.userId,
    required this.category,
    required this.amount,
    required this.month,
    required this.year,
    required this.createdAt,
    required this.updatedAt,
    this.syncStatus = SyncStatus.pending,
    this.deletedAt,
  });

  Budget copyWith({
    String? id,
    String? userId,
    String? category,
    double? amount,
    int? month,
    int? year,
    DateTime? createdAt,
    DateTime? updatedAt,
    SyncStatus? syncStatus,
    DateTime? deletedAt,
  }) {
    return Budget(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      category: category ?? this.category,
      amount: amount ?? this.amount,
      month: month ?? this.month,
      year: year ?? this.year,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      syncStatus: syncStatus ?? this.syncStatus,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }
}

/// Status peringatan batas pemakaian anggaran bulanan.
enum BudgetAlertStatus {
  safe, // < 80%
  warning, // 80% - 100%
  exceeded, // > 100%
}

/// Hasil kalkulasi pemakaian anggaran terhadap pengeluaran aktual bulan & tahun terkait.
class BudgetUsage {
  final Budget budget;
  final double spentAmount;
  final double remainingAmount;
  final double usagePercentage;
  final BudgetAlertStatus status;

  const BudgetUsage({
    required this.budget,
    required this.spentAmount,
    required this.remainingAmount,
    required this.usagePercentage,
    required this.status,
  });
}
