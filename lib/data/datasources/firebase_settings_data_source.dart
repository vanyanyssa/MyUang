import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/config/firebase_bootstrap.dart';
import '../../domain/entities/reminder_setting.dart';

/// Sumber data cloud Firestore untuk koleksi `users/{userId}/settings`.
class FirebaseSettingsDataSource {
  FirebaseFirestore? _firestoreInstance;

  FirebaseSettingsDataSource({FirebaseFirestore? firestore})
      : _firestoreInstance = firestore;

  FirebaseFirestore get _db {
    if (!FirebaseBootstrap.isInitialized && _firestoreInstance == null) {
      throw StateError('Firebase Firestore belum diinisialisasi.');
    }
    return _firestoreInstance ??= FirebaseFirestore.instance;
  }

  CollectionReference<Map<String, dynamic>> _collection(String userId) {
    return _db.collection('users').doc(userId).collection('settings');
  }

  Future<void> upsertThemeSetting({
    required String userId,
    required ThemeMode mode,
    required DateTime updatedAt,
  }) async {
    await _collection(userId).doc('theme').set({
      'id': 'theme',
      'themeMode': mode.name,
      'updatedAt': updatedAt.toIso8601String(),
    }, SetOptions(merge: true));
  }

  Future<({ThemeMode mode, DateTime updatedAt})?> fetchThemeSetting(
    String userId,
  ) async {
    final doc = await _collection(userId).doc('theme').get();
    final data = doc.data();
    if (!doc.exists || data == null) return null;

    final modeStr = data['themeMode'] as String?;
    final mode = switch (modeStr) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    final updatedAt = _parseTimestamp(data['updatedAt']) ?? DateTime.now();
    return (mode: mode, updatedAt: updatedAt);
  }

  Future<void> upsertReminderSetting({
    required String userId,
    required ReminderSetting setting,
    required DateTime updatedAt,
  }) async {
    await _collection(userId).doc('reminder').set({
      'id': 'reminder',
      'enabled': setting.enabled,
      'hour': setting.hour,
      'minute': setting.minute,
      'updatedAt': updatedAt.toIso8601String(),
    }, SetOptions(merge: true));
  }

  Future<({ReminderSetting setting, DateTime updatedAt})?> fetchReminderSetting(
    String userId,
  ) async {
    final doc = await _collection(userId).doc('reminder').get();
    final data = doc.data();
    if (!doc.exists || data == null) return null;

    final enabled = (data['enabled'] as bool?) ?? false;
    final hour = ((data['hour'] as num?)?.toInt() ?? 20).clamp(0, 23);
    final minute = ((data['minute'] as num?)?.toInt() ?? 0).clamp(0, 59);
    final updatedAt = _parseTimestamp(data['updatedAt']) ?? DateTime.now();

    return (
      setting: ReminderSetting(enabled: enabled, hour: hour, minute: minute),
      updatedAt: updatedAt,
    );
  }

  static DateTime? _parseTimestamp(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is String) return DateTime.tryParse(raw);
    if (raw is DateTime) return raw;
    return null;
  }
}
