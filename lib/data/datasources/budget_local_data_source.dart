import 'package:sqflite/sqflite.dart';

import '../../domain/entities/sync_status.dart';
import '../models/budget_model.dart';
import 'database_helper.dart';
import 'sync_queue_data_source.dart';

/// Sumber data lokal SQLite untuk anggaran bulanan dengan validasi keunikan
/// kategori per periode bulan/tahun serta antrean sinkronisasi.
class BudgetLocalDataSource {
  final DatabaseHelper databaseHelper;
  final SyncQueueDataSource? syncQueueDataSource;
  final String Function()? activeUserIdProvider;

  BudgetLocalDataSource({
    required this.databaseHelper,
    this.syncQueueDataSource,
    this.activeUserIdProvider,
  });

  String get _currentUserId => activeUserIdProvider?.call() ?? 'local_guest';

  Future<List<BudgetModel>> getBudgets({int? month, int? year}) async {
    final db = await databaseHelper.database;
    final uid = _currentUserId;

    final whereParts = <String>[
      'deleted_at IS NULL',
      '(user_id = ? OR (user_id IS NULL AND ? = ?))',
    ];
    final args = <Object?>[uid, uid, 'local_guest'];

    if (month != null) {
      whereParts.add('month = ?');
      args.add(month);
    }
    if (year != null) {
      whereParts.add('year = ?');
      args.add(year);
    }

    final rows = await db.query(
      'budgets',
      where: whereParts.join(' AND '),
      whereArgs: args,
      orderBy: 'year DESC, month DESC, category ASC',
    );

    return rows.map(BudgetModel.fromMap).toList();
  }

  Future<BudgetModel?> getBudgetById(String id) async {
    final db = await databaseHelper.database;
    final rows = await db.query(
      'budgets',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return BudgetModel.fromMap(rows.first);
  }

  Future<void> saveBudget(BudgetModel budget) async {
    final db = await databaseHelper.database;
    final uid = budget.userId ?? _currentUserId;

    // Pastikan 1 kategori hanya punya 1 anggaran aktif per bulan & tahun
    final duplicate = await db.query(
      'budgets',
      where:
          'deleted_at IS NULL AND (user_id = ? OR (user_id IS NULL AND ? = ?)) AND LOWER(category) = LOWER(?) AND month = ? AND year = ? AND id != ?',
      whereArgs: [
        uid,
        uid,
        'local_guest',
        budget.category,
        budget.month,
        budget.year,
        budget.id,
      ],
      limit: 1,
    );
    if (duplicate.isNotEmpty) {
      throw Exception(
        'Anggaran untuk kategori "${budget.category}" pada periode ini sudah ada.',
      );
    }

    final now = DateTime.now();
    final prepared = BudgetModel(
      id: budget.id,
      userId: uid,
      category: budget.category,
      amount: budget.amount,
      month: budget.month,
      year: budget.year,
      createdAt: budget.createdAt,
      updatedAt: now,
      syncStatus: SyncStatus.pending,
      deletedAt: null,
    );

    await db.transaction((txn) async {
      await txn.insert(
        'budgets',
        prepared.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      if (syncQueueDataSource != null && uid != 'local_guest') {
        await syncQueueDataSource!.enqueue(
          userId: uid,
          entityType: 'budget',
          entityId: prepared.id,
          operation: 'upsert',
          executor: txn,
        );
      }
    });
  }

  Future<void> deleteBudget(String id) async {
    final db = await databaseHelper.database;
    final uid = _currentUserId;
    final now = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      await txn.update(
        'budgets',
        {
          'deleted_at': now,
          'updated_at': now,
          'sync_status': SyncStatus.pending.name,
        },
        where: 'id = ?',
        whereArgs: [id],
      );

      if (syncQueueDataSource != null && uid != 'local_guest') {
        await syncQueueDataSource!.enqueue(
          userId: uid,
          entityType: 'budget',
          entityId: id,
          operation: 'delete',
          executor: txn,
        );
      }
    });
  }

  Future<void> updateSyncStatus(String id, SyncStatus status) async {
    final db = await databaseHelper.database;
    await db.update(
      'budgets',
      {'sync_status': status.name},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> upsertFromRemote(BudgetModel remote) async {
    final db = await databaseHelper.database;
    final existing = await getBudgetById(remote.id);

    if (existing != null) {
      if (existing.syncStatus != SyncStatus.synced) return;
      if (existing.updatedAt.isAfter(remote.updatedAt)) return;
    }

    await db.insert(
      'budgets',
      BudgetModel(
        id: remote.id,
        userId: remote.userId,
        category: remote.category,
        amount: remote.amount,
        month: remote.month,
        year: remote.year,
        createdAt: remote.createdAt,
        updatedAt: remote.updatedAt,
        syncStatus: SyncStatus.synced,
        deletedAt: remote.deletedAt,
      ).toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int> claimLegacyLocalData(String userId) async {
    if (userId == 'local_guest') return 0;
    final db = await databaseHelper.database;
    final unclaimed = await db.query(
      'budgets',
      where: 'user_id IS NULL OR user_id = ?',
      whereArgs: ['local_guest'],
    );
    if (unclaimed.isEmpty) return 0;

    await db.transaction((txn) async {
      for (final row in unclaimed) {
        final budgetId = row['id'] as String;
        await txn.update(
          'budgets',
          {
            'user_id': userId,
            'sync_status': SyncStatus.pending.name,
            'updated_at': DateTime.now().toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [budgetId],
        );
        if (syncQueueDataSource != null) {
          await syncQueueDataSource!.enqueue(
            userId: userId,
            entityType: 'budget',
            entityId: budgetId,
            operation: row['deleted_at'] != null ? 'delete' : 'upsert',
            executor: txn,
          );
        }
      }
    });
    return unclaimed.length;
  }
}
