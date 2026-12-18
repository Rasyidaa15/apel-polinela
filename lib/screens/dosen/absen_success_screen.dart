import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/attendance_utils.dart';
import '../../core/utils/datetime_utils.dart';
import '../../models/absensi_model.dart';
import '../../models/apel_sesi_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_button.dart';
import '../../widgets/status_badge.dart';

class AbsenSuccessScreen extends StatelessWidget {
  final Map<String, dynamic>? data;

  const AbsenSuccessScreen({
    super.key,
    this.data,
  });

  @override
  Widget build(BuildContext context) {
    final absensi = data?['absensi'] as AbsensiModel?;
    final session = data?['session'] as ApelSesiModel?;
    final auth = context.watch<AuthProvider>();
    final user = auth.userModel;

    final status = (absensi != null && session != null)
        ? AttendanceUtils.deriveAttendanceStatus(
            waktuAbsen: absensi.waktuAbsen,
            batasTepatWaktu: session.batasTepatWaktu,
          )
        : AppConstants.statusHadir;

    final isTepatWaktu = status == AppConstants.statusHadir;

    return Scaffold(
      backgroundColor: AppConstants.surface,
      appBar: AppBar(
        title: const Text('Bukti Presensi Apel'),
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

                      // Circle Badge Icon
                      Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(
                          color: isTepatWaktu
                              ? AppConstants.statusHadirBg
                              : AppConstants.statusTerlambatBg,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Icon(
                            isTepatWaktu
                                ? Icons.check_circle_rounded
                                : Icons.access_time_filled_rounded,
                            size: 52,
                            color: isTepatWaktu
                                ? AppConstants.statusHadirColor
                                : AppConstants.statusTerlambatColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppConstants.space20),

                      Text(
                        isTepatWaktu
                            ? 'Presensi Berhasil (Tepat Waktu)'
                            : 'Presensi Berhasil (Terlambat)',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppConstants.textDark,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppConstants.space8),

                      Text(
                        isTepatWaktu
                            ? 'Kehadiran apel Anda telah dicatat tepat waktu di sistem.'
                            : 'Kehadiran apel dicatat setelah batas waktu tepat waktu berakhir.',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppConstants.textMuted,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppConstants.space24),

                      // Receipt Details Card
                      Container(
                        padding: const EdgeInsets.all(AppConstants.space20),
                        decoration: BoxDecoration(
                          color: AppConstants.softSurface,
                          borderRadius: BorderRadius.circular(AppConstants.radius16),
                          border: Border.all(color: AppConstants.border),
                        ),
                        child: Column(
                          children: [
                            _buildReceiptRow(
                              'Nama Dosen',
                              user?.nama ?? 'Dosen Polinela',
                              isBold: true,
                            ),
                            const Divider(height: 20),
                            _buildReceiptRow(
                              'NIDN / NIP',
                              user?.nidnNip.isNotEmpty == true ? user!.nidnNip : '-',
                            ),
                            const Divider(height: 20),
                            _buildReceiptRow(
                              'Jurusan',
                              user?.jurusan ?? 'Politeknik Negeri Lampung',
                            ),
                            const Divider(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Status Kehadiran',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppConstants.textMuted,
                                  ),
                                ),
                                StatusBadge(status: status),
                              ],
                            ),
                            const Divider(height: 20),
                            _buildReceiptRow(
                              'Waktu Presensi',
                              DateTimeUtils.formatTimestampTime(absensi?.waktuAbsen),
                              isBold: true,
                            ),
                            const Divider(height: 20),
                            _buildReceiptRow(
                              'Tanggal',
                              DateTimeUtils.formatTimestampDate(session?.tanggal),
                            ),
                            const Divider(height: 20),
                            _buildReceiptRow(
                              'Lokasi Apel',
                              session?.namaLokasi ?? 'Lapangan Gedung Utama',
                            ),
                            const Divider(height: 20),
                            _buildReceiptRow(
                              'Jarak dari Titik',
                              '${absensi?.jarakMeter.toStringAsFixed(0) ?? '0'} meter',
                            ),
                            const Divider(height: 20),
                            _buildReceiptRow(
                              'Metode Verifikasi',
                              absensi?.metode == 'manual'
                                  ? 'Manual (Admin)'
                                  : 'Biometrik Wajah & GPS',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: AppConstants.space16),

              AppButton(
                text: 'Kembali ke Beranda',
                icon: Icons.home_outlined,
                onPressed: () => context.go('/dosen/home'),
              ),
              const SizedBox(height: AppConstants.space8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReceiptRow(String label, String value, {bool isBold = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: AppConstants.textMuted,
          ),
        ),
        const Spacer(),
        Expanded(
          flex: 2,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
              color: AppConstants.textDark,
            ),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }
}
