/// Status sinkronisasi data lokal terhadap Firebase Cloud Firestore/Storage.
enum SyncStatus {
  synced,
  pending,
  failed;

  static SyncStatus fromString(String? value) {
    switch (value) {
      case 'synced':
        return SyncStatus.synced;
      case 'failed':
        return SyncStatus.failed;
      case 'pending':
      default:
        return SyncStatus.pending;
    }
  }
}
