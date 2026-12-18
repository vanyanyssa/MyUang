import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/config/firebase_bootstrap.dart';
import '../../../data/services/sync_service.dart';

enum SyncVisualState {
  localOnly,
  synced,
  syncing,
  pending,
  offline,
  error,
}

class SyncState {
  final SyncVisualState status;
  final int pendingCount;
  final DateTime? lastSyncedAt;
  final String? errorMessage;

  const SyncState({
    required this.status,
    this.pendingCount = 0,
    this.lastSyncedAt,
    this.errorMessage,
  });

  String get label {
    switch (status) {
      case SyncVisualState.localOnly:
        return 'Mode Lokal';
      case SyncVisualState.synced:
        return 'Tersinkron';
      case SyncVisualState.syncing:
        return 'Menyinkronkan...';
      case SyncVisualState.pending:
        return 'Menunggu Sinkronisasi ($pendingCount)';
      case SyncVisualState.offline:
        return pendingCount > 0
            ? 'Offline • $pendingCount Menunggu'
            : 'Mode Offline';
      case SyncVisualState.error:
        return 'Gagal Sinkronisasi';
    }
  }
}

/// Cubit untuk memantau status koneksi, menjalankan sinkronisasi otomatis/manual,
/// dan memberi sinyal ke UI saat data cloud selesai ditarik ke SQLite.
class SyncCubit extends Cubit<SyncState> {
  final SyncService syncService;
  final String Function() activeUserIdProvider;
  final VoidCallback? onDataUpdatedFromSync;
  final VoidCallback? onSettingsUpdatedFromSync;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  SyncCubit({
    required this.syncService,
    required this.activeUserIdProvider,
    this.onDataUpdatedFromSync,
    this.onSettingsUpdatedFromSync,
    Connectivity? connectivity,
  }) : super(
          SyncState(
            status: FirebaseBootstrap.isInitialized
                ? SyncVisualState.synced
                : SyncVisualState.localOnly,
          ),
        ) {
    _connectivitySub =
        (connectivity ?? Connectivity()).onConnectivityChanged.listen((results) {
      final online = results.any((r) => r != ConnectivityResult.none);
      if (online) {
        syncNow();
      } else if (FirebaseBootstrap.isInitialized &&
          activeUserIdProvider() != 'local_guest') {
        emit(
          SyncState(
            status: SyncVisualState.offline,
            pendingCount: state.pendingCount,
            lastSyncedAt: state.lastSyncedAt,
          ),
        );
      }
    });
  }

  void resetToLocalOnly() {
    emit(const SyncState(status: SyncVisualState.localOnly));
  }

  Future<void> syncNow() async {
    final uid = activeUserIdProvider();
    if (!FirebaseBootstrap.isInitialized || uid == 'local_guest') {
      emit(const SyncState(status: SyncVisualState.localOnly));
      return;
    }

    if (state.status != SyncVisualState.syncing) {
      emit(
        SyncState(
          status: SyncVisualState.syncing,
          pendingCount: state.pendingCount,
          lastSyncedAt: state.lastSyncedAt,
        ),
      );
    }

    final result = await syncService.synchronize(userId: uid);

    if (!result.isCloudEnabled) {
      emit(const SyncState(status: SyncVisualState.localOnly));
      return;
    }

    if (result.claimedCount > 0 ||
        result.pushedCount > 0 ||
        result.pulledCount > 0) {
      onDataUpdatedFromSync?.call();
    }

    if (result.settingsUpdated) {
      onSettingsUpdatedFromSync?.call();
    }

    if (!result.isOnline) {
      emit(
        SyncState(
          status: SyncVisualState.offline,
          pendingCount: result.pendingCount,
          lastSyncedAt: state.lastSyncedAt,
        ),
      );
      return;
    }

    if (result.errorMessage != null) {
      emit(
        SyncState(
          status: SyncVisualState.error,
          pendingCount: result.pendingCount,
          lastSyncedAt: state.lastSyncedAt,
          errorMessage: result.errorMessage,
        ),
      );
    } else if (result.pendingCount > 0) {
      emit(
        SyncState(
          status: SyncVisualState.pending,
          pendingCount: result.pendingCount,
          lastSyncedAt: state.lastSyncedAt,
        ),
      );
    } else {
      emit(
        SyncState(
          status: SyncVisualState.synced,
          pendingCount: 0,
          lastSyncedAt: DateTime.now(),
        ),
      );
    }
  }

  @override
  Future<void> close() {
    _connectivitySub?.cancel();
    return super.close();
  }
}

typedef VoidCallback = void Function();
