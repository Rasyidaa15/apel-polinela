import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/attendance_utils.dart';
import '../../core/utils/datetime_utils.dart';
import '../../models/apel_sesi_model.dart';
import '../../services/log_service.dart';
import '../../services/sesi_service.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_view.dart';
import 'admin_helpers.dart';

/// Screen 20: Daftar Sesi Apel
class SesiListScreen extends StatefulWidget {
  const SesiListScreen({super.key});

  @override
  State<SesiListScreen> createState() => _SesiListScreenState();
}

class _SesiListScreenState extends State<SesiListScreen> {
  final SesiService _sesiService = SesiService();
  late final Stream<List<ApelSesiModel>> _stream;

  @override
  void initState() {
    super.initState();
    _stream = _sesiService.streamAllSessions();
  }

  Future<void> _delete(ApelSesiModel sesi) async {
    final ok = await AdminUi.confirm(
      context,
      title: 'Hapus Sesi Apel',
      message:
          'Sesi ${DateTimeUtils.formatShortDate(sesi.tanggal.toDate())} akan dihapus. '
          'Catatan absensi yang sudah ada tidak ikut terhapus. Lanjutkan?',
      confirmText: 'Hapus',
      danger: true,
    );
    if (!ok || !mounted) return;
    final adminUid = AdminUi.adminUid(context);
    try {
      await _sesiService.deleteSession(sesi.id);
      await LogService().logAction(
        adminId: adminUid,
        aksi: 'hapus_sesi',
        targetUser: '-',
        keterangan:
            'Hapus sesi ${DateTimeUtils.formatShortDate(sesi.tanggal.toDate())} (${sesi.namaLokasi})',
      );
      if (mounted) AdminUi.snack(context, 'Sesi apel dihapus.');
    } catch (e) {
      if (mounted) AdminUi.snack(context, 'Gagal menghapus sesi: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(title: const Text('Daftar Sesi Apel')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/admin/sesi/form'),
        icon: const Icon(Icons.add),
        label: const Text('Sesi Baru'),
      ),
      body: StreamBuilder<List<ApelSesiModel>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) {
            return const EmptyState(
              icon: Icons.error_outline,
              title: 'Gagal memuat sesi',
              message: 'Periksa koneksi dan aturan Firestore.',
            );
          }
          if (!snap.hasData) return const LoadingView(message: 'Memuat sesi...');
          final list = snap.data!;
          if (list.isEmpty) {
            return EmptyState(
              icon: Icons.event_busy,
              title: 'Belum ada sesi apel',
              message: 'Buat sesi apel pertama untuk mulai presensi.',
              buttonText: 'Buat Sesi',
              onButtonPressed: () => context.push('/admin/sesi/form'),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, i) => _buildCard(list[i]),
          );
        },
      ),
    );
  }

  Widget _buildCard(ApelSesiModel sesi) {
    final state = AttendanceUtils.getSessionState(sesi);
    Color color;
    Color textColor;
    switch (state) {
      case AppConstants.sesiBuka:
        color = AppConstants.statusHadirColor;
        textColor = AppConstants.statusHadirText;
        break;
      case AppConstants.sesiTerlambat:
        color = AppConstants.statusTerlambatColor;
        textColor = AppConstants.statusTerlambatText;
        break;
      case AppConstants.sesiBelumBuka:
        color = AppConstants.statusIzinColor;
        textColor = AppConstants.statusIzinText;
        break;
      default:
        color = AppConstants.textMuted;
        textColor = AppConstants.textMuted;
    }
    final label = {
      AppConstants.sesiBuka: 'Berlangsung',
      AppConstants.sesiTerlambat: 'Batas terlambat',
      AppConstants.sesiBelumBuka: 'Belum dibuka',
      AppConstants.sesiTutup: 'Ditutup',
    }[state]!;

    return InkWell(
      onTap: () => context.push('/admin/sesi/form', extra: sesi),
      borderRadius: BorderRadius.circular(AppConstants.radius16),
      child: Container(
        padding: const EdgeInsets.all(AppConstants.space16),
        decoration: BoxDecoration(
          color: AppConstants.surface,
          borderRadius: BorderRadius.circular(AppConstants.radius16),
          border: Border.all(color: AppConstants.border),
          boxShadow: AppConstants.cardShadow,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    DateTimeUtils.formatFullDate(sesi.tanggal.toDate()),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    sesi.namaLokasi,
                    style: const TextStyle(fontSize: 13, color: AppConstants.textMuted),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${DateTimeUtils.formatTimestampTimeShort(sesi.jamBuka)} - '
                    '${DateTimeUtils.formatTimestampTimeShort(sesi.jamTutup)}  •  '
                    'Radius ${sesi.radiusMeter.round()} m',
                    style: const TextStyle(fontSize: 12, color: AppConstants.textMuted),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: textColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'edit') {
                  context.push('/admin/sesi/form', extra: sesi);
                } else if (v == 'hapus') {
                  _delete(sesi);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Ubah')),
                PopupMenuItem(value: 'hapus', child: Text('Hapus')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
