import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';

import '../../core/config/firebase_bootstrap.dart';
import '../../domain/entities/sync_status.dart';
import '../datasources/budget_local_data_source.dart';
import '../datasources/firebase_budget_data_source.dart';
import '../datasources/firebase_receipt_data_source.dart';
import '../datasources/firebase_settings_data_source.dart';
import '../datasources/firebase_transaction_data_source.dart';
import '../datasources/reminder_local_data_source.dart';
import '../datasources/settings_local_data_source.dart';
import '../datasources/sync_queue_data_source.dart';
import '../datasources/transaction_local_data_source.dart';
import '../models/sync_queue_item_model.dart';
import '../models/transaction_model.dart';
import 'local_receipt_storage_service.dart';

/// Hasil satu siklus sinkronisasi dua arah (SQLite <-> Firestore/Storage).
class SyncRunResult {
  final bool isOnline;
  final bool isCloudEnabled;
  final int pendingCount;
  final int pushedCount;
  final int pulledCount;
  final int claimedCount;
  final bool settingsUpdated;
  final String? errorMessage;

  const SyncRunResult({
    required this.isOnline,
    required this.isCloudEnabled,
    required this.pendingCount,
    this.pushedCount = 0,
    this.pulledCount = 0,
    this.claimedCount = 0,
    this.settingsUpdated = false,
    this.errorMessage,
  });
}

/// Mengorkestrasi sinkronisasi offline-first secara eksplisit antara SQLite lokal,
/// antrean `sync_queue`, Cloud Firestore, dan Firebase Storage.
class SyncService {
  final TransactionLocalDataSource transactionLocalDataSource;
  final BudgetLocalDataSource budgetLocalDataSource;
  final SyncQueueDataSource syncQueueDataSource;
  final FirebaseTransactionDataSource firebaseTransactionDataSource;
  final FirebaseBudgetDataSource firebaseBudgetDataSource;
  final FirebaseReceiptDataSource firebaseReceiptDataSource;
  final SettingsLocalDataSource? settingsLocalDataSource;
  final ReminderLocalDataSource? reminderLocalDataSource;
  final FirebaseSettingsDataSource? firebaseSettingsDataSource;
  final LocalReceiptStorageService? localReceiptStorageService;
  final Connectivity? connectivity;

  bool _isSyncing = false;
  bool _resyncRequested = false;

  SyncService({
    required this.transactionLocalDataSource,
    required this.budgetLocalDataSource,
    required this.syncQueueDataSource,
    required this.firebaseTransactionDataSource,
    required this.firebaseBudgetDataSource,
    required this.firebaseReceiptDataSource,
    this.settingsLocalDataSource,
    this.reminderLocalDataSource,
    this.firebaseSettingsDataSource,
    this.localReceiptStorageService,
    this.connectivity,
  });

  Future<bool> hasNetworkConnection() async {
    try {
      final results = await (connectivity ?? Connectivity()).checkConnectivity();
      return results.any((r) => r != ConnectivityResult.none);
    } catch (_) {
      return false;
    }
  }

  /// Menjalankan sinkronisasi push (antrean lokal -> Firebase) lalu pull (Firestore -> SQLite).
  Future<SyncRunResult> synchronize({required String userId}) async {
    if (!FirebaseBootstrap.isInitialized || userId == 'local_guest') {
      return const SyncRunResult(
        isOnline: false,
        isCloudEnabled: false,
        pendingCount: 0,
      );
    }

    if (_isSyncing) {
      _resyncRequested = true;
      final pending = await syncQueueDataSource.getPendingCount(userId);
      return SyncRunResult(
        isOnline: true,
        isCloudEnabled: true,
        pendingCount: pending,
      );
    }

    _isSyncing = true;
    int totalPushed = 0;
    int totalPulled = 0;
    int totalClaimed = 0;
    bool anySettingsUpdated = false;
    bool isOnline = true;
    String? lastError;

    try {
      do {
        _resyncRequested = false;
        lastError = null;

        // Adopsi data lokal lama sebelum login bahkan jika perangkat sedang offline
        totalClaimed +=
            await transactionLocalDataSource.claimLegacyLocalData(userId);
        totalClaimed +=
            await budgetLocalDataSource.claimLegacyLocalData(userId);

        isOnline = await hasNetworkConnection();
        if (!isOnline) {
          break;
        }

        // 1. PUSH: Proses seluruh antrean lokal sesuai urutan waktu
        final queue = await syncQueueDataSource.getPendingItems(userId);
        for (final item in queue) {
          try {
            if (item.entityType == 'transaction') {
              await _pushTransactionItem(userId, item);
            } else if (item.entityType == 'budget') {
              await _pushBudgetItem(userId, item.entityId, item.operation);
            }
            await syncQueueDataSource.markCompleted(item.id);
            totalPushed++;
          } catch (e) {
            lastError = e.toString();
            await syncQueueDataSource.markFailed(item.id, lastError);
            if (item.entityType == 'transaction') {
              await transactionLocalDataSource.updateSyncMetadata(
                id: item.entityId,
                syncStatus: SyncStatus.failed,
              );
            } else if (item.entityType == 'budget') {
              await budgetLocalDataSource.updateSyncStatus(
                item.entityId,
                SyncStatus.failed,
              );
            }
          }
        }

        // Push & Pull Settings (Tema & Pengingat)
        if (await _syncSettings(userId)) {
          anySettingsUpdated = true;
        }

        // 2. PULL: Ambil data terbaru dari Firestore & gabungkan dengan aman ke SQLite
        final remoteTransactions =
            await firebaseTransactionDataSource.fetchAllTransactions(userId);
        for (final remoteTx in remoteTransactions) {
          await transactionLocalDataSource.upsertFromRemote(remoteTx);
          totalPulled++;
        }

        final remoteBudgets =
            await firebaseBudgetDataSource.fetchAllBudgets(userId);
        for (final remoteBudget in remoteBudgets) {
          await budgetLocalDataSource.upsertFromRemote(remoteBudget);
          totalPulled++;
        }
      } while (_resyncRequested);
    } catch (e) {
      lastError = e.toString();
    } finally {
      _isSyncing = false;
      _resyncRequested = false;
    }

    final remainingPending = await syncQueueDataSource.getPendingCount(userId);
    return SyncRunResult(
      isOnline: isOnline,
      isCloudEnabled: true,
      pendingCount: remainingPending,
      pushedCount: totalPushed,
      pulledCount: totalPulled,
      claimedCount: totalClaimed,
      settingsUpdated: anySettingsUpdated,
      errorMessage: lastError,
    );
  }

  Future<bool> _syncSettings(String userId) async {
    final remoteSettings = firebaseSettingsDataSource;
    if (remoteSettings == null) return false;

    bool updatedFromRemote = false;

    final localTheme = settingsLocalDataSource;
    if (localTheme != null) {
      if (localTheme.isPendingSync) {
        final mode = await localTheme.getThemeMode();
        await remoteSettings.upsertThemeSetting(
          userId: userId,
          mode: mode,
          updatedAt: localTheme.getUpdatedAt() ?? DateTime.now(),
        );
        await localTheme.markSynced();
      } else {
        final remote = await remoteSettings.fetchThemeSetting(userId);
        if (remote != null) {
          final changed = await localTheme.upsertFromRemote(
            mode: remote.mode,
            remoteUpdatedAt: remote.updatedAt,
          );
          if (changed) updatedFromRemote = true;
        }
      }
    }

    final localReminder = reminderLocalDataSource;
    if (localReminder != null) {
      if (localReminder.isPendingSync) {
        final setting = await localReminder.getReminderSetting();
        await remoteSettings.upsertReminderSetting(
          userId: userId,
          setting: setting,
          updatedAt: localReminder.getUpdatedAt() ?? DateTime.now(),
        );
        await localReminder.markSynced();
      } else {
        final remote = await remoteSettings.fetchReminderSetting(userId);
        if (remote != null) {
          final changed = await localReminder.upsertFromRemote(
            setting: remote.setting,
            remoteUpdatedAt: remote.updatedAt,
          );
          if (changed) updatedFromRemote = true;
        }
      }
    }

    return updatedFromRemote;
  }

  List<String> _extractDeletePaths(String? rawPayload) {
    if (rawPayload == null || rawPayload.isEmpty) return const [];
    try {
      final decoded = jsonDecode(rawPayload) as Map<String, dynamic>;
      final list = decoded['deleteStoragePaths'];
      if (list is List) {
        return list.whereType<String>().where((s) => s.isNotEmpty).toList();
      }
    } catch (_) {
      // Abaikan payload rusak
    }
    return const [];
  }

  Future<void> _pushTransactionItem(
    String userId,
    SyncQueueItemModel item,
  ) async {
    final txId = item.entityId;
    final localTx = await transactionLocalDataSource.getTransactionById(txId);
    if (localTx == null) return;

    final queuedDeletePaths = _extractDeletePaths(item.payload);

    if (item.operation == 'delete' || localTx.deletedAt != null) {
      final pathsToDelete = <String>{
        ...queuedDeletePaths,
        if (localTx.receiptStoragePath != null &&
            localTx.receiptStoragePath!.isNotEmpty)
          localTx.receiptStoragePath!,
      };
      for (final path in pathsToDelete) {
        try {
          await firebaseReceiptDataSource.deleteReceipt(path);
        } catch (_) {
          // Abaikan jika Firebase Storage belum diaktifkan (Spark Plan)
        }
      }
      await firebaseTransactionDataSource.softDeleteTransaction(userId, localTx);
      await (localReceiptStorageService ?? LocalReceiptStorageService())
          .deleteLocalReceipt(localTx.imagePath);
      await transactionLocalDataSource.updateSyncMetadata(
        id: txId,
        syncStatus: SyncStatus.synced,
      );
      return;
    }

    // Upload foto bukti (Android & Web) jika ada gambar lokal & belum diunggah.
    // Jika Firebase Storage belum aktif (misal Spark Plan), transaksi tetap
    // disinkronkan ke Firestore dan foto tetap tersimpan aman secara lokal.
    var updatedTx = localTx;
    if (localTx.imagePath != null &&
        localTx.imagePath!.isNotEmpty &&
        (localTx.receiptUrl == null || localTx.receiptUrl!.isEmpty)) {
      try {
        final uploadRes = await firebaseReceiptDataSource.uploadReceipt(
          userId: userId,
          transactionId: localTx.id,
          localFilePath: localTx.imagePath!,
        );
        updatedTx = TransactionModel.fromEntity(
          localTx.copyWith(
            receiptUrl: uploadRes.downloadUrl,
            receiptStoragePath: uploadRes.storagePath,
          ),
        );
        await transactionLocalDataSource.updateSyncMetadata(
          id: txId,
          syncStatus: SyncStatus.pending,
          receiptUrl: uploadRes.downloadUrl,
          receiptStoragePath: uploadRes.storagePath,
        );
      } catch (_) {
        // Fallback: lanjutkan sinkronisasi data transaksi ke Firestore tanpa URL cloud
      }
    }

    await firebaseTransactionDataSource.upsertTransaction(userId, updatedTx);

    for (final oldPath in queuedDeletePaths) {
      if (oldPath != updatedTx.receiptStoragePath) {
        try {
          await firebaseReceiptDataSource.deleteReceipt(oldPath);
        } catch (_) {
          // Abaikan jika Firebase Storage belum diaktifkan
        }
      }
    }

    await transactionLocalDataSource.updateSyncMetadata(
      id: txId,
      syncStatus: SyncStatus.synced,
    );
  }

  Future<void> _pushBudgetItem(
    String userId,
    String budgetId,
    String operation,
  ) async {
    final localBudget = await budgetLocalDataSource.getBudgetById(budgetId);
    if (localBudget == null) return;

    if (operation == 'delete' || localBudget.deletedAt != null) {
      await firebaseBudgetDataSource.softDeleteBudget(userId, localBudget);
    } else {
      await firebaseBudgetDataSource.upsertBudget(userId, localBudget);
    }
    await budgetLocalDataSource.updateSyncStatus(budgetId, SyncStatus.synced);
  }
}
