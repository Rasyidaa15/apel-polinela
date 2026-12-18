import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:apel_polinela/core/constants/app_constants.dart';
import 'package:apel_polinela/core/routes/app_routes.dart';
import 'package:apel_polinela/core/utils/attendance_utils.dart';
import 'package:apel_polinela/core/utils/location_utils.dart';
import 'package:apel_polinela/models/apel_sesi_model.dart';
import 'package:apel_polinela/models/user_model.dart';
import 'package:apel_polinela/services/auth_service.dart';
import 'package:apel_polinela/services/device_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('AppConstants allowed email domain validation test', () {
    expect(AuthService.isCampusEmail('dosen@polinela.ac.id'), isTrue);
    expect(AuthService.isCampusEmail('budi.santoso@polinela.ac.id'), isTrue);
    expect(AuthService.isCampusEmail('Dosen@POLINELA.AC.ID '), isTrue);
    expect(AuthService.isCampusEmail('sub@ti.polinela.ac.id'), isTrue);
    expect(AuthService.isCampusEmail('user@gmail.com'), isFalse);
    expect(AuthService.isCampusEmail('user@yahoo.co.id'), isFalse);
    expect(AuthService.isCampusEmail('user@fakepolinela.ac.id'), isFalse);
    expect(AuthService.isCampusEmail('invalid-email'), isFalse);
  });

  test('AppConstants role, status, and Aurora theme palette test', () {
    expect(AppConstants.roleDosen, equals('dosen'));
    expect(AppConstants.roleAdmin, equals('admin'));
    expect(AppConstants.statusAktif, equals('aktif'));
    expect(AppConstants.statusNonaktif, equals('nonaktif'));

    // Aurora palette checks
    expect(AppConstants.primary, equals(const Color(0xFF5B5BD6)));
    expect(AppConstants.primaryDark, equals(const Color(0xFF3B3A9E)));
    expect(AppConstants.primaryLight, equals(const Color(0xFFEDEEFF)));
    expect(AppConstants.accent, equals(const Color(0xFFFFB547)));
    expect(AppConstants.background, equals(const Color(0xFFF6F7FB)));
    expect(AppConstants.surface, equals(const Color(0xFFFFFFFF)));
    expect(AppConstants.textDark, equals(const Color(0xFF1B1B3A)));
    expect(AppConstants.textMuted, equals(const Color(0xFF6B6F8D)));
    expect(AppConstants.textLight, equals(const Color(0xFFA0A4BE)));
    expect(AppConstants.border, equals(const Color(0xFFE5E7F2)));

    // Distinct status colors
    expect(AppConstants.statusHadirColor, equals(const Color(0xFF16A34A)));
    expect(AppConstants.statusTerlambatColor, equals(const Color(0xFFF59E0B)));
    expect(AppConstants.statusIzinColor, equals(const Color(0xFF0EA5E9)));
    expect(AppConstants.statusAlphaColor, equals(const Color(0xFFEF4444)));
  });

  test('AttendanceUtils session state and status derivation test', () {
    final buka = DateTime(2026, 11, 25, 6, 30);
    final batas = DateTime(2026, 11, 25, 7, 15);
    final tutup = DateTime(2026, 11, 25, 8, 0);

    final session = ApelSesiModel(
      id: 'sesi_1',
      tanggal: Timestamp.fromDate(DateTime(2026, 11, 25)),
      jamBuka: Timestamp.fromDate(buka),
      batasTepatWaktu: Timestamp.fromDate(batas),
      jamTutup: Timestamp.fromDate(tutup),
      namaLokasi: 'Lapangan Utama',
      latitude: AppConstants.defaultCampusLat,
      longitude: AppConstants.defaultCampusLng,
      radiusMeter: 100.0,
      dibuatOleh: 'admin_1',
      createdAt: Timestamp.fromDate(DateTime(2026, 11, 24)),
    );

    expect(
      AttendanceUtils.getSessionState(session, DateTime(2026, 11, 25, 6, 15)),
      equals(AppConstants.sesiBelumBuka),
    );
    expect(
      AttendanceUtils.getSessionState(session, DateTime(2026, 11, 25, 7, 0)),
      equals(AppConstants.sesiBuka),
    );
    expect(
      AttendanceUtils.getSessionState(session, DateTime(2026, 11, 25, 7, 30)),
      equals(AppConstants.sesiTerlambat),
    );
    expect(
      AttendanceUtils.getSessionState(session, DateTime(2026, 11, 25, 8, 15)),
      equals(AppConstants.sesiTutup),
    );

    expect(
      AttendanceUtils.deriveAttendanceStatus(
        waktuAbsen: Timestamp.fromDate(DateTime(2026, 11, 25, 7, 10)),
        batasTepatWaktu: Timestamp.fromDate(batas),
      ),
      equals(AppConstants.statusHadir),
    );
    expect(
      AttendanceUtils.deriveAttendanceStatus(
        waktuAbsen: Timestamp.fromDate(DateTime(2026, 11, 25, 7, 20)),
        batasTepatWaktu: Timestamp.fromDate(batas),
      ),
      equals(AppConstants.statusTerlambat),
    );
  });

  test('LocationUtils distance and radius check test', () {
    final samePoint = LocationUtils.calculateDistanceMeters(
      AppConstants.defaultCampusLat,
      AppConstants.defaultCampusLng,
      AppConstants.defaultCampusLat,
      AppConstants.defaultCampusLng,
    );
    expect(samePoint, closeTo(0.0, 0.01));

    expect(
      LocationUtils.isWithinRadius(
        userLat: AppConstants.defaultCampusLat,
        userLng: AppConstants.defaultCampusLng,
        sessionLat: AppConstants.defaultCampusLat,
        sessionLng: AppConstants.defaultCampusLng,
        radiusMeter: 100.0,
      ),
      isTrue,
    );
  });

  test('AppConstants biometric defaults check', () {
    expect(AppConstants.enforceUniqueFacePerDevice, isFalse);
    expect(AppConstants.faceIdSimilarityThreshold, greaterThanOrEqualTo(0.75));
  });

  test('AppRoutes.resolveRedirect covers dosen baru, terdaftar, reset, and admin without loops', () {
    final now = Timestamp.fromDate(DateTime(2026, 12, 16));

    final dosenBaru = UserModel(
      uid: 'u1',
      nama: 'Dosen Baru',
      nidnNip: '19900101',
      email: 'baru@polinela.ac.id',
      role: AppConstants.roleDosen,
      jurusan: 'Teknologi Informasi',
      statusAkun: AppConstants.statusAktif,
      createdAt: now,
    );

    final dosenConsented = dosenBaru.copyWith(consentBiometrikAt: now);
    final dosenTerdaftar = dosenConsented.copyWith(
      faceId: 'FID-ABC123',
      faceRegisteredAt: now,
      deviceId: 'DEV-123',
    );
    final dosenReset = UserModel(
      uid: 'u1',
      nama: 'Dosen Reset',
      nidnNip: '19900101',
      email: 'reset@polinela.ac.id',
      role: AppConstants.roleDosen,
      jurusan: 'Teknologi Informasi',
      statusAkun: AppConstants.statusAktif,
      consentBiometrikAt: now,
      createdAt: now,
    );
    final admin = UserModel(
      uid: 'a1',
      nama: 'Admin',
      nidnNip: '19800101',
      email: 'admin@polinela.ac.id',
      role: AppConstants.roleAdmin,
      jurusan: 'Teknologi Informasi',
      statusAkun: AppConstants.statusAktif,
      createdAt: now,
    );

    // 1. Dosen baru
    expect(
      AppRoutes.resolveRedirect(
        currentPath: '/login',
        isAuthenticated: true,
        isUserLoading: false,
        user: dosenBaru,
      ),
      equals('/biometric-consent'),
    );
    expect(
      AppRoutes.resolveRedirect(
        currentPath: '/biometric-consent',
        isAuthenticated: true,
        isUserLoading: false,
        user: dosenBaru,
      ),
      isNull,
    );
    expect(
      AppRoutes.resolveRedirect(
        currentPath: '/dosen/home',
        isAuthenticated: true,
        isUserLoading: false,
        user: dosenConsented,
      ),
      equals('/face-register'),
    );
    expect(
      AppRoutes.resolveRedirect(
        currentPath: '/face-register',
        isAuthenticated: true,
        isUserLoading: false,
        user: dosenConsented,
      ),
      isNull,
    );

    // 2. Dosen sudah punya wajah
    expect(
      AppRoutes.resolveRedirect(
        currentPath: '/login',
        isAuthenticated: true,
        isUserLoading: false,
        user: dosenTerdaftar,
      ),
      equals('/dosen/home'),
    );
    expect(
      AppRoutes.resolveRedirect(
        currentPath: '/dosen/home',
        isAuthenticated: true,
        isUserLoading: false,
        user: dosenTerdaftar,
      ),
      isNull,
    );
    expect(
      AppRoutes.resolveRedirect(
        currentPath: '/admin/home',
        isAuthenticated: true,
        isUserLoading: false,
        user: dosenTerdaftar,
      ),
      equals('/dosen/home'),
    );

    // 3. Dosen habis direset saat berada di beranda / scan-absen
    expect(
      AppRoutes.resolveRedirect(
        currentPath: '/dosen/home',
        isAuthenticated: true,
        isUserLoading: false,
        user: dosenReset,
      ),
      equals('/face-register'),
    );
    expect(
      AppRoutes.resolveRedirect(
        currentPath: '/dosen/scan-absen',
        isAuthenticated: true,
        isUserLoading: false,
        user: dosenReset,
      ),
      equals('/face-register'),
    );
    expect(
      AppRoutes.resolveRedirect(
        currentPath: '/face-register',
        isAuthenticated: true,
        isUserLoading: false,
        user: dosenReset,
      ),
      isNull,
    );

    // 4. Admin
    expect(
      AppRoutes.resolveRedirect(
        currentPath: '/login',
        isAuthenticated: true,
        isUserLoading: false,
        user: admin,
      ),
      equals('/admin/home'),
    );
    expect(
      AppRoutes.resolveRedirect(
        currentPath: '/dosen/home',
        isAuthenticated: true,
        isUserLoading: false,
        user: admin,
      ),
      equals('/admin/home'),
    );
    expect(
      AppRoutes.resolveRedirect(
        currentPath: '/admin/home',
        isAuthenticated: true,
        isUserLoading: false,
        user: admin,
      ),
      isNull,
    );
  });

  test('DeviceService generates persistent installation ID and matches current or empty device_id', () async {
    SharedPreferences.setMockInitialValues({});
    final service = DeviceService();
    final id1 = await service.getDeviceId();
    final id2 = await service.getDeviceId();

    expect(id1, startsWith('DEV-'));
    expect(id2, equals(id1));
    expect(await service.matchesRegisteredDevice(id1), isTrue);
    expect(await service.matchesRegisteredDevice(null), isTrue);
    expect(await service.matchesRegisteredDevice(''), isTrue);
    expect(await service.matchesRegisteredDevice('DEV-OTHER-PHONE'), isFalse);
  });
}
