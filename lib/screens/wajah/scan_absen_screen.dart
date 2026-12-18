import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_face_liveness/flutter_face_liveness.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/location_utils.dart';
import '../../models/apel_sesi_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/absensi_service.dart';
import '../../services/device_service.dart';
import '../../services/face_identity_helper.dart';
import '../../services/location_service.dart';

class ScanAbsenScreen extends StatefulWidget {
  final ApelSesiModel session;

  const ScanAbsenScreen({
    super.key,
    required this.session,
  });

  @override
  State<ScanAbsenScreen> createState() => _ScanAbsenScreenState();
}

class _ScanAbsenScreenState extends State<ScanAbsenScreen> {
  final LocationService _locationService = LocationService();
  final DeviceService _deviceService = DeviceService();
  final AbsensiService _absensiService = AbsensiService();

  bool _isPreValidating = true;
  double? _verifiedLat;
  double? _verifiedLng;
  double? _verifiedDistance;

  bool _isSubmitting = false;

  // Debug diagnostic snapshot (populated only in kDebugMode)
  String? _debugDeviceId;
  FaceLocalGallerySnapshot? _debugGallery;

  @override
  void initState() {
    super.initState();
    _runPreScanValidation();
  }

  /// Strict pre-validation: GPS active, no mock location, within session radius
  Future<void> _runPreScanValidation() async {
    if (mounted) {
      setState(() {
        _isPreValidating = true;
      });
    }

    // 1. Camera permission
    final cameraStatus = await Permission.camera.status;
    if (!mounted) return;
    if (!cameraStatus.isGranted) {
      final req = await Permission.camera.request();
      if (!mounted) return;
      if (!req.isGranted) {
        _failScan(
          'Izin Kamera Ditolak',
          'Akses kamera depan diperlukan untuk verifikasi wajah liveness.',
        );
        return;
      }
    }

    // 2. Location & GPS Service (bypassed when AppConstants.debugSkipLocationRadius is true)
    late double verifiedLat;
    late double verifiedLng;
    late double distance;

    if (AppConstants.debugSkipLocationRadius) {
      final locationResult = await _locationService.getCurrentPositionSafely();
      if (!mounted) return;
      if (locationResult.isSuccess && locationResult.position != null) {
        final pos = locationResult.position!;
        verifiedLat = pos.latitude;
        verifiedLng = pos.longitude;
        distance = LocationUtils.calculateDistanceMeters(
          pos.latitude,
          pos.longitude,
          widget.session.latitude,
          widget.session.longitude,
        );
      } else {
        verifiedLat = widget.session.latitude;
        verifiedLng = widget.session.longitude;
        distance = 0.0;
      }
    } else {
      final locationResult = await _locationService.getCurrentPositionSafely();
      if (!mounted) return;
      if (!locationResult.isSuccess || locationResult.position == null) {
        _failScan(
          'Layanan GPS Belum Siap',
          locationResult.errorMessage ?? 'Gagal memperoleh koordinat GPS yang akurat.',
        );
        return;
      }

      final pos = locationResult.position!;

      // 3. Mock Location Detection
      if (LocationUtils.isMockLocation(pos)) {
        _failScan(
          'Terdeteksi Lokasi Palsu (Mock GPS)',
          'Sistem mendeteksi penggunaan aplikasi pemalsu lokasi. Matikan Fake GPS untuk melanjutkan presensi.',
        );
        return;
      }

      // 4. Radius Haversine Check
      distance = LocationUtils.calculateDistanceMeters(
        pos.latitude,
        pos.longitude,
        widget.session.latitude,
        widget.session.longitude,
      );

      if (distance > widget.session.radiusMeter) {
        _failScan(
          'Di Luar Radius Area Apel',
          'Anda berada ${LocationUtils.formatDistance(distance)} dari pusat apel (Maksimal: ${widget.session.radiusMeter.toStringAsFixed(0)} meter).',
        );
        return;
      }

      verifiedLat = pos.latitude;
      verifiedLng = pos.longitude;
    }

    // 5. Local Face Gallery Verification (always active to catch H2 before opening camera)
    final user = context.read<AuthProvider>().userModel;
    final currentDeviceId = await _deviceService.getDeviceId();
    final gallery = await FaceIdentityHelper.inspectLocalGallery();
    if (!mounted) return;

    _debugDeviceId = currentDeviceId;
    _debugGallery = gallery;

    if (kDebugMode) {
      debugPrint(
        '[FACE] [Scan] pre-check: user.faceId=${user?.faceId}, '
        'user.deviceId=${user?.deviceId}, currentDeviceId=$currentDeviceId, '
        'registeredFaceIds=${gallery.registeredFaceIds}, '
        'totalEmbeddingCount=${gallery.totalEmbeddingCount}'
        '${gallery.error != null ? ", galleryError=${gallery.error}" : ""}',
      );
    }

    if (user == null) {
      _failScan(
        'Autentikasi Tidak Valid',
        'Sesi login Anda tidak ditemukan. Silakan login ulang.',
        debugInfo: kDebugMode ? _buildDebugInfo(rawReason: 'pre-check user == null') : null,
      );
      return;
    }

    if (!user.isFaceRegistered) {
      _failScan(
        'Wajah Belum Terdaftar',
        'Akun Anda belum memiliki data wajah terdaftar. Silakan selesaikan pendaftaran wajah terlebih dahulu.',
        debugInfo: kDebugMode ? _buildDebugInfo(rawReason: 'pre-check user.faceId empty') : null,
      );
      return;
    }

    if (gallery.error != null) {
      _failScan(
        'Modul Pengenalan Wajah Belum Siap',
        'Gagal memuat modul pengenalan wajah di perangkat. Periksa koneksi internet dan coba lagi.',
        debugInfo: kDebugMode ? _buildDebugInfo(rawReason: 'gallery init error: ${gallery.error}') : null,
      );
      return;
    }

    if (!gallery.containsFaceId(user.faceId)) {
      _failScan(
        'Data Wajah di Perangkat Hilang',
        'Data wajah pada perangkat ini tidak ditemukan. Hubungi admin untuk reset wajah, lalu daftar ulang.',
        debugInfo: kDebugMode
            ? _buildDebugInfo(
                rawReason: 'H2: user.faceId not in local registeredFaceIds',
                currentDeviceId: currentDeviceId,
              )
            : null,
      );
      return;
    }

    // Pre-validation passed!
    setState(() {
      _verifiedLat = verifiedLat;
      _verifiedLng = verifiedLng;
      _verifiedDistance = distance;
      _isPreValidating = false;
    });
  }

  String _buildDebugInfo({
    String? rawReason,
    String? detectedFaceId,
    double? faceMatchScore,
    bool? isFaceIdNew,
    bool? faceAlreadyRegistered,
    String? currentDeviceId,
  }) {
    final user = context.read<AuthProvider>().userModel;
    return [
      if (rawReason != null) 'rawReason: $rawReason',
      'user.faceId: ${user?.faceId ?? "null"}',
      'detectedFaceId: ${detectedFaceId ?? "null"}',
      if (faceMatchScore != null) 'faceMatchScore: ${faceMatchScore.toStringAsFixed(4)}',
      if (isFaceIdNew != null) 'isFaceIdNew: $isFaceIdNew',
      if (faceAlreadyRegistered != null) 'faceAlreadyRegistered: $faceAlreadyRegistered',
      'user.deviceId: ${user?.deviceId ?? "null"}',
      'currentDeviceId: ${currentDeviceId ?? _debugDeviceId ?? "n/a"}',
      'localFaceIds: ${_debugGallery?.registeredFaceIds ?? []}',
      'localEmbeddings: ${_debugGallery?.totalEmbeddingCount ?? 0}',
      if (_debugGallery?.error != null) 'galleryError: ${_debugGallery!.error}',
    ].join('\n');
  }

  void _failScan(String title, String reason, {String? debugInfo}) {
    if (!mounted) return;
    context.pushReplacement(
      '/dosen/absen-failed',
      extra: {
        'title': title,
        'reason': reason,
        'session': widget.session,
        if (kDebugMode && debugInfo != null) 'debugInfo': debugInfo,
      },
    );
  }

  Future<void> _handleFaceVerified(LivenessResult result) async {
    if (_isSubmitting) return;

    final auth = context.read<AuthProvider>();
    final user = auth.userModel;

    if (user == null) {
      _failScan(
        'Autentikasi Tidak Valid',
        'Sesi login Anda tidak ditemukan.',
        debugInfo: kDebugMode ? _buildDebugInfo(rawReason: 'user == null') : null,
      );
      return;
    }

    final currentDeviceId = await _deviceService.getDeviceId();
    if (!mounted) return;

    if (kDebugMode) {
      debugPrint(
        '[FACE] [Scan] onSuccess: detectedFaceId=${result.faceId}, '
        'isFaceIdNew=${result.isFaceIdNew}, '
        'faceAlreadyRegistered=${result.faceAlreadyRegistered}, '
        'faceMatchScore=${result.faceMatchScore}, '
        'user.faceId=${user.faceId}, user.deviceId=${user.deviceId}, '
        'currentDeviceId=$currentDeviceId',
      );
    }

    // 1. Verify face identity matches registered face
    final detectedFaceId = result.faceId;
    if (detectedFaceId == null || detectedFaceId != user.faceId) {
      _failScan(
        'Wajah Tidak Sesuai Akun',
        'Wajah yang terdeteksi tidak cocok dengan data biometrik akun dosen ini. Pastikan Anda menggunakan akun milik Anda sendiri.',
        debugInfo: kDebugMode
            ? _buildDebugInfo(
                rawReason: 'faceId mismatch',
                detectedFaceId: detectedFaceId,
                faceMatchScore: result.faceMatchScore,
                isFaceIdNew: result.isFaceIdNew,
                faceAlreadyRegistered: result.faceAlreadyRegistered,
                currentDeviceId: currentDeviceId,
              )
            : null,
      );
      return;
    }

    // 2. Verify device ID matches registered device (supports both new UUID and legacy Build.ID)
    final deviceMatches =
        await _deviceService.matchesRegisteredDevice(user.deviceId);
    if (!mounted) return;
    if (!deviceMatches) {
      _failScan(
        'Perangkat Tidak Terdaftar',
        'Perangkat ini tidak cocok dengan ponsel yang terdaftar pada akun Anda. Hubungi admin untuk permohonan Reset Wajah & Perangkat.',
        debugInfo: kDebugMode
            ? _buildDebugInfo(
                rawReason: 'deviceId mismatch',
                detectedFaceId: detectedFaceId,
                faceMatchScore: result.faceMatchScore,
                currentDeviceId: currentDeviceId,
              )
            : null,
      );
      return;
    }

    final lat = _verifiedLat;
    final lng = _verifiedLng;
    final distance = _verifiedDistance;
    if (lat == null || lng == null || distance == null) {
      _failScan(
        'Koordinat GPS Belum Tervalidasi',
        'Silakan ulangi pemindaian agar lokasi GPS dapat divalidasi.',
      );
      return;
    }

    // 3. Record attendance in Firestore
    setState(() {
      _isSubmitting = true;
    });

    try {
      await _absensiService.submitFaceAttendance(
        sesiId: widget.session.id,
        userId: user.uid,
        sessionDate: widget.session.tanggal,
        latitude: lat,
        longitude: lng,
        jarakMeter: distance,
        faceMatchScore: result.faceMatchScore,
        deviceId: currentDeviceId,
      );

      // Fetch the created record
      final absensi = await _absensiService.getUserSessionAbsensi(
        widget.session.id,
        user.uid,
      );

      if (!mounted) return;

      context.pushReplacement(
        '/dosen/absen-success',
        extra: {
          'absensi': absensi,
          'session': widget.session,
        },
      );
    } catch (e) {
      _failScan(
        'Pencatatan Presensi Gagal',
        e.toString().replaceAll('Exception: ', ''),
      );
    }
  }

  void _handleFaceFailed(String reason) {
    if (kDebugMode) {
      final user = context.read<AuthProvider>().userModel;
      debugPrint(
        '[FACE] [Scan] onFailed rawReason="$reason", '
        'user.faceId=${user?.faceId}, user.deviceId=${user?.deviceId}, '
        'currentDeviceId=$_debugDeviceId, '
        'registeredFaceIds=${_debugGallery?.registeredFaceIds}, '
        'totalEmbeddingCount=${_debugGallery?.totalEmbeddingCount}',
      );
    }

    String title = 'Verifikasi Liveness Gagal';
    String translated =
        'Verifikasi liveness tidak terpenuhi ($reason). Pastikan pencahayaan terang dan ikuti instruksi kedipan.';
    final lower = reason.toLowerCase();

    if (lower.contains('timeout')) {
      title = 'Waktu Verifikasi Habis';
      translated =
          'Waktu pemindaian habis sebelum gerakan kedipan selesai. Posisikan wajah di oval dan berkediplah saat diminta.';
    } else if (lower.contains('dark') ||
        lower.contains('brightness') ||
        lower.contains('low light')) {
      title = 'Pencahayaan Terlalu Gelap';
      translated =
          'Pencahayaan terlalu gelap. Pindahlah ke tempat dengan cahaya yang lebih terang.';
    } else if (lower.contains('overexposed') || lower.contains('bright')) {
      title = 'Pencahayaan Terlalu Silau';
      translated =
          'Cahaya terlalu terang atau silau. Hindari membelakangi matahari maupun lampu.';
    } else if (lower.contains('blur')) {
      title = 'Gambar Kamera Buram';
      translated =
          'Gambar kamera buram. Bersihkan lensa depan dan tahan ponsel dengan stabil.';
    } else if (lower.contains('not recognized') || lower.contains('not found')) {
      title = 'Wajah Tidak Cocok dengan Akun';
      translated =
          'Wajah tidak cocok dengan data biometrik yang tersimpan pada perangkat ini. Posisikan wajah menghadap lurus ke kamera dengan cahaya cukup.';
    } else if (lower.contains('spoof') ||
        lower.contains('replay') ||
        lower.contains('deepfake')) {
      title = 'Validasi Anti-Spoof Gagal';
      translated =
          'Terdeteksi ketidaksesuaian keaslian wajah (anti-spoof). Pastikan Anda melakukan presensi secara langsung tanpa foto atau layar.';
    } else if (lower.contains('no face')) {
      title = 'Wajah Tidak Terdeteksi';
      translated =
          'Wajah tidak terdeteksi di dalam frame kamera. Posisikan wajah tepat di dalam bingkai oval.';
    }

    _failScan(
      title,
      translated,
      debugInfo: kDebugMode ? _buildDebugInfo(rawReason: reason) : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isPreValidating) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(AppConstants.primary),
              ),
              const SizedBox(height: AppConstants.space20),
              const Text(
                'Memeriksa Lokasi GPS & Perangkat...',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Memvalidasi radius apel (${widget.session.radiusMeter.toStringAsFixed(0)} m)',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text(
          'Pemindaian Wajah Apel',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          // FlutterFaceLiveness Camera View (Verification Only)
          FlutterFaceLiveness(
            actions: const [
              LivenessAction.blink,
            ],
            config: const LivenessConfig(
              enableFaceId: true,
              faceIdMode: FaceIdMode.verificationOnly,
              faceIdSimilarityThreshold:
                  AppConstants.faceIdSimilarityThreshold,
              enableAntiSpoof: true,
              enableVideoReplayDetection: true,
              faceDetectorBackend: FaceDetectorBackend.mlkit,
              themeMode: ThemeMode.dark,
            ),
            onSuccess: _handleFaceVerified,
            onFailed: _handleFaceFailed,
          ),

          // Lighting, Distance & Debug Bypass Badge
          Positioned(
            top: 12,
            left: 16,
            right: 16,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (AppConstants.debugSkipLocationRadius)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppConstants.statusTerlambatColor
                          .withValues(alpha: 0.92),
                      borderRadius:
                          BorderRadius.circular(AppConstants.radius12),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.bug_report_outlined,
                            size: 18, color: Colors.black87),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'MODE DEBUG: lokasi dilewati',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.black87,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(AppConstants.radius12),
                    border: Border.all(
                        color: AppConstants.primary.withValues(alpha: 0.6)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.location_on,
                        size: 18,
                        color: AppConstants.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Jarak: ${LocationUtils.formatDistance(_verifiedDistance ?? 0)} • Posisikan wajah di dalam oval',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.white,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Submitting Overlay
          if (_isSubmitting)
            Container(
              color: Colors.black.withValues(alpha: 0.85),
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(
                      valueColor:
                          AlwaysStoppedAnimation<Color>(AppConstants.primary),
                    ),
                    SizedBox(height: AppConstants.space20),
                    Text(
                      'Mencatat Presensi Apel...',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Sinkronisasi waktu server & koordinat...',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
