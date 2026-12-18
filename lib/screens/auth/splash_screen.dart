import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../providers/auth_provider.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeIn),
    );

    _scaleAnimation = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutBack),
    );

    _animController.forward();
    _checkNavigation();
  }

  Future<void> _waitForAuthReady(AuthProvider authProvider) async {
    if (!authProvider.isUserLoading) return;

    final completer = Completer<void>();
    void listener() {
      if (!authProvider.isUserLoading && !completer.isCompleted) {
        completer.complete();
      }
    }

    authProvider.addListener(listener);
    try {
      await completer.future.timeout(
        const Duration(seconds: 8),
        onTimeout: () {},
      );
    } finally {
      authProvider.removeListener(listener);
    }
  }

  Future<void> _checkNavigation() async {
    final authProvider = context.read<AuthProvider>();

    await Future.wait([
      Future.delayed(const Duration(milliseconds: 1800)),
      _waitForAuthReady(authProvider),
    ]);

    if (!mounted) return;

    // 1. Not authenticated
    if (!authProvider.isAuthenticated) {
      context.go('/login');
      return;
    }

    // 2. Authenticated in Auth, but users/{uid} document does not exist
    final userModel = authProvider.userModel;
    if (userModel == null) {
      await authProvider.signOut(
        reason:
            'Data profil akun tidak ditemukan di database. Silakan login kembali atau hubungi admin.',
      );
      if (!mounted) return;
      context.go('/login');
      return;
    }

    // 3. User account inactive
    if (!authProvider.isActive) {
      await authProvider.signOut(
        reason: 'Akun Anda dinonaktifkan oleh administrator Polinela.',
      );
      if (!mounted) return;
      context.go('/login');
      return;
    }

    // 4. Role based routing
    if (authProvider.isAdmin) {
      context.go('/admin/home');
      return;
    }

    // 5. Dosen routing
    if (!userModel.isFaceRegistered) {
      if (!userModel.isBiometricConsented) {
        context.go('/biometric-consent');
      } else {
        context.go('/face-register');
      }
    } else {
      context.go('/dosen/home');
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.primary,
      body: Center(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: ScaleTransition(
            scale: _scaleAnimation,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Emblem Icon Box
                Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    color: AppConstants.surface,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.school,
                      size: 56,
                      color: AppConstants.primary,
                    ),
                  ),
                ),
                const SizedBox(height: AppConstants.space24),
                const Text(
                  AppConstants.appName,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: AppConstants.space8),
                Text(
                  AppConstants.campusName,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white.withValues(alpha: 0.92),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: AppConstants.space4),
                const Text(
                  'Sistem Presensi Apel Pagi Dosen',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppConstants.accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppConstants.space40),
                const SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
