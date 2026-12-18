import 'package:firebase_auth/firebase_auth.dart';

import '../../core/config/firebase_bootstrap.dart';
import '../../domain/entities/app_user.dart';

/// Sumber data autentikasi nyata menggunakan Firebase Authentication (Email/Password).
class FirebaseAuthDataSource {
  FirebaseAuth? _authInstance;

  FirebaseAuthDataSource({FirebaseAuth? firebaseAuth}) : _authInstance = firebaseAuth;

  FirebaseAuth get _auth {
    if (!FirebaseBootstrap.isInitialized && _authInstance == null) {
      throw Exception(
        'Firebase belum dikonfigurasi. Jalankan `flutterfire configure` atau tambahkan google-services.json.',
      );
    }
    return _authInstance ??= FirebaseAuth.instance;
  }

  AppUser? _mapUser(User? user) {
    if (user == null) return null;
    return AppUser(
      uid: user.uid,
      email: user.email ?? '',
      displayName: user.displayName,
    );
  }

  Stream<AppUser?> authStateChanges() {
    if (!FirebaseBootstrap.isInitialized && _authInstance == null) {
      return Stream<AppUser?>.value(null);
    }
    return _auth.authStateChanges().map(_mapUser);
  }

  AppUser? get currentUser {
    if (!FirebaseBootstrap.isInitialized && _authInstance == null) {
      return null;
    }
    return _mapUser(_auth.currentUser);
  }

  Future<AppUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final mapped = _mapUser(credential.user);
      if (mapped == null) {
        throw Exception('Gagal membaca data pengguna setelah login.');
      }
      return mapped;
    } on FirebaseAuthException catch (e) {
      throw Exception(_mapAuthError(e));
    }
  }

  Future<AppUser> signUpWithEmail({
    required String email,
    required String password,
    String? displayName,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw Exception('Registrasi berhasil tetapi data pengguna tidak ditemukan.');
      }
      if (displayName != null && displayName.trim().isNotEmpty) {
        await user.updateDisplayName(displayName.trim());
        await user.reload();
      }
      return AppUser(
        uid: user.uid,
        email: user.email ?? email.trim(),
        displayName: displayName?.trim().isNotEmpty == true
            ? displayName!.trim()
            : user.displayName,
      );
    } on FirebaseAuthException catch (e) {
      throw Exception(_mapAuthError(e));
    }
  }

  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw Exception(_mapAuthError(e));
    }
  }

  Future<void> signOut() async {
    if (!FirebaseBootstrap.isInitialized && _authInstance == null) return;
    await _auth.signOut();
  }

  String _mapAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'Email belum terdaftar. Yuk daftar akun dulu.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email atau password salah. Coba cek lagi ya.';
      case 'email-already-in-use':
        return 'Email ini sudah terdaftar. Silakan login atau reset password.';
      case 'invalid-email':
        return 'Format email tidak valid.';
      case 'weak-password':
        return 'Password terlalu lemah. Gunakan minimal 6 karakter.';
      case 'network-request-failed':
        return 'Tidak ada koneksi internet. Cek jaringanmu lalu coba lagi.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi.';
      case 'user-disabled':
        return 'Akun ini dinonaktifkan. Hubungi administrator untuk bantuan.';
      case 'operation-not-allowed':
        return 'Login Email/Password belum diaktifkan di Firebase Console.';
      case 'channel-error':
        return 'Lengkapi email dan password terlebih dahulu.';
      default:
        return e.message ?? 'Terjadi kesalahan autentikasi (${e.code}).';
    }
  }
}
