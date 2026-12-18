import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myuang/core/config/firebase_bootstrap.dart';
import 'package:myuang/data/datasources/budget_local_data_source.dart';
import 'package:myuang/data/datasources/database_helper.dart';
import 'package:myuang/data/datasources/firebase_budget_data_source.dart';
import 'package:myuang/data/datasources/firebase_receipt_data_source.dart';
import 'package:myuang/data/datasources/firebase_settings_data_source.dart';
import 'package:myuang/data/datasources/firebase_transaction_data_source.dart';
import 'package:myuang/data/datasources/reminder_local_data_source.dart';
import 'package:myuang/data/datasources/settings_local_data_source.dart';
import 'package:myuang/data/datasources/sync_queue_data_source.dart';
import 'package:myuang/data/datasources/transaction_local_data_source.dart';
import 'package:myuang/data/models/budget_model.dart';
import 'package:myuang/data/models/transaction_model.dart';
import 'package:myuang/data/services/local_receipt_storage_service.dart';
import 'package:myuang/data/services/sync_service.dart';
import 'package:myuang/domain/entities/app_user.dart';
import 'package:myuang/domain/entities/reminder_setting.dart';
import 'package:myuang/domain/entities/sync_status.dart';
import 'package:myuang/domain/repositories/auth_repository.dart';
import 'package:myuang/domain/usecases/auth_usecases.dart';
import 'package:myuang/presentation/bloc/auth/auth_cubit.dart';
import 'package:myuang/presentation/bloc/auth/auth_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeConnectivity implements Connectivity {
  List<ConnectivityResult> results;
  _FakeConnectivity(this.results);

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => results;

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      const Stream.empty();
}

class _FakeFirebaseTxDataSource extends FirebaseTransactionDataSource {
  final Map<String, Map<String, TransactionModel>> store = {};
  Completer<void>? upsertGate;

  @override
  Future<void> upsertTransaction(
    String userId,
    TransactionModel transaction,
  ) async {
    if (upsertGate != null && !upsertGate!.isCompleted) {
      await upsertGate!.future;
    }
    store.putIfAbsent(userId, () => {})[transaction.id] = transaction;
  }

  @override
  Future<void> softDeleteTransaction(
    String userId,
    TransactionModel transaction,
  ) async {
    store.putIfAbsent(userId, () => {})[transaction.id] = transaction;
  }

  @override
  Future<List<TransactionModel>> fetchAllTransactions(String userId) async {
    return (store[userId] ?? {}).values.toList();
  }
}

class _FakeFirebaseBudgetDataSource extends FirebaseBudgetDataSource {
  final Map<String, Map<String, BudgetModel>> store = {};

  @override
  Future<void> upsertBudget(String userId, BudgetModel budget) async {
    store.putIfAbsent(userId, () => {})[budget.id] = budget;
  }

  @override
  Future<void> softDeleteBudget(String userId, BudgetModel budget) async {
    store.putIfAbsent(userId, () => {})[budget.id] = budget;
  }

  @override
  Future<List<BudgetModel>> fetchAllBudgets(String userId) async {
    return (store[userId] ?? {}).values.toList();
  }
}

class _FakeFirebaseReceiptDataSource extends FirebaseReceiptDataSource {
  final List<String> uploadedPaths = [];
  final List<String> deletedPaths = [];
  bool shouldFailUpload = false;

  @override
  Future<ReceiptUploadResult> uploadReceipt({
    required String userId,
    required String transactionId,
    required String localFilePath,
  }) async {
    if (shouldFailUpload) {
      throw Exception('Simulasi gagal upload Storage');
    }
    final storagePath = 'users/$userId/receipts/$transactionId/receipt.jpg';
    uploadedPaths.add(storagePath);
    return ReceiptUploadResult(
      downloadUrl: 'https://storage.example.com/$storagePath',
      storagePath: storagePath,
    );
  }

  @override
  Future<void> deleteReceipt(String storagePath) async {
    if (storagePath.isNotEmpty) {
      deletedPaths.add(storagePath);
    }
  }
}

class _FakeFirebaseSettingsDataSource extends FirebaseSettingsDataSource {
  final Map<String, ({ThemeMode mode, DateTime updatedAt})> themes = {};
  final Map<String, ({ReminderSetting setting, DateTime updatedAt})> reminders =
      {};

  @override
  Future<void> upsertThemeSetting({
    required String userId,
    required ThemeMode mode,
    required DateTime updatedAt,
  }) async {
    themes[userId] = (mode: mode, updatedAt: updatedAt);
  }

  @override
  Future<({ThemeMode mode, DateTime updatedAt})?> fetchThemeSetting(
    String userId,
  ) async {
    return themes[userId];
  }

  @override
  Future<void> upsertReminderSetting({
    required String userId,
    required ReminderSetting setting,
    required DateTime updatedAt,
  }) async {
    reminders[userId] = (setting: setting, updatedAt: updatedAt);
  }

  @override
  Future<({ReminderSetting setting, DateTime updatedAt})?> fetchReminderSetting(
    String userId,
  ) async {
    return reminders[userId];
  }
}

class _FakeAuthRepo implements AuthRepository {
  final bool failNotConfigured;
  AppUser? _user;

  _FakeAuthRepo({this.failNotConfigured = false});

  @override
  Stream<AppUser?> authStateChanges() => const Stream.empty();

  @override
  AppUser? get currentUser => _user;

  @override
  Future<void> sendPasswordResetEmail(String email) async {}

  @override
  Future<AppUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    if (failNotConfigured) {
      throw StateError('Firebase belum dikonfigurasi.');
    }
    _user = AppUser(uid: 'u1', email: email);
    return _user!;
  }

  @override
  Future<void> signOut() async {
    _user = null;
  }

  @override
  Future<AppUser> signUpWithEmail({
    required String email,
    required String password,
    String? displayName,
  }) async {
    _user = AppUser(uid: 'u1', email: email, displayName: displayName);
    return _user!;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late String activeUid;
  late DatabaseHelper dbHelper;
  late SyncQueueDataSource syncQueue;
  late TransactionLocalDataSource txLocal;
  late BudgetLocalDataSource budgetLocal;
  late _FakeFirebaseTxDataSource remoteTx;
  late _FakeFirebaseBudgetDataSource remoteBudget;
  late _FakeFirebaseReceiptDataSource remoteReceipt;
  late _FakeFirebaseSettingsDataSource remoteSettings;
  late SettingsLocalDataSource settingsLocal;
  late ReminderLocalDataSource reminderLocal;
  late _FakeConnectivity connectivity;
  late SyncService syncService;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    FirebaseBootstrap.resetForTest(initialized: true);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    activeUid = 'local_guest';
    dbHelper = DatabaseHelper.instance;
    final db = await dbHelper.database;
    await db.delete('transactions');
    await db.delete('budgets');
    await db.delete('sync_queue');

    syncQueue = SyncQueueDataSource(databaseHelper: dbHelper);
    txLocal = TransactionLocalDataSource(
      databaseHelper: dbHelper,
      syncQueueDataSource: syncQueue,
      activeUserIdProvider: () => activeUid,
    );
    budgetLocal = BudgetLocalDataSource(
      databaseHelper: dbHelper,
      syncQueueDataSource: syncQueue,
      activeUserIdProvider: () => activeUid,
    );
    remoteTx = _FakeFirebaseTxDataSource();
    remoteBudget = _FakeFirebaseBudgetDataSource();
    remoteReceipt = _FakeFirebaseReceiptDataSource();
    remoteSettings = _FakeFirebaseSettingsDataSource();
    settingsLocal = SettingsLocalDataSource(sharedPreferences: prefs);
    reminderLocal = ReminderLocalDataSource(sharedPreferences: prefs);
    connectivity = _FakeConnectivity([ConnectivityResult.wifi]);

    syncService = SyncService(
      transactionLocalDataSource: txLocal,
      budgetLocalDataSource: budgetLocal,
      syncQueueDataSource: syncQueue,
      firebaseTransactionDataSource: remoteTx,
      firebaseBudgetDataSource: remoteBudget,
      firebaseReceiptDataSource: remoteReceipt,
      settingsLocalDataSource: settingsLocal,
      reminderLocalDataSource: reminderLocal,
      firebaseSettingsDataSource: remoteSettings,
      connectivity: connectivity,
    );
  });

  tearDown(() {
    FirebaseBootstrap.resetForTest(initialized: false);
  });

  group('SyncService, Receipt, Settings & Auth Tests', () {
    test('claims legacy guest data even when offline and syncs once back online',
        () async {
      await txLocal.addTransaction(
        TransactionModel(
          id: 'tx-guest-1',
          type: 'expense',
          amount: 45000,
          category: 'Makanan',
          note: 'Sarapan offline',
          date: DateTime(2026, 12, 1),
        ),
      );

      activeUid = 'user-A';
      connectivity.results = [ConnectivityResult.none];

      final offlineResult = await syncService.synchronize(userId: 'user-A');
      expect(offlineResult.isOnline, isFalse);
      expect(offlineResult.claimedCount, 1);
      expect(offlineResult.pendingCount, 1);

      final userATxs = await txLocal.getTransactions();
      expect(userATxs.length, 1);
      expect(userATxs.first.userId, 'user-A');

      // Now back online -> pushes to Firestore
      connectivity.results = [ConnectivityResult.wifi];
      final onlineResult = await syncService.synchronize(userId: 'user-A');
      expect(onlineResult.isOnline, isTrue);
      expect(onlineResult.pushedCount, 1);
      expect(onlineResult.pendingCount, 0);
      expect(remoteTx.store['user-A']?['tx-guest-1']?.amount, 45000);

      final syncedTx = await txLocal.getTransactionById('tx-guest-1');
      expect(syncedTx?.syncStatus, SyncStatus.synced);
    });

    test('isolates SQLite data per UID and handles soft delete tombstones',
        () async {
      activeUid = 'user-A';
      await txLocal.addTransaction(
        TransactionModel(
          id: 'tx-a1',
          type: 'income',
          amount: 1000000,
          category: 'Gaji',
          note: 'Gaji A',
          date: DateTime(2026, 12, 1),
        ),
      );
      await syncService.synchronize(userId: 'user-A');

      // Switch to User B -> User B does not see User A's data
      activeUid = 'user-B';
      expect(await txLocal.getTransactions(), isEmpty);

      // User A deletes tx-a1 -> tombstone propagated to Firestore and not resurrected
      activeUid = 'user-A';
      await txLocal.deleteTransaction('tx-a1');
      final res = await syncService.synchronize(userId: 'user-A');
      expect(res.pushedCount, 1);
      expect(remoteTx.store['user-A']?['tx-a1']?.deletedAt, isNotNull);
      expect(await txLocal.getTransactions(), isEmpty);
    });

    test('uploads Web Data URI receipt and cleans up replaced Storage object',
        () async {
      activeUid = 'user-A';
      final sampleBytes = base64Encode([137, 80, 78, 71, 13, 10, 26, 10]);
      final dataUri = 'data:image/png;base64,$sampleBytes';

      await txLocal.addTransaction(
        TransactionModel(
          id: 'tx-receipt-1',
          type: 'expense',
          amount: 75000,
          category: 'Belanja',
          note: 'Dengan struk',
          date: DateTime(2026, 12, 2),
          imagePath: dataUri,
        ),
      );

      final firstSync = await syncService.synchronize(userId: 'user-A');
      expect(firstSync.errorMessage, isNull);
      expect(remoteReceipt.uploadedPaths.length, 1);

      final afterUpload = await txLocal.getTransactionById('tx-receipt-1');
      expect(afterUpload?.receiptUrl, isNotNull);
      expect(afterUpload?.receiptStoragePath, isNotNull);

      // Remove receipt -> old Storage object must be deleted on next sync
      await txLocal.updateTransaction(
        TransactionModel.fromEntity(
          afterUpload!.copyWith(
            clearImagePath: true,
            clearReceiptUrl: true,
            clearReceiptStoragePath: true,
          ),
        ),
      );
      await syncService.synchronize(userId: 'user-A');
      expect(remoteReceipt.deletedPaths, contains(afterUpload.receiptStoragePath));
    });

    test('syncs transaction to Firestore even when Storage upload fails',
        () async {
      activeUid = 'user-A';
      remoteReceipt.shouldFailUpload = true;
      final sampleBytes = base64Encode([137, 80, 78, 71, 13, 10, 26, 10]);
      final dataUri = 'data:image/png;base64,$sampleBytes';

      await txLocal.addTransaction(
        TransactionModel(
          id: 'tx-no-storage-1',
          type: 'expense',
          amount: 55000,
          category: 'Makanan',
          note: 'Struk lokal saja',
          date: DateTime(2026, 12, 4),
          imagePath: dataUri,
        ),
      );

      final result = await syncService.synchronize(userId: 'user-A');
      expect(result.errorMessage, isNull);
      expect(result.pushedCount, 1);
      expect(remoteTx.store['user-A']?['tx-no-storage-1']?.amount, 55000);

      final local = await txLocal.getTransactionById('tx-no-storage-1');
      expect(local?.syncStatus, SyncStatus.synced);
      expect(local?.imagePath, dataUri);
      expect(local?.receiptUrl, isNull);
    });

    test('resyncs queued mutations added while a sync cycle is in flight',
        () async {
      activeUid = 'user-A';
      remoteTx.upsertGate = Completer<void>();

      await txLocal.addTransaction(
        TransactionModel(
          id: 'tx-race-1',
          type: 'expense',
          amount: 10000,
          category: 'Makanan',
          note: 'Pertama',
          date: DateTime(2026, 12, 3),
        ),
      );

      final syncFuture = syncService.synchronize(userId: 'user-A');
      await Future<void>.delayed(const Duration(milliseconds: 30));

      // Add second tx while first sync is paused mid-flight
      await txLocal.addTransaction(
        TransactionModel(
          id: 'tx-race-2',
          type: 'expense',
          amount: 20000,
          category: 'Transportasi',
          note: 'Kedua',
          date: DateTime(2026, 12, 3),
        ),
      );
      final concurrentResult = await syncService.synchronize(userId: 'user-A');
      expect(concurrentResult.pendingCount, greaterThanOrEqualTo(1));

      remoteTx.upsertGate!.complete();
      final finalResult = await syncFuture;
      expect(finalResult.pendingCount, 0);
      expect(remoteTx.store['user-A']?.keys, containsAll(['tx-race-1', 'tx-race-2']));
    });

    test('syncs theme and reminder settings bidirectionally with Firestore',
        () async {
      activeUid = 'user-A';
      await settingsLocal.setThemeMode(ThemeMode.dark);
      await reminderLocal.saveReminderSetting(
        const ReminderSetting(enabled: true, hour: 19, minute: 30),
      );

      await syncService.synchronize(userId: 'user-A');
      expect(remoteSettings.themes['user-A']?.mode, ThemeMode.dark);
      expect(remoteSettings.reminders['user-A']?.setting.hour, 19);
      expect(settingsLocal.isPendingSync, isFalse);

      // Remote update newer than local
      remoteSettings.themes['user-A'] = (
        mode: ThemeMode.light,
        updatedAt: DateTime.now().add(const Duration(minutes: 5)),
      );
      final pullResult = await syncService.synchronize(userId: 'user-A');
      expect(pullResult.settingsUpdated, isTrue);
      expect(await settingsLocal.getThemeMode(), ThemeMode.light);
    });

    test('LocalReceiptStorageService validates file size and type', () {
      expect(
        () => LocalReceiptStorageService.validateReceipt(
          byteLength: 0,
          fileName: 'a.jpg',
        ),
        throwsFormatException,
      );
      expect(
        () => LocalReceiptStorageService.validateReceipt(
          byteLength: LocalReceiptStorageService.maxReceiptSizeBytes,
          fileName: 'a.jpg',
        ),
        throwsFormatException,
      );
      expect(
        () => LocalReceiptStorageService.validateReceipt(
          byteLength: 1024,
          fileName: 'doc.pdf',
          mimeType: 'application/pdf',
        ),
        throwsFormatException,
      );
      expect(
        () => LocalReceiptStorageService.validateReceipt(
          byteLength: 2048,
          fileName: 'struk.png',
          mimeType: 'image/png',
        ),
        returnsNormally,
      );
    });

    test('TransactionModel and BudgetModel parse Firestore Timestamp safely',
        () {
      final ts = Timestamp.fromDate(DateTime(2026, 12, 10, 9, 30));
      final tx = TransactionModel.fromFirestore(
        {
          'type': 'expense',
          'amount': 50000,
          'category': 'Makanan',
          'note': 'TS',
          'date': ts,
          'updatedAt': ts,
        },
        userId: 'u1',
        docId: 'tx-ts-1',
      );
      expect(tx.id, 'tx-ts-1');
      expect(tx.date.year, 2026);
      expect(tx.updatedAt?.hour, 9);

      final budget = BudgetModel.fromFirestore(
        {
          'category': 'Makanan',
          'amount': 500000,
          'month': 12,
          'year': 2026,
          'createdAt': ts,
          'updatedAt': ts,
        },
        userId: 'u1',
        docId: 'b-ts-1',
      );
      expect(budget.id, 'b-ts-1');
      expect(budget.amount, 500000);
    });

    test('AuthCubit strips Bad state prefix and omits signOut message for guest',
        () async {
      final repo = _FakeAuthRepo(failNotConfigured: true);
      final cubit = AuthCubit(
        authRepository: repo,
        signInUseCase: SignInWithEmail(repo),
        signUpUseCase: SignUpWithEmail(repo),
        resetPasswordUseCase: SendPasswordReset(repo),
        signOutUseCase: SignOutUser(repo),
      );

      await cubit.signIn(email: 'a@b.com', password: 'secret');
      expect(cubit.state, isA<AuthError>());
      expect((cubit.state as AuthError).message, 'Firebase belum dikonfigurasi.');

      cubit.continueAsLocalGuest();
      await cubit.signOut();
      expect(cubit.state, isA<AuthUnauthenticated>());
      expect((cubit.state as AuthUnauthenticated).infoMessage, isNull);

      await cubit.close();
    });
  });
}
