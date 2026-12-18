import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_face_liveness/flutter_face_liveness.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../providers/auth_provider.dart';
import '../../services/device_service.dart';
import '../../services/face_identity_helper.dart';
import '../../widgets/app_button.dart';

class FaceRegisterScreen extends StatefulWidget {
  const FaceRegisterScreen({super.key});

  @override
  State<FaceRegisterScreen> createState() => _FaceRegisterScreenState();
}

class _FaceRegisterScreenState extends State<FaceRegisterScreen> {
  final DeviceService _deviceService = DeviceService();

  bool _isCameraPermissionGranted = false;
  bool _isPreparing = true;
  bool _isSaving = false;
  int _attemptKey = 0;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _prepareRegistration();
  }

  Future<void> _prepareRegistration() async {
    if (mounted) {
      setState(() {
        _isPreparing = true;
        _errorMessage = null;
      });
    }

    final authProvider = context.read<AuthProvider>();
    final user = authProvider.userModel;

    final status = await Permission.camera.status;
    if (!mounted) return;

    bool granted = status.isGranted;
    if (!granted) {
      final requestStatus = await Permission.camera.request();
      if (!mounted) return;
      granted = requestStatus.isGranted;
    }

    if (!granted) {
      setState(() {
        _isCameraPermissionGranted = false;
        _isPreparing = false;
      });
      return;
    }

    final gallery = await FaceIdentityHelper.reconcileBeforeRegister(
      uid: user?.uid ?? '',
      firestoreFaceId: user?.faceId,
      enforceUniqueFacePerDevice: AppConstants.enforceUniqueFacePerDevice,
    );
    if (!mounted) return;

    if (kDebugMode) {
      final deviceId = await _deviceService.getDeviceId();
      if (!mounted) return;
      debugPrint(
        '[FACE] [Register] pre-check: user.faceId=${user?.faceId}, '
        'user.deviceId=${user?.deviceId}, currentDeviceId=$deviceId, '
        'enforceUnique=${AppConstants.enforceUniqueFacePerDevice}, '
        'registeredFaceIds=${gallery.registeredFaceIds}, '
        'totalEmbeddingCount=${gallery.totalEmbeddingCount}'
        '${gallery.error != null ? ", galleryError=${gallery.error}" : ""}',
      );
    }

    setState(() {
      _isCameraPermissionGranted = true;
      _isPreparing = false;
      if (gallery.error != null) {
        _errorMessage =
            'Gagal menyiapkan model pengenalan wajah di perangkat. Pastikan koneksi internet aktif saat pemakaian pertama, lalu ketuk Coba Lagi.';
      }
    });
  }

  void _retryRegistration() {
    setState(() {
      _attemptKey++;
      _errorMessage = null;
    });
    _prepareRegistration();
  }

  Future<void> _handleFaceSuccess(LivenessResult result) async {
    final authProvider = context.read<AuthProvider>();
    final authSnapshot = authProvider.userModel;
    final currentDevIdForLog =
        kDebugMode ? await _deviceService.getDeviceId() : null;
    if (!mounted) return;

    if (kDebugMode) {
      debugPrint(
        '[FACE] [Register] onSuccess: isSuccess=${result.isSuccess}, '
        'result.faceId=${result.faceId}, isFaceIdNew=${result.isFaceIdNew}, '
        'faceAlreadyRegistered=${result.faceAlreadyRegistered}, '
        'faceMatchScore=${result.faceMatchScore}, '
        'user.faceId=${authSnapshot?.faceId}, '
        'user.deviceId=${authSnapshot?.deviceId}, '
        'currentDeviceId=$currentDevIdForLog',
      );
    }

    final faceId = result.faceId;
    if (!result.isSuccess || faceId == null || faceId.isEmpty) {
      setState(() {
        _errorMessage =
            'Template wajah gagal dibuat oleh perangkat. Pastikan wajah terlihat jelas di dalam bingkai oval dan pencahayaan cukup, lalu ketuk Coba Lagi.';
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final currentUid = authSnapshot?.uid ?? '';

      // Enforce unique face per device when enabled
      if (AppConstants.enforceUniqueFacePerDevice &&
          result.isFaceIdNew == false) {
        final owners = await FaceIdentityHelper.getOwnersForFace(faceId);
        if (!mounted) return;
        final ownedByOther =
            owners.isEmpty || owners.any((ownerUid) => ownerUid != currentUid);
        if (ownedByOther) {
          setState(() {
            _isSaving = false;
            _errorMessage =
                'Wajah ini sudah terdaftar pada akun dosen lain di perangkat ini. Setiap akun dosen harus mendaftarkan wajahnya sendiri.';
          });
          return;
        }
      }

      final existingDeviceId = authProvider.userModel?.deviceId;
      final newDeviceId = await _deviceService.getDeviceId();
      final deviceModel = await _deviceService.getDeviceModel();
      final deviceMatches =
          await _deviceService.matchesRegisteredDevice(existingDeviceId);
      if (!mounted) return;

      if (!deviceMatches) {
        setState(() {
          _isSaving = false;
          _errorMessage =
              'Akun Anda masih terikat pada perangkat lain. Hubungi admin untuk melakukan "Reset Wajah & Perangkat" sebelum mendaftar ulang di ponsel ini.';
        });
        return;
      }

      // Preserve legacy Build.ID if account already has it (firestore.rules locks owner changes to non-null device_id)
      final deviceIdToSave =
          (existingDeviceId != null && existingDeviceId.isNotEmpty)
              ? existingDeviceId
              : newDeviceId;

      await authProvider.saveFaceRegistration(
        faceId: faceId,
        deviceId: deviceIdToSave,
      );

      if (currentUid.isNotEmpty) {
        await FaceIdentityHelper.recordFaceOwner(
          faceId: faceId,
          uid: currentUid,
        );
      }

      if (!mounted) return;

      context.go(
        '/face-success',
        extra: {
          'faceId': faceId,
          'deviceId': deviceIdToSave,
          'deviceModel': deviceModel,
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = 'Gagal menyimpan data biometrik ke server: ${e.toString()}';
      });
    }
  }

  void _handleFaceFailed(String reason) {
    if (kDebugMode) {
      final user = context.read<AuthProvider>().userModel;
      debugPrint(
        '[FACE] [Register] onFailed rawReason="$reason", '
        'user.faceId=${user?.faceId}, user.deviceId=${user?.deviceId}',
      );
    }
    if (!mounted) return;
    setState(() {
      _errorMessage = _translateFailureReason(reason);
    });
  }

  String _translateFailureReason(String reason) {
    final lower = reason.toLowerCase();
    if (lower.contains('already') || lower.contains('duplicate')) {
      return 'Wajah ini sudah terdaftar di perangkat ini. Gunakan akun pemilik wajah tersebut atau hubungi admin.';
    } else if (lower.contains('timeout')) {
      return 'Waktu perekaman habis. Ikuti instruksi berkedip dan menoleh lebih cepat.';
    } else if (lower.contains('dark') ||
        lower.contains('brightness') ||
        lower.contains('low light')) {
      return 'Pencahayaan terlalu gelap. Pindahlah ke area dengan cahaya yang lebih terang.';
    } else if (lower.contains('overexposed') || lower.contains('bright')) {
      return 'Cahaya terlalu silau. Hindari membelakangi matahari atau lampu terang.';
    } else if (lower.contains('blur')) {
      return 'Gambar kamera buram. Tahan ponsel dengan stabil dan bersihkan lensa depan.';
    } else if (lower.contains('spoof') ||
        lower.contains('replay') ||
        lower.contains('deepfake')) {
      return 'Validasi keaslian wajah (anti-spoof) belum terpenuhi. Pastikan Anda menghadapkan wajah asli secara langsung, bukan foto atau layar.';
    } else if (lower.contains('no face')) {
      return 'Wajah tidak terdeteksi. Posisikan wajah Anda tepat di dalam bingkai oval.';
    } else if (lower.contains('camera')) {
      return 'Gagal mengakses kamera depan. Periksa izin kamera lalu ketuk Coba Lagi.';
    }
    return 'Perekaman wajah belum berhasil ($reason). Silakan ketuk Coba Lagi.';
  }

  @override
  Widget build(BuildContext context) {
    if (_isPreparing) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(AppConstants.primary),
              ),
              SizedBox(height: AppConstants.space16),
              Text(
                'Menyiapkan Kamera & Modul Biometrik...',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    if (!_isCameraPermissionGranted) {
      return Scaffold(
        appBar: AppBar(title: const Text('Izin Kamera')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppConstants.space24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.videocam_off_outlined,
                  size: 64,
                  color: AppConstants.statusAlphaColor,
                ),
                const SizedBox(height: AppConstants.space16),
                const Text(
                  'Izin Kamera Diperlukan',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppConstants.textDark,
                  ),
                ),
                const SizedBox(height: AppConstants.space8),
                const Text(
                  'Aplikasi membutuhkan akses kamera depan untuk melakukan pemindaian liveness dan pendaftaran wajah Anda.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppConstants.textMuted,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppConstants.space24),
                AppButton(
                  text: 'Buka Pengaturan',
                  onPressed: () async {
                    await openAppSettings();
                    if (!mounted) return;
                    _prepareRegistration();
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text(
          'Perekaman Wajah Dosen',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          if (_errorMessage == null) ...[
            // FlutterFaceLiveness Camera View
            FlutterFaceLiveness(
              key: ValueKey<int>(_attemptKey),
              actions: const [
                LivenessAction.blink,
                LivenessAction.turnLeft,
              ],
              config: const LivenessConfig(
                enableFaceId: true,
                faceIdMode: FaceIdMode.auto,
                faceIdSimilarityThreshold:
                    AppConstants.faceIdSimilarityThreshold,
                enableAntiSpoof: true,
                enableVideoReplayDetection: true,
                randomizeActions: true,
                faceDetectorBackend: FaceDetectorBackend.mlkit,
                themeMode: ThemeMode.dark,
              ),
              onSuccess: _handleFaceSuccess,
              onFailed: _handleFaceFailed,
            ),

            // Top Lighting & Positioning Tip Banner
            Positioned(
              top: 12,
              left: 16,
              right: 16,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(AppConstants.radius12),
                  border: Border.all(
                    color: AppConstants.accent.withValues(alpha: 0.7),
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.wb_incandescent_outlined,
                      size: 20,
                      color: AppConstants.accent,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Tip: Posisikan wajah di dalam oval dengan pencahayaan terang dan ikuti instruksi gerakan.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.white,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            // Error State with reliable Retry button
            Center(
              child: Padding(
                padding: const EdgeInsets.all(AppConstants.space24),
                child: Container(
                  padding: const EdgeInsets.all(AppConstants.space20),
                  decoration: BoxDecoration(
                    color: AppConstants.surface,
                    borderRadius: BorderRadius.circular(AppConstants.radius16),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircleAvatar(
                        radius: 32,
                        backgroundColor: AppConstants.statusAlphaBg,
                        child: Icon(
                          Icons.error_outline_rounded,
                          size: 36,
                          color: AppConstants.statusAlphaColor,
                        ),
                      ),
                      const SizedBox(height: AppConstants.space16),
                      const Text(
                        'Perekaman Wajah Belum Berhasil',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: AppConstants.textDark,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppConstants.space10),
                      Text(
                        _errorMessage!,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppConstants.textMuted,
                          height: 1.45,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppConstants.space24),
                      AppButton(
                        text: 'Coba Lagi',
                        icon: Icons.refresh,
                        onPressed: _retryRegistration,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],

          // Saving Overlay
          if (_isSaving)
            Container(
              color: Colors.black.withValues(alpha: 0.8),
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(
                      valueColor:
                          AlwaysStoppedAnimation<Color>(AppConstants.primary),
                    ),
                    SizedBox(height: AppConstants.space16),
                    Text(
                      'Menyimpan Data Biometrik & Perangkat...',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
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
