import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;

import '../../domain/entities/sync_status.dart';
import '../../domain/entities/transaction.dart';

/// Model data transaksi untuk serialisasi SQLite dan Cloud Firestore.
class TransactionModel extends Transaction {
  const TransactionModel({
    required super.id,
    required super.type,
    required super.amount,
    required super.category,
    required super.note,
    required super.date,
    super.userId,
    super.imagePath,
    super.receiptUrl,
    super.receiptStoragePath,
    super.syncStatus = SyncStatus.pending,
    super.updatedAt,
    super.deletedAt,
  });

  factory TransactionModel.fromEntity(Transaction tx) {
    return TransactionModel(
      id: tx.id,
      type: tx.type,
      amount: tx.amount,
      category: tx.category,
      note: tx.note,
      date: tx.date,
      userId: tx.userId,
      imagePath: tx.imagePath,
      receiptUrl: tx.receiptUrl,
      receiptStoragePath: tx.receiptStoragePath,
      syncStatus: tx.syncStatus,
      updatedAt: tx.updatedAt,
      deletedAt: tx.deletedAt,
    );
  }

  factory TransactionModel.fromMap(Map<String, dynamic> map) {
    return TransactionModel(
      id: map['id'] as String,
      type: map['type'] as String,
      amount: (map['amount'] as num).toDouble(),
      category: map['category'] as String,
      note: (map['note'] as String?) ?? '',
      date: DateTime.parse(map['date'] as String),
      userId: map['user_id'] as String?,
      imagePath: map['image_path'] as String?,
      receiptUrl: map['receipt_url'] as String?,
      receiptStoragePath: map['receipt_storage_path'] as String?,
      syncStatus: SyncStatus.fromString(map['sync_status'] as String?),
      updatedAt: map['updated_at'] != null
          ? DateTime.tryParse(map['updated_at'] as String)
          : null,
      deletedAt: map['deleted_at'] != null
          ? DateTime.tryParse(map['deleted_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    final effectiveUpdatedAt = updatedAt ?? DateTime.now();
    return {
      'id': id,
      'type': type,
      'amount': amount,
      'category': category,
      'note': note,
      'date': date.toIso8601String(),
      'user_id': userId,
      'image_path': imagePath,
      'receipt_url': receiptUrl,
      'receipt_storage_path': receiptStoragePath,
      'sync_status': syncStatus.name,
      'updated_at': effectiveUpdatedAt.toIso8601String(),
      'deleted_at': deletedAt?.toIso8601String(),
    };
  }

  factory TransactionModel.fromFirestore(
    Map<String, dynamic> data, {
    required String userId,
    String? docId,
    String? existingLocalImagePath,
  }) {
    final parsedDate = _parseDateTime(data['date']) ?? DateTime.now();
    return TransactionModel(
      id: (data['id'] as String?) ?? docId ?? '',
      type: (data['type'] as String?) ?? 'expense',
      amount: (data['amount'] as num?)?.toDouble() ?? 0.0,
      category: (data['category'] as String?) ?? 'Lainnya',
      note: (data['note'] as String?) ?? '',
      date: parsedDate,
      userId: userId,
      imagePath: existingLocalImagePath,
      receiptUrl: data['receiptUrl'] as String?,
      receiptStoragePath: data['receiptStoragePath'] as String?,
      syncStatus: SyncStatus.synced,
      updatedAt: _parseDateTime(data['updatedAt']),
      deletedAt: _parseDateTime(data['deletedAt']),
    );
  }

  static DateTime? _parseDateTime(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is String) return DateTime.tryParse(raw);
    if (raw is DateTime) return raw;
    return null;
  }

  Map<String, dynamic> toFirestore() {
    final effectiveUpdatedAt = updatedAt ?? DateTime.now();
    return {
      'id': id,
      'type': type,
      'amount': amount,
      'category': category,
      'note': note,
      'date': date.toIso8601String(),
      'receiptUrl': receiptUrl,
      'receiptStoragePath': receiptStoragePath,
      'createdAt': date.toIso8601String(),
      'updatedAt': effectiveUpdatedAt.toIso8601String(),
      'deletedAt': deletedAt?.toIso8601String(),
    };
  }
}
