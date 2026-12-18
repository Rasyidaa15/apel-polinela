import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_button.dart';

class BiometricConsentScreen extends StatefulWidget {
  const BiometricConsentScreen({super.key});

  @override
  State<BiometricConsentScreen> createState() => _BiometricConsentScreenState();
}

class _BiometricConsentScreenState extends State<BiometricConsentScreen> {
  bool _isAgreed = false;
  bool _isLoading = false;

  Future<void> _handleProceed() async {
    if (!_isAgreed) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final authProvider = context.read<AuthProvider>();
      await authProvider.saveBiometricConsent();

      if (!mounted) return;
      context.go('/face-register');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan persetujuan: ${e.toString()}'),
          backgroundColor: AppConstants.statusAlphaColor,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.surface,
      appBar: AppBar(
        title: const Text('Persetujuan Biometrik'),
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
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header Icon & Title
                      Center(
                        child: Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            color: AppConstants.primaryLight,
                            shape: BoxShape.circle,
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.fingerprint,
                              size: 44,
                              color: AppConstants.primary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppConstants.space20),

                      const Center(
                        child: Text(
                          'Persetujuan Pengenalan Wajah',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppConstants.textDark,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: AppConstants.space8),

                      const Center(
                        child: Text(
                          'Kebijakan Privasi & Keamanan Data Biometrik Dosen Polinela',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppConstants.textMuted,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: AppConstants.space24),

                      // Information Card
                      Container(
                        padding: const EdgeInsets.all(AppConstants.space16),
                        decoration: BoxDecoration(
                          color: AppConstants.softSurface,
                          borderRadius: BorderRadius.circular(AppConstants.radius16),
                          border: Border.all(color: AppConstants.border),
                        ),
                        child: Column(
                          children: [
                            _buildInfoItem(
                              icon: Icons.no_photography_outlined,
                              title: 'Foto Wajah Tidak Disimpan',
                              description:
                                  'Sistem TIDAK menyimpan foto fisik atau gambar wajah Anda ke server. Yang diproses hanya representasi fitur matematis (vektor template ID terenkripsi).',
                            ),
                            const Divider(height: 24),
                            _buildInfoItem(
                              icon: Icons.shield_outlined,
                              title: 'Perlindungan Anti-Spoofing AI',
                              description:
                                  'Verifikasi kehadiran dilengkapi pendeteksi liveness aktif untuk mencegah manipulasi menggunakan foto cetak, topeng, atau pemutaran ulang video layar.',
                            ),
                            const Divider(height: 24),
                            _buildInfoItem(
                              icon: Icons.phone_android_outlined,
                              title: 'Pengikatan Satu Perangkat (Device Binding)',
                              description:
                                  'Untuk menjamin integritas presensi apel, akun dosen Anda akan dikaitkan dengan satu perangkat ponsel ini. Pergantian perangkat harus melalui persetujuan admin.',
                            ),
                            const Divider(height: 24),
                            _buildInfoItem(
                              icon: Icons.security_outlined,
                              title: 'Tujuan Eksklusif Kampus',
                              description:
                                  'Data biometrik digunakan semata-mata untuk verifikasi absensi apel pagi resmi di lingkungan Politeknik Negeri Lampung dan tidak akan dibagikan kepada pihak ketiga.',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: AppConstants.space16),

              // Agreement Checkbox
              Container(
                decoration: BoxDecoration(
                  color: AppConstants.primaryLight.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(AppConstants.radius12),
                  border: Border.all(
                    color: _isAgreed ? AppConstants.primary : Colors.transparent,
                    width: 1.5,
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Checkbox(
                      value: _isAgreed,
                      activeColor: AppConstants.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                      onChanged: (val) {
                        setState(() {
                          _isAgreed = val ?? false;
                        });
                      },
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _isAgreed = !_isAgreed;
                          });
                        },
                        child: const Padding(
                          padding: EdgeInsets.only(top: 10, right: 8),
                          child: Text(
                            'Saya setuju dan mengizinkan pemrosesan data biometrik wajah serta pengikatan perangkat untuk presensi apel Polinela.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppConstants.textDark,
                              fontWeight: FontWeight.w500,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppConstants.space16),

              // Next Button
              AppButton(
                text: 'Lanjutkan ke Perekaman Wajah',
                icon: Icons.arrow_forward,
                isLoading: _isLoading,
                onPressed: _isAgreed ? _handleProceed : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoItem({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppConstants.primaryLight,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 20, color: AppConstants.primary),
        ),
        const SizedBox(width: AppConstants.space12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppConstants.textDark,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                description,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppConstants.textMuted,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
