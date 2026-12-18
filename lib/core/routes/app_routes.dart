import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../models/apel_sesi_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../screens/auth/splash_screen.dart';
import '../../screens/auth/login_screen.dart';
import '../../screens/auth/register_screen.dart';
import '../../screens/wajah/biometric_consent_screen.dart';
import '../../screens/wajah/face_register_screen.dart';
import '../../screens/wajah/face_success_screen.dart';
import '../../screens/wajah/scan_absen_screen.dart';
import '../../screens/dosen/dosen_main_shell.dart';
import '../../screens/dosen/absen_success_screen.dart';
import '../../screens/dosen/absen_failed_screen.dart';
import '../../screens/dosen/riwayat_screen.dart';
import '../../screens/dosen/rekap_bulanan_screen.dart';
import '../../screens/dosen/rekap_tahunan_screen.dart';
import '../../screens/dosen/pengajuan_izin_screen.dart';
import '../../screens/dosen/dosen_profil_screen.dart';
import '../../screens/common_placeholder_screen.dart';
import '../../screens/admin/admin_home_screen.dart';
import '../../screens/admin/sesi_list_screen.dart';
import '../../screens/admin/sesi_form_screen.dart';
import '../../screens/admin/monitoring_screen.dart';
import '../../screens/admin/izin_admin_screen.dart';
import '../../screens/admin/dosen_admin_screen.dart';
import '../../screens/admin/absen_manual_screen.dart';
import '../../screens/admin/rekap_admin_screen.dart';

class AppRoutes {
  AppRoutes._();

  static String? resolveRedirect({
    required String currentPath,
    required bool isAuthenticated,
    required bool isUserLoading,
    required UserModel? user,
  }) {
    final isAuthScreen = currentPath == '/login' ||
        currentPath == '/register' ||
        currentPath == '/splash';

    // 1. Unauthenticated users (or registration in progress)
    if (!isAuthenticated) {
      return isAuthScreen ? null : '/login';
    }

    // 2. Wait for auth initialization & Firestore user document to finish loading
    if (isUserLoading) {
      return currentPath == '/splash' ? null : '/splash';
    }

    // 3. Authenticated in Auth, but users/{uid} document does not exist
    if (user == null) {
      return currentPath == '/login' ? null : '/login';
    }

    // 4. Authenticated user trying to access auth screens
    if (isAuthScreen) {
      if (user.isAdmin) {
        return '/admin/home';
      }
      if (!user.isFaceRegistered) {
        if (!user.isBiometricConsented) {
          return '/biometric-consent';
        }
        return '/face-register';
      }
      return '/dosen/home';
    }

    // 5. Role-based protection: Dosen cannot access admin paths
    if (currentPath.startsWith('/admin') && !user.isAdmin) {
      if (!user.isFaceRegistered && user.isActive) {
        return user.isBiometricConsented ? '/face-register' : '/biometric-consent';
      }
      return '/dosen/home';
    }

    // 6. Role-based protection: Admin cannot access dosen pages
    if (currentPath.startsWith('/dosen') && user.isAdmin) {
      return '/admin/home';
    }

    // 7. Active dosen without registered face (e.g. after admin reset) cannot stay on /dosen/*
    if (currentPath.startsWith('/dosen') &&
        !user.isAdmin &&
        user.isActive &&
        !user.isFaceRegistered) {
      return user.isBiometricConsented ? '/face-register' : '/biometric-consent';
    }

    return null;
  }

  static GoRouter createRouter(AuthProvider authProvider) {
    return GoRouter(
      initialLocation: '/splash',
      refreshListenable: authProvider,
      redirect: (BuildContext context, GoRouterState state) {
        return resolveRedirect(
          currentPath: state.uri.path,
          isAuthenticated: authProvider.isAuthenticated,
          isUserLoading: authProvider.isUserLoading,
          user: authProvider.userModel,
        );
      },
      routes: [
        // Screen 01: Splash
        GoRoute(
          path: '/splash',
          builder: (context, state) => const SplashScreen(),
        ),

        // Screen 02: Login
        GoRoute(
          path: '/login',
          builder: (context, state) => const LoginScreen(),
        ),

        // Screen 03: Register
        GoRoute(
          path: '/register',
          builder: (context, state) => const RegisterScreen(),
        ),

        // Screen 04: Biometric Consent
        GoRoute(
          path: '/biometric-consent',
          builder: (context, state) => const BiometricConsentScreen(),
        ),

        // Screen 05: Face Registration
        GoRoute(
          path: '/face-register',
          builder: (context, state) => const FaceRegisterScreen(),
        ),

        // Screen 06: Face Registration Success
        GoRoute(
          path: '/face-success',
          builder: (context, state) => FaceSuccessScreen(
            details: state.extra as Map<String, dynamic>?,
          ),
        ),

        // Screen 07-10: Dosen Home & Shell
        GoRoute(
          path: '/dosen/home',
          builder: (context, state) => const DosenMainShell(),
        ),

        // Screen 11: Scan Absen
        GoRoute(
          path: '/dosen/scan-absen',
          builder: (context, state) {
            final session = state.extra as ApelSesiModel?;
            if (session == null) {
              return const CommonPlaceholderScreen(
                title: 'Sesi Tidak Ditemukan',
                phaseDescription: 'Data sesi apel tidak tersedia.',
              );
            }
            return ScanAbsenScreen(session: session);
          },
        ),

        // Screen 12: Absen Success
        GoRoute(
          path: '/dosen/absen-success',
          builder: (context, state) => AbsenSuccessScreen(
            data: state.extra as Map<String, dynamic>?,
          ),
        ),

        // Screen 13: Absen Failed
        GoRoute(
          path: '/dosen/absen-failed',
          builder: (context, state) => AbsenFailedScreen(
            data: state.extra as Map<String, dynamic>?,
          ),
        ),

        // Screen 14: Riwayat
        GoRoute(
          path: '/dosen/riwayat',
          builder: (context, state) => const RiwayatScreen(),
        ),

        // Screen 15: Rekap Bulanan
        GoRoute(
          path: '/dosen/rekap-bulanan',
          builder: (context, state) => const RekapBulananScreen(),
        ),

        // Screen 16: Rekap Tahunan
        GoRoute(
          path: '/dosen/rekap-tahunan',
          builder: (context, state) => const RekapTahunanScreen(),
        ),

        // Screen 17: Pengajuan Izin
        GoRoute(
          path: '/dosen/izin',
          builder: (context, state) => const PengajuanIzinScreen(),
        ),

        // Screen 18: Profil Dosen
        GoRoute(
          path: '/dosen/profil',
          builder: (context, state) => const DosenProfilScreen(),
        ),

        // Admin Routes
        GoRoute(
          path: '/admin/home',
          builder: (context, state) => const AdminHomeScreen(),
        ),
        GoRoute(
          path: '/admin/sesi',
          builder: (context, state) => const SesiListScreen(),
        ),
        GoRoute(
          path: '/admin/sesi/form',
          builder: (context, state) =>
              SesiFormScreen(existing: state.extra as ApelSesiModel?),
        ),
        GoRoute(
          path: '/admin/monitoring',
          builder: (context, state) => const MonitoringScreen(),
        ),
        GoRoute(
          path: '/admin/izin',
          builder: (context, state) => const IzinAdminScreen(),
        ),
        GoRoute(
          path: '/admin/dosen',
          builder: (context, state) => const DosenAdminScreen(),
        ),
        GoRoute(
          path: '/admin/absen-manual',
          builder: (context, state) =>
              AbsenManualScreen(preselectedUserId: state.extra as String?),
        ),
        GoRoute(
          path: '/admin/rekap',
          builder: (context, state) => const RekapAdminScreen(),
        ),
      ],
    );
  }
}
