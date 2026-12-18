import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../models/apel_sesi_model.dart';
import '../../widgets/app_button.dart';

class AbsenFailedScreen extends StatelessWidget {
  final Map<String, dynamic>? data;

  const AbsenFailedScreen({
    super.key,
    this.data,
  });

  @override
  Widget build(BuildContext context) {
    final title = data?['title'] as String? ?? 'Presensi Belum Berhasil';
    final reason = data?['reason'] as String? ?? 'Verifikasi apel tidak memenuhi persyaratan yang ditentukan.';
    final session = data?['session'] as ApelSesiModel?;
    final debugInfo = kDebugMode ? (data?['debugInfo'] as String?) : null;

    return Scaffold(
      backgroundColor: AppConstants.surface,
      appBar: AppBar(
        title: const Text('Presensi Gagal'),
        centerTitle: true,
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      const SizedBox(height: AppConstants.space16),

                      // Danger Icon
                      Container(
                        width: 88,
                        height: 88,
                        decoration: const BoxDecoration(
                          color: AppConstants.statusAlphaBg,
                          shape: BoxShape.circle,
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.error_outline_rounded,
                            size: 52,
                            color: AppConstants.statusAlphaColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppConstants.space20),

                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppConstants.textDark,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppConstants.space10),

                      Container(
                        padding: const EdgeInsets.all(AppConstants.space14),
                        decoration: BoxDecoration(
                          color: AppConstants.statusAlphaBg,
                          borderRadius: BorderRadius.circular(AppConstants.radius12),
                          border: Border.all(color: AppConstants.statusAlphaBorder),
                        ),
                        child: Text(
                          reason,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppConstants.statusAlphaText,
                            height: 1.4,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: AppConstants.space24),

                      // Helpful tips
                      Container(
                        padding: const EdgeInsets.all(AppConstants.space16),
                        decoration: BoxDecoration(
                          color: AppConstants.softSurface,
                          borderRadius: BorderRadius.circular(AppConstants.radius16),
                          border: Border.all(color: AppConstants.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.lightbulb_outline,
                                  size: 18,
                                  color: AppConstants.accent,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Petunjuk Agar Presensi Berhasil:',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: AppConstants.textDark,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppConstants.space12),
                            _buildTipItem(
                              'Lokasi:',
                              'Pastikan Anda berada di area lapangan apel Polinela dalam radius yang ditentukan.',
                            ),
                            const SizedBox(height: 8),
                            _buildTipItem(
                              'GPS:',
                              'Nyalakan GPS mode akurasi tinggi dan pastikan aplikasi Fake GPS dinonaktifkan.',
                            ),
                            const SizedBox(height: 8),
                            _buildTipItem(
                              'Pencahayaan:',
                              'Hindari tempat gelap atau membelakangi sinar matahari (backlight).',
                            ),
                            const SizedBox(height: 8),
                            _buildTipItem(
                              'Wajah & Aksesoris:',
                              'Lepaskan kacamata hitam, topi, atau masker yang menutupi wajah saat scan.',
                            ),
                            const SizedBox(height: 8),
                            _buildTipItem(
                              'Perangkat:',
                              'Gunakan ponsel yang didaftarkan pertama kali pada akun dosen Anda.',
                            ),
                          ],
                        ),
                      ),
                      if (kDebugMode && debugInfo != null && debugInfo.isNotEmpty) ...[
                        const SizedBox(height: AppConstants.space16),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(AppConstants.space12),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(AppConstants.radius12),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '[DEBUG] Detail Diagnostik Biometrik',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: AppConstants.textDark,
                                ),
                              ),
                              const SizedBox(height: 6),
                              SelectableText(
                                debugInfo,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontFamily: 'monospace',
                                  color: AppConstants.textMuted,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: AppConstants.space16),

              // Action Buttons
              if (session != null) ...[
                AppButton(
                  text: 'Coba Lagi',
                  icon: Icons.refresh,
                  onPressed: () {
                    context.pushReplacement(
                      '/dosen/scan-absen',
                      extra: session,
                    );
                  },
                ),
                const SizedBox(height: AppConstants.space12),
              ],

              AppButton(
                text: 'Kembali ke Beranda',
                isOutlined: true,
                onPressed: () => context.go('/dosen/home'),
              ),
              const SizedBox(height: AppConstants.space8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTipItem(String label, String tip) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('• ', style: TextStyle(fontWeight: FontWeight.bold, color: AppConstants.primary)),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: const TextStyle(fontSize: 12, color: AppConstants.textMuted, height: 1.35),
              children: [
                TextSpan(
                  text: '$label ',
                  style: const TextStyle(fontWeight: FontWeight.bold, color: AppConstants.textDark),
                ),
                TextSpan(text: tip),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
