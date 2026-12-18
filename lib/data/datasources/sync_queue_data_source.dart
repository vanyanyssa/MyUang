import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models/sync_queue_item_model.dart';
import 'database_helper.dart';

/// Mengelola antrean sinkronisasi offline-first di SQLite (`sync_queue`).
class SyncQueueDataSource {
  final DatabaseHelper databaseHelper;
  final Uuid _uuid;

  SyncQueueDataSource({required this.databaseHelper, Uuid? uuid})
      : _uuid = uuid ?? const Uuid();

  /// Menambahkan atau menggantikan operasi antrean untuk entitas tertentu agar
  /// mutasi beruntun saat offline tetap ringkas dan tidak duplikat, sambil
  /// mempertahankan daftar `deleteStoragePaths` yang belum sempat dibersihkan.
  Future<void> enqueue({
    required String userId,
    required String entityType,
    required String entityId,
    required String operation,
    Map<String, dynamic>? payload,
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await databaseHelper.database;

    final existingRows = await db.query(
      'sync_queue',
      where: 'user_id = ? AND entity_type = ? AND entity_id = ?',
      whereArgs: [userId, entityType, entityId],
    );

    final mergedPaths = <String>{};
    for (final row in existingRows) {
      final rawPayload = row['payload'] as String?;
      if (rawPayload != null && rawPayload.isNotEmpty) {
        try {
          final decoded = jsonDecode(rawPayload) as Map<String, dynamic>;
          final paths = decoded['deleteStoragePaths'];
          if (paths is List) {
            mergedPaths.addAll(paths.whereType<String>());
          }
        } catch (_) {
          // Abaikan payload lama yang tidak valid
        }
      }
    }

    if (payload != null && payload['deleteStoragePaths'] is List) {
      mergedPaths.addAll(
        (payload['deleteStoragePaths'] as List).whereType<String>(),
      );
    }

    final mergedPayload = <String, dynamic>{
      ...?payload,
      if (mergedPaths.isNotEmpty) 'deleteStoragePaths': mergedPaths.toList(),
    };

    await db.delete(
      'sync_queue',
      where: 'user_id = ? AND entity_type = ? AND entity_id = ?',
      whereArgs: [userId, entityType, entityId],
    );

    final item = SyncQueueItemModel(
      id: _uuid.v4(),
      userId: userId,
      entityType: entityType,
      entityId: entityId,
      operation: operation,
      payload: mergedPayload.isNotEmpty ? jsonEncode(mergedPayload) : null,
      createdAt: DateTime.now(),
    );

    await db.insert(
      'sync_queue',
      item.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<SyncQueueItemModel>> getPendingItems(String userId) async {
    final db = await databaseHelper.database;
    final rows = await db.query(
      'sync_queue',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at ASC',
    );
    return rows.map(SyncQueueItemModel.fromMap).toList();
  }

  Future<int> getPendingCount(String userId) async {
    final db = await databaseHelper.database;
    final res = await db.rawQuery(
      'SELECT COUNT(*) as total FROM sync_queue WHERE user_id = ?',
      [userId],
    );
    return Sqflite.firstIntValue(res) ?? 0;
  }

  Future<void> markCompleted(String queueId) async {
    final db = await databaseHelper.database;
    await db.delete('sync_queue', where: 'id = ?', whereArgs: [queueId]);
  }

  Future<void> markFailed(String queueId, String errorMessage) async {
    final db = await databaseHelper.database;
    await db.rawUpdate(
      'UPDATE sync_queue SET retry_count = retry_count + 1, last_error = ? WHERE id = ?',
      [errorMessage, queueId],
    );
  }
}
