import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';

/// Mengelola inisialisasi Firebase secara aman agar aplikasi tetap berjalan
/// dengan mode lokal jika file konfigurasi Firebase belum ditambahkan.
class FirebaseBootstrap {
  static bool _isInitialized = false;
  static String? _initError;

  static bool get isInitialized => _isInitialized;
  static String? get initError => _initError;

  /// Menginisialisasi Firebase App menggunakan [DefaultFirebaseOptions.currentPlatform]
  /// (jika sudah dikonfigurasi via `flutterfire configure`) atau fallback ke
  /// `google-services.json` pada Android. Jika belum tersedia, aplikasi tetap
  /// berjalan aman dengan Mode Lokal Offline.
  static Future<bool> initialize({FirebaseOptions? options}) async {
    if (_isInitialized) return true;
    try {
      if (Firebase.apps.isEmpty) {
        final resolvedOptions = options ?? _resolveDefaultOptions();
        if (resolvedOptions != null) {
          await Firebase.initializeApp(options: resolvedOptions);
        } else if (!kIsWeb) {
          await Firebase.initializeApp();
        } else {
          throw StateError(
            'Konfigurasi Firebase Web belum tersedia. Jalankan `flutterfire configure`.',
          );
        }
      }
      _isInitialized = true;
      _initError = null;
      return true;
    } catch (e) {
      _isInitialized = false;
      _initError = e.toString();
      return false;
    }
  }

  static FirebaseOptions? _resolveDefaultOptions() {
    try {
      return DefaultFirebaseOptions.currentPlatform;
    } on UnsupportedError {
      return null;
    }
  }

  /// Helper khusus pengujian untuk menyetel status inisialisasi.
  static void resetForTest({bool initialized = false, String? error}) {
    _isInitialized = initialized;
    _initError = error;
  }
}
