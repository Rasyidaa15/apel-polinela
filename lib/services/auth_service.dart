import 'package:firebase_auth/firebase_auth.dart';
import '../core/constants/app_constants.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  /// Check whether an email belongs to the permitted campus domain
  static bool isCampusEmail(String email) {
    final cleanEmail = email.trim().toLowerCase();
    final parts = cleanEmail.split('@');
    if (parts.length != 2) return false;
    final domain = parts[1];
    return domain == AppConstants.allowedEmailDomain.toLowerCase() ||
        domain.endsWith('.${AppConstants.allowedEmailDomain.toLowerCase()}');
  }

  /// Sign up with campus email & password (no email verification)
  Future<UserCredential> signUp({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim();
    if (!isCampusEmail(cleanEmail)) {
      throw FirebaseAuthException(
        code: 'invalid-email-domain',
        message:
            'Hanya email berdomain resmi @${AppConstants.allowedEmailDomain} yang diizinkan untuk registrasi dosen.',
      );
    }

    return await _auth.createUserWithEmailAndPassword(
      email: cleanEmail,
      password: password,
    );
  }

  /// Sign in with email and password
  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) async {
    return await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  /// Send password reset link
  Future<void> sendPasswordResetEmail(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  /// Sign out
  Future<void> signOut() async {
    await _auth.signOut();
  }
}
