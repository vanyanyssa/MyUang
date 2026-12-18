import 'package:flutter_test/flutter_test.dart';
import 'package:myuang/data/datasources/database_helper.dart';
import 'package:myuang/data/datasources/sync_queue_data_source.dart';
import 'package:myuang/data/models/sync_queue_item_model.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('SQLite Migration v1 -> v2 & SyncQueue Tests', () {
    test('migrateDatabase preserves v1 transactions and creates budgets & sync_queue',
        () async {
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE transactions (
                id TEXT PRIMARY KEY,
                type TEXT NOT NULL,
                amount REAL NOT NULL,
                category TEXT NOT NULL,
                note TEXT,
                date TEXT NOT NULL
              )
            ''');
          },
        ),
      );

      // Sisipkan data transaksi lama ala versi 1
      await db.insert('transactions', {
        'id': 'legacy-tx-1',
        'type': 'expense',
        'amount': 75000.0,
        'category': 'Makanan',
        'note': 'Sarapan lama',
        'date': '2026-10-01T08:00:00.000',
      });

      await DatabaseHelper.migrateDatabase(db, 1, 2);

      final txs = await db.query('transactions');
      expect(txs.length, 1);
      expect(txs.first['id'], 'legacy-tx-1');
      expect(txs.first['amount'], 75000.0);
      expect(txs.first['sync_status'], 'pending');
      expect(txs.first['updated_at'], '2026-10-01T08:00:00.000');

      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name IN ('budgets', 'sync_queue')",
      );
      expect(tables.length, 2);

      await db.close();
    });

    test('SyncQueueItemModel serializes and SyncQueue deduplicates per entity',
        () async {
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 2,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE sync_queue (
                id TEXT PRIMARY KEY,
                user_id TEXT NOT NULL,
                entity_type TEXT NOT NULL,
                entity_id TEXT NOT NULL,
                operation TEXT NOT NULL,
                payload TEXT,
                created_at TEXT NOT NULL,
                retry_count INTEGER NOT NULL DEFAULT 0,
                last_error TEXT
              )
            ''');
          },
        ),
      );

      final helper = DatabaseHelper.instance;
      final queueDs = SyncQueueDataSource(databaseHelper: helper);

      await queueDs.enqueue(
        userId: 'uid-1',
        entityType: 'transaction',
        entityId: 'tx-99',
        operation: 'upsert',
        executor: db,
      );
      await queueDs.enqueue(
        userId: 'uid-1',
        entityType: 'transaction',
        entityId: 'tx-99',
        operation: 'delete',
        executor: db,
      );

      final rows = await db.query('sync_queue', where: 'user_id = ?', whereArgs: ['uid-1']);
      expect(rows.length, 1);
      final model = SyncQueueItemModel.fromMap(rows.first);
      expect(model.operation, 'delete');
      expect(model.entityId, 'tx-99');

      await db.close();
    });
  });
}
