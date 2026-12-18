import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Application constants for Apel Polinela
class AppConstants {
  // Application details
  static const String appName = 'Apel Polinela';
  static const String campusName = 'Politeknik Negeri Lampung';
  static const String appTagline = 'Presensi Apel Pagi Dosen Berbasis Wajah & GPS';

  /// Allowed campus email domain for registration
  /// Only emails ending in @polinela.ac.id are accepted
  static const String allowedEmailDomain = 'polinela.ac.id';

  // User roles
  static const String roleDosen = 'dosen';
  static const String roleAdmin = 'admin';

  // Account status
  static const String statusAktif = 'aktif';
  static const String statusNonaktif = 'nonaktif';

  // Attendance status values
  static const String statusHadir = 'hadir';
  static const String statusTerlambat = 'terlambat';
  static const String statusAlpha = 'alpha';

  // Leave types
  static const String leaveTypeIzin = 'izin';
  static const String leaveTypeSakit = 'sakit';
  static const String leaveTypeDinasLuar = 'dinas_luar';

  // Leave approval status
  static const String izinMenunggu = 'menunggu';
  static const String izinDisetujui = 'disetujui';
  static const String izinDitolak = 'ditolak';

  // Attendance method
  static const String metodeWajah = 'wajah';
  static const String metodeManual = 'manual';

  // Face identity & biometric configuration
  /// If true, rejects face registration when the detected face already belongs
  /// to another account on this device. Keep false for multi-account testing on one device.
  static const bool enforceUniqueFacePerDevice = false;

  /// Cosine similarity threshold for FaceNet matching (package default 0.82, recommended >= 0.75).
  static const double faceIdSimilarityThreshold = 0.78;

  /// In debug builds only, allows skipping GPS radius and Mock GPS checks during testing.
  /// Automatically false in release builds.
  static const bool debugSkipLocationRadius = kDebugMode;

  // Sesi status (derived at runtime)
  static const String sesiBelumBuka = 'belum_buka';
  static const String sesiBuka = 'buka';
  static const String sesiTerlambat = 'terlambat';
  static const String sesiTutup = 'tutup';

  // Default campus location (Politeknik Negeri Lampung Plaza / Lapangan Upacara)
  static const double defaultCampusLat = -5.358249;
  static const double defaultCampusLng = 105.244383;
  static const double defaultRadiusMeters = 100.0;
  static const String defaultSessionLocationName = 'Lapangan Apel Gedung Utama Polinela';

  // Pre-seeded list of academic departments (Jurusan) at Polinela
  static const List<String> listJurusan = [
    'Teknologi Informasi',
    'Budidaya Tanaman Perkebunan',
    'Budidaya Tanaman Pangan',
    'Teknologi Pertanian',
    'Peternakan',
    'Ekonomi dan Bisnis',
  ];

  // Colors (palet "Aurora": indigo modern + aksen amber hangat)
  static const Color primary = Color(0xFF5B5BD6);
  static const Color primaryDark = Color(0xFF3B3A9E);
  static const Color primaryLight = Color(0xFFEDEEFF);
  static const Color accent = Color(0xFFFFB547);
  static const Color background = Color(0xFFF6F7FB);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color textDark = Color(0xFF1B1B3A);
  static const Color textMuted = Color(0xFF6B6F8D);
  static const Color textLight = Color(0xFFA0A4BE);
  static const Color border = Color(0xFFE5E7F2);

  // Neutral / Soft Surface Tints
  static const Color softSurface = Color(0xFFF8F9FD);
  static const Color softChipBg = Color(0xFFF1F2FA);
  static const Color accentSoftBg = Color(0xFFFFF3DC);
  static const Color accentText = Color(0xFF7A4E00);

  // Status colors (tetap berbeda satu sama lain)
  static const Color statusHadirColor = Color(0xFF16A34A);
  static const Color statusTerlambatColor = Color(0xFFF59E0B);
  static const Color statusIzinColor = Color(0xFF0EA5E9);
  static const Color statusAlphaColor = Color(0xFFEF4444);

  // Status badge / banner tints & AA-compliant text colors
  static const Color statusHadirBg = Color(0xFFDCFCE7);
  static const Color statusHadirText = Color(0xFF15803D);
  static const Color statusTerlambatBg = Color(0xFFFEF3C7);
  static const Color statusTerlambatText = Color(0xFFB45309);
  static const Color statusTerlambatBorder = Color(0xFFFDE68A);
  static const Color statusIzinBg = Color(0xFFE0F2FE);
  static const Color statusIzinText = Color(0xFF0369A1);
  static const Color statusSakitBg = Color(0xFFEDEEFF);
  static const Color statusSakitText = Color(0xFF3B3A9E);
  static const Color statusDinasBg = Color(0xFFCFFAFE);
  static const Color statusDinasText = Color(0xFF0E7490);
  static const Color statusAlphaBg = Color(0xFFFEE2E2);
  static const Color statusAlphaText = Color(0xFFB91C1C);
  static const Color statusAlphaBorder = Color(0xFFFCA5A5);

  // Shared Gradients & Shadows
  static const LinearGradient headerGradient = LinearGradient(
    colors: [primaryDark, primary],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: textDark.withValues(alpha: 0.05),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ];

  // Layout spacing
  static const double space4 = 4.0;
  static const double space8 = 8.0;
  static const double space10 = 10.0;
  static const double space12 = 12.0;
  static const double space14 = 14.0;
  static const double space16 = 16.0;
  static const double space20 = 20.0;
  static const double space24 = 24.0;
  static const double space28 = 28.0;
  static const double space32 = 32.0;
  static const double space40 = 40.0;

  // Border radius
  static const double radius8 = 8.0;
  static const double radius12 = 12.0;
  static const double radius14 = 14.0;
  static const double radius16 = 16.0;
  static const double radius24 = 24.0;
}
