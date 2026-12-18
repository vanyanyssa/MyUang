import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;

import '../../domain/entities/budget.dart';
import '../../domain/entities/sync_status.dart';

/// Model anggaran untuk serialisasi SQLite dan Cloud Firestore.
class BudgetModel extends Budget {
  const BudgetModel({
    required super.id,
    super.userId,
    required super.category,
    required super.amount,
    required super.month,
    required super.year,
    required super.createdAt,
    required super.updatedAt,
    super.syncStatus = SyncStatus.pending,
    super.deletedAt,
  });

  factory BudgetModel.fromEntity(Budget b) {
    return BudgetModel(
      id: b.id,
      userId: b.userId,
      category: b.category,
      amount: b.amount,
      month: b.month,
      year: b.year,
      createdAt: b.createdAt,
      updatedAt: b.updatedAt,
      syncStatus: b.syncStatus,
      deletedAt: b.deletedAt,
    );
  }

  factory BudgetModel.fromMap(Map<String, dynamic> map) {
    return BudgetModel(
      id: map['id'] as String,
      userId: map['user_id'] as String?,
      category: map['category'] as String,
      amount: (map['amount'] as num).toDouble(),
      month: map['month'] as int,
      year: map['year'] as int,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
      syncStatus: SyncStatus.fromString(map['sync_status'] as String?),
      deletedAt: map['deleted_at'] != null
          ? DateTime.tryParse(map['deleted_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'category': category,
      'amount': amount,
      'month': month,
      'year': year,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'sync_status': syncStatus.name,
      'deleted_at': deletedAt?.toIso8601String(),
    };
  }

  factory BudgetModel.fromFirestore(
    Map<String, dynamic> data, {
    required String userId,
    String? docId,
  }) {
    final now = DateTime.now();
    return BudgetModel(
      id: (data['id'] as String?) ?? docId ?? '',
      userId: userId,
      category: (data['category'] as String?) ?? 'Lainnya',
      amount: (data['amount'] as num?)?.toDouble() ?? 0.0,
      month: (data['month'] as num?)?.toInt() ?? now.month,
      year: (data['year'] as num?)?.toInt() ?? now.year,
      createdAt: _parseDateTime(data['createdAt']) ?? now,
      updatedAt: _parseDateTime(data['updatedAt']) ?? now,
      syncStatus: SyncStatus.synced,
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
    return {
      'id': id,
      'category': category,
      'amount': amount,
      'month': month,
      'year': year,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'deletedAt': deletedAt?.toIso8601String(),
    };
  }
}
