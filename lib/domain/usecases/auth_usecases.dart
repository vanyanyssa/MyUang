import '../entities/app_user.dart';
import '../repositories/auth_repository.dart';

/// Use case untuk masuk menggunakan email dan password.
class SignInWithEmail {
  final AuthRepository repository;

  SignInWithEmail(this.repository);

  Future<AppUser> call({required String email, required String password}) {
    return repository.signInWithEmail(email: email, password: password);
  }
}

/// Use case untuk mendaftarkan akun pengguna baru.
class SignUpWithEmail {
  final AuthRepository repository;

  SignUpWithEmail(this.repository);

  Future<AppUser> call({
    required String email,
    required String password,
    String? displayName,
  }) {
    return repository.signUpWithEmail(
      email: email,
      password: password,
      displayName: displayName,
    );
  }
}

/// Use case untuk mengirim email reset password.
class SendPasswordReset {
  final AuthRepository repository;

  SendPasswordReset(this.repository);

  Future<void> call(String email) => repository.sendPasswordResetEmail(email);
}

/// Use case untuk keluar dari sesi pengguna aktif.
class SignOutUser {
  final AuthRepository repository;

  SignOutUser(this.repository);

  Future<void> call() => repository.signOut();
}
