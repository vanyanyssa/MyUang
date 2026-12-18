/// Entity pengguna terautentikasi pada aplikasi MyUang.
class AppUser {
  final String uid;
  final String email;
  final String? displayName;
  final bool isLocalGuest;

  const AppUser({
    required this.uid,
    required this.email,
    this.displayName,
    this.isLocalGuest = false,
  });

  String get effectiveName {
    if (displayName != null && displayName!.trim().isNotEmpty) {
      return displayName!.trim();
    }
    if (email.contains('@')) {
      return email.split('@').first;
    }
    return 'Pengguna MyUang';
  }
}
