import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../core/constants/app_constants.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/user_service.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();
  final UserService _userService = UserService();

  User? _firebaseUser;
  UserModel? _userModel;
  StreamSubscription<UserModel?>? _userSub;
  StreamSubscription<User?>? _authSub;

  bool _isLoading = false;
  bool _isRegistering = false;
  bool _isAuthInitialized = false;
  bool _isUserLoaded = false;
  String? _errorMessage;

  User? get firebaseUser => _firebaseUser;
  UserModel? get userModel => _userModel;
  bool get isLoading => _isLoading;
  bool get isRegistering => _isRegistering;
  bool get isAuthInitialized => _isAuthInitialized;
  bool get isUserLoaded => _isUserLoaded;
  String? get errorMessage => _errorMessage;

  /// True only when an authenticated user exists and no registration rollback/cleanup is in flight
  bool get isAuthenticated => !_isRegistering && _firebaseUser != null;

  /// True while waiting for Firebase Auth initial state or initial Firestore user document
  bool get isUserLoading =>
      !_isAuthInitialized || (!_isRegistering && _firebaseUser != null && !_isUserLoaded);

  bool get isDosen => _userModel?.isDosen ?? false;
  bool get isAdmin => _userModel?.isAdmin ?? false;
  bool get isActive => _userModel?.isActive ?? true;
  bool get isBiometricConsented => _userModel?.isBiometricConsented ?? false;
  bool get isFaceRegistered => _userModel?.isFaceRegistered ?? false;

  AuthProvider() {
    _initAuthListener();
  }

  void _initAuthListener() {
    _authSub = _authService.authStateChanges.listen(
      (user) {
        _isAuthInitialized = true;

        // Ignore auth state changes while signUp handles Firestore doc creation & auto sign-out
        if (_isRegistering) {
          return;
        }

        _firebaseUser = user;
        if (user != null) {
          if (_userModel == null || _userModel!.uid != user.uid) {
            _isUserLoaded = false;
          }
          notifyListeners();
          _subscribeToUserData(user.uid);
        } else {
          _userSub?.cancel();
          _userModel = null;
          _isUserLoaded = true;
          notifyListeners();
        }
      },
      onError: (_) {
        _isAuthInitialized = true;
        _isUserLoaded = true;
        notifyListeners();
      },
    );
  }

  void _subscribeToUserData(String uid) {
    _userSub?.cancel();
    _userSub = _userService.streamUser(uid).listen(
      (model) {
        if (_isRegistering) return;

        _userModel = model;
        _isUserLoaded = true;

        if (model == null) {
          signOut(
            reason:
                'Data profil akun tidak ditemukan di database. Silakan login ulang atau hubungi administrator.',
          );
          return;
        }

        // Auto sign-out if account was marked nonaktif by an admin
        if (model.statusAkun == AppConstants.statusNonaktif) {
          signOut(
            reason:
                'Akun Anda dinonaktifkan oleh Administrator. Hubungi admin kampus.',
          );
          return;
        }

        notifyListeners();
      },
      onError: (_) {
        _isUserLoaded = true;
        notifyListeners();
      },
    );
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  /// Sign In with campus email & password
  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final credential = await _authService.signIn(
        email: email,
        password: password,
      );

      final user = credential.user;
      if (user == null) {
        await _authService.signOut();
        _firebaseUser = null;
        _userModel = null;
        _isUserLoaded = true;
        _isLoading = false;
        _errorMessage = 'Gagal memperoleh informasi akun autentikasi.';
        notifyListeners();
        return false;
      }

      // Fetch user document from Firestore to verify profile existence and status
      final doc = await _userService.getUser(user.uid);
      if (doc == null) {
        await _authService.signOut();
        _firebaseUser = null;
        _userModel = null;
        _isUserLoaded = true;
        _isLoading = false;
        _errorMessage =
            'Data profil akun tidak ditemukan di database. Silakan daftar ulang atau hubungi administrator kampus.';
        notifyListeners();
        return false;
      }

      if (doc.statusAkun == AppConstants.statusNonaktif) {
        await _authService.signOut();
        _firebaseUser = null;
        _userModel = null;
        _isUserLoaded = true;
        _isLoading = false;
        _errorMessage =
            'Akun Anda berstatus nonaktif. Silakan hubungi admin kampus Polinela.';
        notifyListeners();
        return false;
      }

      _firebaseUser = user;
      _userModel = doc;
      _isUserLoaded = true;
      _isLoading = false;
      notifyListeners();
      return true;
    } on FirebaseAuthException catch (e) {
      _isLoading = false;
      _errorMessage = _getAuthErrorMessage(e.code, e.message);
      notifyListeners();
      return false;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Terjadi kesalahan saat masuk: ${e.toString()}';
      notifyListeners();
      return false;
    }
  }

  /// Sign Up Lecturer with full profile details.
  /// Automatically rolls back the Auth account if writing users/{uid} fails,
  /// and automatically signs out upon success so user logs in cleanly.
  Future<bool> signUp({
    required String nama,
    required String nidnNip,
    required String jurusan,
    required String email,
    required String password,
  }) async {
    _isRegistering = true;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    User? createdUser;

    try {
      final credential = await _authService.signUp(
        email: email,
        password: password,
      );

      createdUser = credential.user;
      if (createdUser == null) {
        throw Exception('Gagal membuat akun autentikasi.');
      }

      final newUser = UserModel(
        uid: createdUser.uid,
        nama: nama.trim(),
        nidnNip: nidnNip.trim(),
        email: email.trim().toLowerCase(),
        role: AppConstants.roleDosen,
        jurusan: jurusan,
        statusAkun: AppConstants.statusAktif,
        createdAt: Timestamp.now(),
      );

      try {
        await _userService.createUser(newUser);
      } catch (_) {
        // Prevent orphan Firebase Auth account if Firestore profile write fails
        try {
          await createdUser.delete();
        } catch (_) {
          await _authService.signOut();
        }
        rethrow;
      }

      // Sign out immediately after registration so user logs in via /login
      await _authService.signOut();
      _firebaseUser = null;
      _userModel = null;
      _isUserLoaded = true;
      _isRegistering = false;
      _isLoading = false;
      notifyListeners();
      return true;
    } on FirebaseAuthException catch (e) {
      _isRegistering = false;
      _isLoading = false;
      _firebaseUser = _authService.currentUser;
      if (_firebaseUser == null) {
        _userModel = null;
        _isUserLoaded = true;
      }
      _errorMessage = _getAuthErrorMessage(e.code, e.message);
      notifyListeners();
      return false;
    } on FirebaseException catch (e) {
      _isRegistering = false;
      _isLoading = false;
      _firebaseUser = _authService.currentUser;
      if (_firebaseUser == null) {
        _userModel = null;
        _isUserLoaded = true;
      }
      if (e.code == 'permission-denied') {
        _errorMessage =
            'Gagal menyimpan profil dosen (akses Firestore ditolak). Pembuatan akun telah dibatalkan, silakan coba lagi atau hubungi admin.';
      } else {
        _errorMessage =
            'Gagal menyimpan data profil (${e.code}): ${e.message ?? 'Terjadi kesalahan server.'}';
      }
      notifyListeners();
      return false;
    } catch (e) {
      _isRegistering = false;
      _isLoading = false;
      _firebaseUser = _authService.currentUser;
      if (_firebaseUser == null) {
        _userModel = null;
        _isUserLoaded = true;
      }
      _errorMessage = 'Gagal mendaftar: ${e.toString()}';
      notifyListeners();
      return false;
    }
  }

  /// Send password reset link
  Future<bool> sendPasswordReset(String email) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _authService.sendPasswordResetEmail(email);
      _isLoading = false;
      notifyListeners();
      return true;
    } on FirebaseAuthException catch (e) {
      _isLoading = false;
      _errorMessage = _getAuthErrorMessage(e.code, e.message);
      notifyListeners();
      return false;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Gagal mengirim email reset password: ${e.toString()}';
      notifyListeners();
      return false;
    }
  }

  /// Record Biometric Consent
  Future<void> saveBiometricConsent() async {
    if (_firebaseUser != null) {
      await _userService.saveBiometricConsent(_firebaseUser!.uid);
      if (_userModel != null) {
        _userModel = _userModel!.copyWith(consentBiometrikAt: Timestamp.now());
        notifyListeners();
      }
    }
  }

  /// Save Face Registration Result
  Future<void> saveFaceRegistration({
    required String faceId,
    required String deviceId,
  }) async {
    if (_firebaseUser != null) {
      if (kDebugMode) {
        debugPrint(
          '[FACE] saveFaceRegistration start: uid=${_firebaseUser!.uid}, '
          'newFaceId=$faceId, newDeviceId=$deviceId, '
          'prevFaceId=${_userModel?.faceId}, prevDeviceId=${_userModel?.deviceId}',
        );
      }
      await _userService.saveFaceRegistration(
        uid: _firebaseUser!.uid,
        faceId: faceId,
        deviceId: deviceId,
      );
      if (_userModel != null) {
        _userModel = _userModel!.copyWith(
          faceId: faceId,
          faceRegisteredAt: Timestamp.now(),
          deviceId: deviceId,
        );
        notifyListeners();
      }
      if (kDebugMode) {
        debugPrint(
          '[FACE] saveFaceRegistration done: user.faceId=${_userModel?.faceId}, '
          'user.deviceId=${_userModel?.deviceId}',
        );
      }
    }
  }

  /// Sign out
  Future<void> signOut({String? reason}) async {
    _userSub?.cancel();
    await _authService.signOut();
    _firebaseUser = null;
    _userModel = null;
    _isUserLoaded = true;
    if (reason != null) {
      _errorMessage = reason;
    }
    notifyListeners();
  }

  String _getAuthErrorMessage(String code, [String? rawMessage]) {
    switch (code) {
      case 'user-not-found':
        return 'Akun dengan email ini tidak ditemukan.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email atau password yang Anda masukkan salah.';
      case 'email-already-in-use':
        return 'Email ini sudah terdaftar. Silakan login atau gunakan email lain.';
      case 'invalid-email':
        return 'Format alamat email tidak valid.';
      case 'weak-password':
        return 'Password terlalu lemah. Minimal 6 karakter.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan gagal. Silakan tunggu beberapa saat lagi.';
      case 'user-disabled':
        return 'Akun pengguna ini telah dinonaktifkan.';
      case 'invalid-email-domain':
        return rawMessage ??
            'Hanya email kampus @${AppConstants.allowedEmailDomain} yang diizinkan.';
      default:
        return rawMessage ?? 'Autentikasi gagal. Kode: $code';
    }
  }

  @override
  void dispose() {
    _userSub?.cancel();
    _authSub?.cancel();
    super.dispose();
  }
}
