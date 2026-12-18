import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/app_user.dart';
import '../../../domain/repositories/auth_repository.dart';
import '../../../domain/usecases/auth_usecases.dart';
import 'auth_state.dart';

/// Mengelola sesi autentikasi pengguna dan mode lokal offline.
class AuthCubit extends Cubit<AuthState> {
  final AuthRepository authRepository;
  final SignInWithEmail signInUseCase;
  final SignUpWithEmail signUpUseCase;
  final SendPasswordReset resetPasswordUseCase;
  final SignOutUser signOutUseCase;

  StreamSubscription<AppUser?>? _authSub;

  AuthCubit({
    required this.authRepository,
    required this.signInUseCase,
    required this.signUpUseCase,
    required this.resetPasswordUseCase,
    required this.signOutUseCase,
    AppUser? initialUser,
  }) : super(
          initialUser != null
              ? AuthAuthenticated(initialUser)
              : AuthUnauthenticated(),
        ) {
    _authSub = authRepository.authStateChanges().listen((user) {
      if (user != null) {
        emit(AuthAuthenticated(user));
      } else if (state is AuthAuthenticated &&
          !(state as AuthAuthenticated).user.isLocalGuest) {
        emit(AuthUnauthenticated());
      }
    });
  }

  AppUser? get currentUser {
    final s = state;
    if (s is AuthAuthenticated) return s.user;
    return authRepository.currentUser;
  }

  String _cleanError(Object e) {
    return e
        .toString()
        .replaceFirst('Exception: ', '')
        .replaceFirst('Bad state: ', '');
  }

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    emit(AuthLoading());
    try {
      final user = await signInUseCase(email: email, password: password);
      emit(AuthAuthenticated(user));
    } catch (e) {
      emit(AuthError(_cleanError(e)));
    }
  }

  Future<void> signUp({
    required String email,
    required String password,
    String? displayName,
  }) async {
    emit(AuthLoading());
    try {
      final user = await signUpUseCase(
        email: email,
        password: password,
        displayName: displayName,
      );
      emit(AuthAuthenticated(user));
    } catch (e) {
      emit(AuthError(_cleanError(e)));
    }
  }

  Future<String?> sendPasswordReset(String email) async {
    try {
      await resetPasswordUseCase(email);
      return null;
    } catch (e) {
      return _cleanError(e);
    }
  }

  /// Mengaktifkan mode lokal offline saat Firebase belum dikonfigurasi
  /// atau pengguna memilih mencatat secara lokal terlebih dahulu.
  void continueAsLocalGuest() {
    emit(
      AuthAuthenticated(
        const AppUser(
          uid: 'local_guest',
          email: 'mode.lokal@myuang.app',
          displayName: 'Mode Lokal',
          isLocalGuest: true,
        ),
      ),
    );
  }

  Future<void> signOut() async {
    final wasGuest =
        state is AuthAuthenticated && (state as AuthAuthenticated).user.isLocalGuest;
    emit(AuthLoading());
    try {
      await signOutUseCase();
      emit(
        AuthUnauthenticated(
          infoMessage: wasGuest ? null : 'Kamu berhasil keluar dari akun.',
        ),
      );
    } catch (e) {
      emit(AuthError(_cleanError(e)));
    }
  }

  @override
  Future<void> close() {
    _authSub?.cancel();
    return super.close();
  }
}
