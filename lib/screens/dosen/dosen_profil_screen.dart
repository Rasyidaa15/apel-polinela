import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/datetime_utils.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_button.dart';
import '../../widgets/status_badge.dart';

class DosenProfilScreen extends StatelessWidget {
  const DosenProfilScreen({super.key});

  void _showResetPasswordDialog(BuildContext context, String email) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ubah Password'),
        content: Text(
          'Kirimkan tautan pengaturan ulang password ke email Anda ($email)?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final auth = context.read<AuthProvider>();
              final success = await auth.sendPasswordReset(email);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      success
                          ? 'Tautan ubah password telah dikirimkan ke $email.'
                          : (auth.errorMessage ?? 'Gagal mengirim email reset.'),
                    ),
                    backgroundColor: success
                        ? AppConstants.primary
                        : AppConstants.statusAlphaColor,
                  ),
                );
              }
            },
            child: const Text('Kirim Tautan'),
          ),
        ],
      ),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfirmasi Keluar'),
        content: const Text(
          'Apakah Anda yakin ingin keluar dari akun dosen Apel Polinela?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.statusAlphaColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              final auth = context.read<AuthProvider>();
              await auth.signOut();
              if (context.mounted) {
                context.go('/login');
              }
            },
            child: const Text('Ya, Keluar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.userModel;

    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(
        title: const Text('Profil Dosen'),
        centerTitle: false,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Profile Header Card
              Container(
                padding: const EdgeInsets.all(AppConstants.space20),
                decoration: BoxDecoration(
                  color: AppConstants.surface,
                  borderRadius: BorderRadius.circular(AppConstants.radius16),
                  border: Border.all(color: AppConstants.border),
                  boxShadow: AppConstants.cardShadow,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: AppConstants.primaryLight,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.person,
                          size: 38,
                          color: AppConstants.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppConstants.space16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.nama.isNotEmpty == true
                                ? user!.nama
                                : 'Dosen Polinela',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppConstants.textDark,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user?.nidnNip.isNotEmpty == true
                                ? 'NIDN/NIP: ${user!.nidnNip}'
                                : '-',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppConstants.textMuted,
                            ),
                          ),
                          const SizedBox(height: 6),
                          StatusBadge(status: user?.statusAkun ?? 'aktif'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppConstants.space20),

              // Academic and Account Data Card
              const Text(
                'Informasi Akademik',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppConstants.textDark,
                ),
              ),
              const SizedBox(height: AppConstants.space10),
              Container(
                padding: const EdgeInsets.all(AppConstants.space16),
                decoration: BoxDecoration(
                  color: AppConstants.surface,
                  borderRadius: BorderRadius.circular(AppConstants.radius16),
                  border: Border.all(color: AppConstants.border),
                  boxShadow: AppConstants.cardShadow,
                ),
                child: Column(
                  children: [
                    _buildInfoRow(
                      Icons.business_outlined,
                      'Jurusan',
                      user?.jurusan ?? '-',
                    ),
                    const Divider(height: 20),
                    _buildInfoRow(
                      Icons.email_outlined,
                      'Email Kampus',
                      user?.email ?? '-',
                    ),
                    const Divider(height: 20),
                    _buildInfoRow(
                      Icons.calendar_today_outlined,
                      'Terdaftar Sejak',
                      DateTimeUtils.formatTimestampDate(user?.createdAt),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppConstants.space20),

              // Biometric & Device Security Card
              const Text(
                'Keamanan Biometrik & Perangkat',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppConstants.textDark,
                ),
              ),
              const SizedBox(height: AppConstants.space10),
              Container(
                padding: const EdgeInsets.all(AppConstants.space16),
                decoration: BoxDecoration(
                  color: AppConstants.surface,
                  borderRadius: BorderRadius.circular(AppConstants.radius16),
                  border: Border.all(color: AppConstants.border),
                  boxShadow: AppConstants.cardShadow,
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.face_retouching_natural,
                          color: AppConstants.primary,
                          size: 20,
                        ),
                        const SizedBox(width: AppConstants.space12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Status Biometrik Wajah',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: AppConstants.textDark,
                                ),
                              ),
                              Text(
                                'Face ID & anti-spoof aktif',
                                style: TextStyle(fontSize: 11, color: AppConstants.textMuted),
                              ),
                            ],
                          ),
                        ),
                        StatusBadge(
                          status: user?.isFaceRegistered == true ? 'aktif' : 'belum_absen',
                        ),
                      ],
                    ),
                    const Divider(height: 20),
                    Row(
                      children: [
                        const Icon(
                          Icons.phone_android,
                          color: AppConstants.primary,
                          size: 20,
                        ),
                        const SizedBox(width: AppConstants.space12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Perangkat Terikat (Device Binding)',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: AppConstants.textDark,
                                ),
                              ),
                              Text(
                                user?.hasRegisteredDevice == true
                                    ? 'ID: ${user!.deviceId!.substring(0, user.deviceId!.length > 16 ? 16 : user.deviceId!.length)}...'
                                    : 'Belum terikat',
                                style: const TextStyle(fontSize: 11, color: AppConstants.textMuted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppConstants.space24),

              // Action Buttons
              OutlinedButton.icon(
                onPressed: () {
                  if (user?.email != null) {
                    _showResetPasswordDialog(context, user!.email);
                  }
                },
                icon: const Icon(Icons.lock_reset, size: 20),
                label: const Text('Ubah Password'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  side: const BorderSide(color: AppConstants.border),
                  foregroundColor: AppConstants.textDark,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppConstants.radius14),
                  ),
                ),
              ),
              const SizedBox(height: AppConstants.space12),

              AppButton(
                text: 'Keluar dari Akun',
                icon: Icons.logout,
                isDanger: true,
                onPressed: () => _showLogoutDialog(context),
              ),
              const SizedBox(height: AppConstants.space24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppConstants.textMuted),
        const SizedBox(width: AppConstants.space12),
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: AppConstants.textMuted),
        ),
        const Spacer(),
        Expanded(
          flex: 2,
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppConstants.textDark,
            ),
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
