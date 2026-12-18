import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/attendance_utils.dart';
import '../../core/utils/datetime_utils.dart';
import '../../models/apel_sesi_model.dart';
import '../../models/izin_model.dart';
import '../../models/log_aktivitas_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/izin_service.dart';
import '../../services/log_service.dart';
import '../../services/sesi_service.dart';
import '../../widgets/app_button.dart';
import '../../widgets/loading_view.dart';
import '../../widgets/polinela_header.dart';
import '../../widgets/stat_card.dart';
import 'admin_helpers.dart';

/// Screen 19: Beranda Admin
class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  late final Stream<ApelSesiModel?> _todayStream;
  late final Stream<List<IzinModel>> _izinStream;
  late final Stream<List<LogAktivitasModel>> _logStream;

  @override
  void initState() {
    super.initState();
    _todayStream = SesiService().streamTodaySession();
    _izinStream = IzinService().streamAllIzin();
    _logStream = LogService().streamRecentLogs(limit: 8);
  }

  Future<void> _logout() async {
    final ok = await AdminUi.confirm(
      context,
      title: 'Konfirmasi Keluar',
      message: 'Apakah Anda yakin ingin keluar dari akun admin?',
      confirmText: 'Keluar',
      danger: true,
    );
    if (ok && mounted) {
      await context.read<AuthProvider>().signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final nama = context.watch<AuthProvider>().userModel?.nama ?? 'Admin';

    return Scaffold(
      backgroundColor: AppConstants.background,
      body: Column(
        children: [
          PolinelaHeader(
            title: 'Beranda Admin',
            subtitle: 'Halo, $nama',
            trailing: IconButton(
              tooltip: 'Keluar',
              onPressed: _logout,
              icon: const Icon(Icons.logout, color: Colors.white),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(AppConstants.space16),
              children: [
                Text(
                  DateTimeUtils.formatFullDate(DateTime.now()),
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppConstants.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: AppConstants.space12),
                StreamBuilder<ApelSesiModel?>(
                  stream: _todayStream,
                  builder: (context, snap) {
                    if (snap.hasError) {
                      return const Text('Gagal memuat sesi hari ini.');
                    }
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const SizedBox(
                        height: 120,
                        child: LoadingView(),
                      );
                    }
                    final sesi = snap.data;
                    if (sesi == null) return _buildNoSession();
                    return _buildTodaySummary(sesi);
                  },
                ),
                const SizedBox(height: AppConstants.space24),
                const Text(
                  'Menu Admin',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppConstants.textDark,
                  ),
                ),
                const SizedBox(height: AppConstants.space12),
                _buildMenuGrid(),
                const SizedBox(height: AppConstants.space24),
                const Text(
                  'Aktivitas Admin Terbaru',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppConstants.textDark,
                  ),
                ),
                const SizedBox(height: AppConstants.space12),
                _buildLogs(),
                const SizedBox(height: AppConstants.space24),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppConstants.space16),
      decoration: BoxDecoration(
        color: AppConstants.surface,
        borderRadius: BorderRadius.circular(AppConstants.radius16),
        border: Border.all(color: AppConstants.border),
        boxShadow: AppConstants.cardShadow,
      ),
      child: child,
    );
  }

  Widget _buildNoSession() {
    return _card(
      child: Column(
        children: [
          const Icon(Icons.event_busy, size: 40, color: AppConstants.textLight),
          const SizedBox(height: AppConstants.space8),
          const Text(
            'Belum ada sesi apel hari ini',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: AppConstants.space4),
          const Text(
            'Buat sesi agar dosen dapat melakukan presensi.',
            style: TextStyle(fontSize: 12, color: AppConstants.textMuted),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppConstants.space16),
          AppButton(
            text: 'Buat Sesi Apel',
            icon: Icons.add,
            height: 44,
            onPressed: () => context.push('/admin/sesi/form'),
          ),
        ],
      ),
    );
  }

  Widget _buildTodaySummary(ApelSesiModel sesi) {
    final state = AttendanceUtils.getSessionState(sesi);
    return Column(
      children: [
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.place, color: AppConstants.primary, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      sesi.namaLokasi,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppConstants.space8),
              Text(
                'Buka ${DateTimeUtils.formatTimestampTimeShort(sesi.jamBuka)}  •  '
                'Tepat waktu s.d. ${DateTimeUtils.formatTimestampTimeShort(sesi.batasTepatWaktu)}  •  '
                'Tutup ${DateTimeUtils.formatTimestampTimeShort(sesi.jamTutup)}',
                style: const TextStyle(fontSize: 12, color: AppConstants.textMuted),
              ),
              const SizedBox(height: AppConstants.space4),
              Text(
                AttendanceUtils.getSessionStateLabel(state),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppConstants.primary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppConstants.space12),
        SessionStatusBuilder(
          key: ValueKey(sesi.id),
          sesi: sesi,
          builder: (context, rows) {
            int count(bool Function(String s) test) =>
                rows.where((r) => test(r.status)).length;
            final hadir = count((s) => s == AppConstants.statusHadir);
            final telat = count((s) => s == AppConstants.statusTerlambat);
            final izin = count(AdminUi.isLeaveStatus);
            final alpha = count((s) => s == AppConstants.statusAlpha);
            final belum = count((s) => s == 'belum_absen');

            return GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: AppConstants.space12,
              crossAxisSpacing: AppConstants.space12,
              childAspectRatio: 1.7,
              children: [
                StatCard(
                  title: 'Hadir',
                  value: '$hadir',
                  icon: Icons.check_circle_outline,
                  color: AppConstants.statusHadirColor,
                  onTap: () => context.push('/admin/monitoring'),
                ),
                StatCard(
                  title: 'Terlambat',
                  value: '$telat',
                  icon: Icons.access_time,
                  color: AppConstants.statusTerlambatColor,
                  onTap: () => context.push('/admin/monitoring'),
                ),
                StatCard(
                  title: 'Izin / Sakit / DL',
                  value: '$izin',
                  icon: Icons.assignment_outlined,
                  color: AppConstants.statusIzinColor,
                  onTap: () => context.push('/admin/monitoring'),
                ),
                StatCard(
                  title: sesi.jamTutup.toDate().isAfter(DateTime.now())
                      ? 'Belum Absen'
                      : 'Alpha',
                  value: sesi.jamTutup.toDate().isAfter(DateTime.now())
                      ? '$belum'
                      : '$alpha',
                  icon: Icons.cancel_outlined,
                  color: AppConstants.statusAlphaColor,
                  onTap: () => context.push('/admin/monitoring'),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildMenuGrid() {
    return StreamBuilder<List<IzinModel>>(
      stream: _izinStream,
      builder: (context, snap) {
        final pending =
            snap.data?.where((i) => i.isMenunggu).length ?? 0;
        final items = <_MenuItem>[
          _MenuItem('Sesi Apel', Icons.event_note, '/admin/sesi'),
          _MenuItem('Monitoring', Icons.monitor_heart_outlined, '/admin/monitoring'),
          _MenuItem('Pengajuan Izin', Icons.assignment_turned_in_outlined,
              '/admin/izin',
              badge: pending),
          _MenuItem('Daftar Dosen', Icons.groups_outlined, '/admin/dosen'),
          _MenuItem('Absen Manual', Icons.edit_note, '/admin/absen-manual'),
          _MenuItem('Rekap', Icons.bar_chart, '/admin/rekap'),
        ];
        return GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: AppConstants.space12,
          crossAxisSpacing: AppConstants.space12,
          childAspectRatio: 0.95,
          children: items.map(_buildMenuTile).toList(),
        );
      },
    );
  }

  Widget _buildMenuTile(_MenuItem item) {
    return InkWell(
      onTap: () => context.push(item.route),
      borderRadius: BorderRadius.circular(AppConstants.radius16),
      child: Container(
        decoration: BoxDecoration(
          color: AppConstants.surface,
          borderRadius: BorderRadius.circular(AppConstants.radius16),
          border: Border.all(color: AppConstants.border),
          boxShadow: AppConstants.cardShadow,
        ),
        child: Stack(
          children: [
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: const BoxDecoration(
                      color: AppConstants.primaryLight,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(item.icon, color: AppConstants.primary),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    item.label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            if (item.badge > 0)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppConstants.statusAlphaColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${item.badge}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogs() {
    return StreamBuilder<List<LogAktivitasModel>>(
      stream: _logStream,
      builder: (context, snap) {
        if (snap.hasError) {
          return const Text('Gagal memuat log aktivitas.');
        }
        if (!snap.hasData) return const SizedBox(height: 60, child: LoadingView());
        final logs = snap.data!;
        if (logs.isEmpty) {
          return _card(
            child: const Text(
              'Belum ada aktivitas admin.',
              style: TextStyle(color: AppConstants.textMuted, fontSize: 13),
            ),
          );
        }
        return _card(
          child: Column(
            children: [
              for (var i = 0; i < logs.length; i++) ...[
                if (i > 0) const Divider(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.history, size: 18, color: AppConstants.textMuted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AdminUi.aksiLabel(logs[i].aksi),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            logs[i].keterangan,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppConstants.textMuted,
                            ),
                          ),
                          Text(
                            DateTimeUtils.formatTimestamp(logs[i].createdAt),
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppConstants.textLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _MenuItem {
  final String label;
  final IconData icon;
  final String route;
  final int badge;

  _MenuItem(this.label, this.icon, this.route, {this.badge = 0});
}
