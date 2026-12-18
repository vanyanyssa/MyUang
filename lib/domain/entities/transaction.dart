import 'sync_status.dart';

/// Entity transaksi keuangan beserta metadata bukti foto dan sinkronisasi.
class Transaction {
  final String id;
  final String type; // 'income' or 'expense'
  final double amount;
  final String category;
  final String note;
  final DateTime date;
  final String? userId;
  final String? imagePath;
  final String? receiptUrl;
  final String? receiptStoragePath;
  final SyncStatus syncStatus;
  final DateTime? updatedAt;
  final DateTime? deletedAt;

  const Transaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.category,
    required this.note,
    required this.date,
    this.userId,
    this.imagePath,
    this.receiptUrl,
    this.receiptStoragePath,
    this.syncStatus = SyncStatus.pending,
    this.updatedAt,
    this.deletedAt,
  });

  bool get isIncome => type == 'income';
  bool get isExpense => type == 'expense';
  bool get hasReceipt =>
      (imagePath != null && imagePath!.isNotEmpty) ||
      (receiptUrl != null && receiptUrl!.isNotEmpty);

  Transaction copyWith({
    String? id,
    String? type,
    double? amount,
    String? category,
    String? note,
    DateTime? date,
    String? userId,
    String? imagePath,
    bool clearImagePath = false,
    String? receiptUrl,
    bool clearReceiptUrl = false,
    String? receiptStoragePath,
    bool clearReceiptStoragePath = false,
    SyncStatus? syncStatus,
    DateTime? updatedAt,
    DateTime? deletedAt,
  }) {
    return Transaction(
      id: id ?? this.id,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      category: category ?? this.category,
      note: note ?? this.note,
      date: date ?? this.date,
      userId: userId ?? this.userId,
      imagePath: clearImagePath ? null : (imagePath ?? this.imagePath),
      receiptUrl: clearReceiptUrl ? null : (receiptUrl ?? this.receiptUrl),
      receiptStoragePath: clearReceiptStoragePath
          ? null
          : (receiptStoragePath ?? this.receiptStoragePath),
      syncStatus: syncStatus ?? this.syncStatus,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Transaction &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          type == other.type &&
          amount == other.amount &&
          category == other.category &&
          note == other.note &&
          date == other.date &&
          userId == other.userId &&
          imagePath == other.imagePath &&
          receiptUrl == other.receiptUrl &&
          receiptStoragePath == other.receiptStoragePath &&
          syncStatus == other.syncStatus &&
          updatedAt == other.updatedAt &&
          deletedAt == other.deletedAt;

  @override
  int get hashCode =>
      id.hashCode ^
      type.hashCode ^
      amount.hashCode ^
      category.hashCode ^
      note.hashCode ^
      date.hashCode ^
      userId.hashCode ^
      imagePath.hashCode ^
      receiptUrl.hashCode ^
      receiptStoragePath.hashCode ^
      syncStatus.hashCode ^
      updatedAt.hashCode ^
      deletedAt.hashCode;

  @override
  String toString() {
    return 'Transaction(id: $id, type: $type, amount: $amount, category: $category, date: $date, syncStatus: ${syncStatus.name})';
  }
}
