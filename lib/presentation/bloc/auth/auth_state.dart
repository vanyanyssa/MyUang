import '../../../domain/entities/app_user.dart';

abstract class AuthState {}

class AuthInitial extends AuthState {}

class AuthLoading extends AuthState {}

class AuthAuthenticated extends AuthState {
  final AppUser user;

  AuthAuthenticated(this.user);
}

class AuthUnauthenticated extends AuthState {
  final String? infoMessage;

  AuthUnauthenticated({this.infoMessage});
}

class AuthError extends AuthState {
  final String message;

  AuthError(this.message);
}
