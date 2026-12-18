/// Item antrean sinkronisasi lokal untuk perubahan data yang belum terkirim ke cloud.
class SyncQueueItemModel {
  final String id;
  final String userId;
  final String entityType; // 'transaction' | 'budget'
  final String entityId;
  final String operation; // 'upsert' | 'delete'
  final String? payload;
  final DateTime createdAt;
  final int retryCount;
  final String? lastError;

  const SyncQueueItemModel({
    required this.id,
    required this.userId,
    required this.entityType,
    required this.entityId,
    required this.operation,
    this.payload,
    required this.createdAt,
    this.retryCount = 0,
    this.lastError,
  });

  factory SyncQueueItemModel.fromMap(Map<String, dynamic> map) {
    return SyncQueueItemModel(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      entityType: map['entity_type'] as String,
      entityId: map['entity_id'] as String,
      operation: map['operation'] as String,
      payload: map['payload'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
      retryCount: (map['retry_count'] as int?) ?? 0,
      lastError: map['last_error'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'entity_type': entityType,
      'entity_id': entityId,
      'operation': operation,
      'payload': payload,
      'created_at': createdAt.toIso8601String(),
      'retry_count': retryCount,
      'last_error': lastError,
    };
  }
}
