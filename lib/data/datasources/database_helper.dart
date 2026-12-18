import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

/// Mengelola koneksi dan migrasi versi database SQLite lokal (`myuang.db`).
class DatabaseHelper {
  static const int databaseVersion = 2;

  static final DatabaseHelper instance = DatabaseHelper._init();

  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('myuang.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    if (kIsWeb) {
      databaseFactory = databaseFactoryFfiWeb;
      return await openDatabase(
        filePath,
        version: databaseVersion,
        onCreate: _createDB,
        onUpgrade: _onUpgrade,
      );
    }

    if (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: databaseVersion,
      onCreate: _createDB,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE transactions (
        id TEXT PRIMARY KEY,
        type TEXT NOT NULL,
        amount REAL NOT NULL,
        category TEXT NOT NULL,
        note TEXT,
        date TEXT NOT NULL,
        user_id TEXT,
        image_path TEXT,
        receipt_url TEXT,
        receipt_storage_path TEXT,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');

    await _createBudgetsAndSyncTables(db);
  }

  /// Migrasi bertahap yang mempertahankan seluruh data transaksi pengguna lama.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    await migrateDatabase(db, oldVersion, newVersion);
  }

  /// Fungsi statis agar skema migrasi v1 -> v2 dapat diuji langsung di unit test.
  static Future<void> migrateDatabase(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      final columns = await db.rawQuery('PRAGMA table_info(transactions)');
      final existingCols = columns.map((c) => c['name'] as String).toSet();

      final additions = <String, String>{
        'user_id': 'TEXT',
        'image_path': 'TEXT',
        'receipt_url': 'TEXT',
        'receipt_storage_path': 'TEXT',
        'sync_status': "TEXT NOT NULL DEFAULT 'pending'",
        'updated_at': 'TEXT',
        'deleted_at': 'TEXT',
      };

      for (final entry in additions.entries) {
        if (!existingCols.contains(entry.key)) {
          await db.execute(
            'ALTER TABLE transactions ADD COLUMN ${entry.key} ${entry.value}',
          );
        }
      }

      // Backfill updated_at pada transaksi lama agar siap disinkronkan
      await db.execute(
        'UPDATE transactions SET updated_at = date WHERE updated_at IS NULL',
      );

      await _createBudgetsAndSyncTables(db);
    }
  }

  static Future<void> _createBudgetsAndSyncTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS budgets (
        id TEXT PRIMARY KEY,
        user_id TEXT,
        category TEXT NOT NULL,
        amount REAL NOT NULL,
        month INTEGER NOT NULL,
        year INTEGER NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        deleted_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_queue (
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
  }

  Future<void> close() async {
    final db = _database;
    if (db != null) {
      await db.close();
      _database = null;
    }
  }
}
