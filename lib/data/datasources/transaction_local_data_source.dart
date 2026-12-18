import 'package:sqflite/sqflite.dart';

import '../../domain/entities/sync_status.dart';
import '../models/transaction_model.dart';
import 'database_helper.dart';
import 'sync_queue_data_source.dart';

/// Sumber data lokal SQLite untuk transaksi dengan dukungan multi-user,
/// soft delete (tombstone), dan pencatatan antrean sinkronisasi offline-first.
class TransactionLocalDataSource {
  final DatabaseHelper databaseHelper;
  final SyncQueueDataSource? syncQueueDataSource;
  final String Function()? activeUserIdProvider;

  TransactionLocalDataSource({
    required this.databaseHelper,
    this.syncQueueDataSource,
    this.activeUserIdProvider,
  });

  String get _currentUserId => activeUserIdProvider?.call() ?? 'local_guest';

  Future<List<TransactionModel>> getTransactions() async {
    final db = await databaseHelper.database;
    final uid = _currentUserId;

    final result = await db.query(
      'transactions',
      where: 'deleted_at IS NULL AND (user_id = ? OR (user_id IS NULL AND ? = ?))',
      whereArgs: [uid, uid, 'local_guest'],
      orderBy: 'date DESC',
    );

    return result.map(TransactionModel.fromMap).toList();
  }

  Future<TransactionModel?> getTransactionById(String id) async {
    final db = await databaseHelper.database;
    final rows = await db.query(
      'transactions',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return TransactionModel.fromMap(rows.first);
  }

  Future<void> addTransaction(TransactionModel transaction) async {
    final db = await databaseHelper.database;
    final uid = transaction.userId ?? _currentUserId;
    final now = DateTime.now();

    final prepared = TransactionModel(
      id: transaction.id,
      type: transaction.type,
      amount: transaction.amount,
      category: transaction.category,
      note: transaction.note,
      date: transaction.date,
      userId: uid,
      imagePath: transaction.imagePath,
      receiptUrl: transaction.receiptUrl,
      receiptStoragePath: transaction.receiptStoragePath,
      syncStatus: SyncStatus.pending,
      updatedAt: transaction.updatedAt ?? now,
      deletedAt: null,
    );

    await db.transaction((txn) async {
      await txn.insert(
        'transactions',
        prepared.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      if (syncQueueDataSource != null && uid != 'local_guest') {
        await syncQueueDataSource!.enqueue(
          userId: uid,
          entityType: 'transaction',
          entityId: prepared.id,
          operation: 'upsert',
          executor: txn,
        );
      }
    });
  }

  Future<void> updateTransaction(TransactionModel transaction) async {
    final db = await databaseHelper.database;
    final existing = await getTransactionById(transaction.id);
    final uid = transaction.userId ?? existing?.userId ?? _currentUserId;
    final now = DateTime.now();

    final oldStoragePath = existing?.receiptStoragePath;
    final shouldDeleteOldStorage = oldStoragePath != null &&
        oldStoragePath.isNotEmpty &&
        oldStoragePath != transaction.receiptStoragePath;

    final prepared = TransactionModel(
      id: transaction.id,
      type: transaction.type,
      amount: transaction.amount,
      category: transaction.category,
      note: transaction.note,
      date: transaction.date,
      userId: uid,
      imagePath: transaction.imagePath,
      receiptUrl: transaction.receiptUrl,
      receiptStoragePath: transaction.receiptStoragePath,
      syncStatus: SyncStatus.pending,
      updatedAt: now,
      deletedAt: transaction.deletedAt,
    );

    await db.transaction((txn) async {
      await txn.update(
        'transactions',
        prepared.toMap(),
        where: 'id = ?',
        whereArgs: [prepared.id],
      );

      if (syncQueueDataSource != null && uid != 'local_guest') {
        await syncQueueDataSource!.enqueue(
          userId: uid,
          entityType: 'transaction',
          entityId: prepared.id,
          operation: 'upsert',
          payload: shouldDeleteOldStorage
              ? {'deleteStoragePaths': [oldStoragePath]}
              : null,
          executor: txn,
        );
      }
    });
  }

  /// Soft delete agar penghapusan tetap dapat disinkronkan ke Firestore.
  Future<void> deleteTransaction(String id) async {
    final db = await databaseHelper.database;
    final uid = _currentUserId;
    final now = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      await txn.update(
        'transactions',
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
          entityType: 'transaction',
          entityId: id,
          operation: 'delete',
          executor: txn,
        );
      }
    });
  }

  /// Memperbarui metadata bukti/status sinkronisasi tanpa menambah antrean baru.
  Future<void> updateSyncMetadata({
    required String id,
    required SyncStatus syncStatus,
    String? receiptUrl,
    String? receiptStoragePath,
  }) async {
    final db = await databaseHelper.database;
    final values = <String, dynamic>{
      'sync_status': syncStatus.name,
    };
    if (receiptUrl != null) values['receipt_url'] = receiptUrl;
    if (receiptStoragePath != null) {
      values['receipt_storage_path'] = receiptStoragePath;
    }
    await db.update('transactions', values, where: 'id = ?', whereArgs: [id]);
  }

  /// Menyimpan data transaksi yang ditarik dari Firestore dengan menjaga data lokal
  /// yang masih berstatus `pending`/`failed`.
  Future<void> upsertFromRemote(TransactionModel remote) async {
    final db = await databaseHelper.database;
    final existing = await getTransactionById(remote.id);

    if (existing != null) {
      // Lindungi perubahan lokal yang belum selesai disinkronkan
      if (existing.syncStatus != SyncStatus.synced) {
        return;
      }
      final existingUpdated = existing.updatedAt ?? existing.date;
      final remoteUpdated = remote.updatedAt ?? remote.date;
      if (existingUpdated.isAfter(remoteUpdated)) {
        return;
      }
    }

    final receiptRemovedRemotely = existing != null &&
        (existing.receiptUrl != null && existing.receiptUrl!.isNotEmpty) &&
        (remote.receiptUrl == null || remote.receiptUrl!.isEmpty);

    final merged = TransactionModel(
      id: remote.id,
      type: remote.type,
      amount: remote.amount,
      category: remote.category,
      note: remote.note,
      date: remote.date,
      userId: remote.userId,
      imagePath: receiptRemovedRemotely ? null : existing?.imagePath,
      receiptUrl: remote.receiptUrl,
      receiptStoragePath: remote.receiptStoragePath,
      syncStatus: SyncStatus.synced,
      updatedAt: remote.updatedAt ?? remote.date,
      deletedAt: remote.deletedAt,
    );

    await db.insert(
      'transactions',
      merged.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Memindahkan data lokal lama (sebelum login) ke UID pengguna yang baru masuk.
  Future<int> claimLegacyLocalData(String userId) async {
    if (userId == 'local_guest') return 0;
    final db = await databaseHelper.database;
    final unclaimed = await db.query(
      'transactions',
      where: 'user_id IS NULL OR user_id = ?',
      whereArgs: ['local_guest'],
    );
    if (unclaimed.isEmpty) return 0;

    await db.transaction((txn) async {
      for (final row in unclaimed) {
        final txId = row['id'] as String;
        await txn.update(
          'transactions',
          {
            'user_id': userId,
            'sync_status': SyncStatus.pending.name,
            'updated_at': DateTime.now().toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [txId],
        );
        if (syncQueueDataSource != null) {
          final isDeleted = row['deleted_at'] != null;
          await syncQueueDataSource!.enqueue(
            userId: userId,
            entityType: 'transaction',
            entityId: txId,
            operation: isDeleted ? 'delete' : 'upsert',
            executor: txn,
          );
        }
      }
    });
    return unclaimed.length;
  }
}
