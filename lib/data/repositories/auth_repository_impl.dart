import '../../domain/entities/app_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/firebase_auth_data_source.dart';

/// Implementasi [AuthRepository] menggunakan [FirebaseAuthDataSource].
class AuthRepositoryImpl implements AuthRepository {
  final FirebaseAuthDataSource remoteDataSource;

  AuthRepositoryImpl({required this.remoteDataSource});

  @override
  Stream<AppUser?> authStateChanges() => remoteDataSource.authStateChanges();

  @override
  AppUser? get currentUser => remoteDataSource.currentUser;

  @override
  Future<AppUser> signInWithEmail({
    required String email,
    required String password,
  }) =>
      remoteDataSource.signInWithEmail(email: email, password: password);

  @override
  Future<AppUser> signUpWithEmail({
    required String email,
    required String password,
    String? displayName,
  }) =>
      remoteDataSource.signUpWithEmail(
        email: email,
        password: password,
        displayName: displayName,
      );

  @override
  Future<void> sendPasswordResetEmail(String email) =>
      remoteDataSource.sendPasswordResetEmail(email);

  @override
  Future<void> signOut() => remoteDataSource.signOut();
}
