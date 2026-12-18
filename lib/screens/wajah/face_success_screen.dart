import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/datetime_utils.dart';
import '../../widgets/app_button.dart';

class FaceSuccessScreen extends StatelessWidget {
  final Map<String, dynamic>? details;

  const FaceSuccessScreen({
    super.key,
    this.details,
  });

  @override
  Widget build(BuildContext context) {
    final faceId = details?['faceId'] as String? ?? 'FID-TERDAFTAR';
    final deviceModel = details?['deviceModel'] as String? ?? 'Ponsel Ini';
    final now = DateTime.now();

    return Scaffold(
      backgroundColor: AppConstants.surface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),

              // Success Icon Animation / Graphic
              Center(
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: AppConstants.primaryLight,
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.verified_user_rounded,
                      size: 56,
                      color: AppConstants.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppConstants.space24),

              const Text(
                'Wajah Berhasil Didaftarkan!',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: AppConstants.textDark,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppConstants.space8),

              const Text(
                'Data biometrik dan perangkat Anda telah terikat secara aman pada sistem presensi apel Polinela.',
                style: TextStyle(
                  fontSize: 13,
                  color: AppConstants.textMuted,
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppConstants.space28),

              // Registration Details Card
              Container(
                padding: const EdgeInsets.all(AppConstants.space16),
                decoration: BoxDecoration(
                  color: AppConstants.softSurface,
                  borderRadius: BorderRadius.circular(AppConstants.radius16),
                  border: Border.all(color: AppConstants.border),
                ),
                child: Column(
                  children: [
                    _buildDetailRow(
                      icon: Icons.face_retouching_natural,
                      label: 'ID Biometrik',
                      value: faceId.length > 20
                          ? '${faceId.substring(0, 18)}...'
                          : faceId,
                    ),
                    const Divider(height: 20),
                    _buildDetailRow(
                      icon: Icons.phone_android,
                      label: 'Perangkat Terikat',
                      value: deviceModel,
                    ),
                    const Divider(height: 20),
                    _buildDetailRow(
                      icon: Icons.access_time,
                      label: 'Waktu Registrasi',
                      value: DateTimeUtils.formatDateTime(now),
                    ),
                    const Divider(height: 20),
                    _buildDetailRow(
                      icon: Icons.check_circle_outline,
                      label: 'Status Akun',
                      value: 'Aktif & Siap Presensi',
                      valueColor: AppConstants.primary,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppConstants.space20),

              // Security notice
              Container(
                padding: const EdgeInsets.all(AppConstants.space12),
                decoration: BoxDecoration(
                  color: AppConstants.primaryLight.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(AppConstants.radius12),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.lock_outline,
                      size: 18,
                      color: AppConstants.primaryDark,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Untuk mencegah kecurangan, presensi setiap apel wajib menggunakan perangkat ini dan wajah Anda.',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppConstants.primaryDark,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const Spacer(),

              // Proceed Button
              AppButton(
                text: 'Lanjut ke Beranda',
                icon: Icons.home_outlined,
                onPressed: () => context.go('/dosen/home'),
              ),
              const SizedBox(height: AppConstants.space12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow({
    required IconData icon,
    required String label,
    required String value,
    Color? valueColor,
  }) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppConstants.textMuted),
        const SizedBox(width: AppConstants.space12),
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: AppConstants.textMuted,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: valueColor ?? AppConstants.textDark,
          ),
        ),
      ],
    );
  }
}
