import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/attendance_utils.dart';
import '../../core/utils/datetime_utils.dart';
import '../../core/utils/location_utils.dart';
import '../../models/apel_sesi_model.dart';
import '../../services/sesi_service.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_view.dart';
import '../../widgets/status_badge.dart';
import 'admin_helpers.dart';

/// Screen 22: Monitoring Hari Ini (real-time)
class MonitoringScreen extends StatefulWidget {
  const MonitoringScreen({super.key});

  @override
  State<MonitoringScreen> createState() => _MonitoringScreenState();
}

class _MonitoringScreenState extends State<MonitoringScreen> {
  late final Stream<ApelSesiModel?> _todayStream;
  String _filter = 'semua';
  String _query = '';

  static const _filters = <String, String>{
    'semua': 'Semua',
    AppConstants.statusHadir: 'Hadir',
    AppConstants.statusTerlambat: 'Terlambat',
    'izin_all': 'Izin/Sakit/DL',
    AppConstants.statusAlpha: 'Alpha',
    'belum_absen': 'Belum Absen',
  };

  @override
  void initState() {
    super.initState();
    _todayStream = SesiService().streamTodaySession();
  }

  bool _matches(DosenStatusRow r) {
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      if (!r.user.nama.toLowerCase().contains(q) &&
          !r.user.nidnNip.toLowerCase().contains(q)) {
        return false;
      }
    }
    if (_filter == 'semua') return true;
    if (_filter == 'izin_all') return AdminUi.isLeaveStatus(r.status);
    return r.status == _filter;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(title: const Text('Monitoring Hari Ini')),
      body: StreamBuilder<ApelSesiModel?>(
        stream: _todayStream,
        builder: (context, snap) {
          if (snap.hasError) {
            return const EmptyState(
              icon: Icons.error_outline,
              title: 'Gagal memuat sesi',
              message: 'Periksa koneksi dan aturan Firestore.',
            );
          }
          if (snap.connectionState == ConnectionState.waiting) {
            return const LoadingView(message: 'Memuat sesi hari ini...');
          }
          final sesi = snap.data;
          if (sesi == null) {
            return EmptyState(
              icon: Icons.event_busy,
              title: 'Belum ada sesi apel hari ini',
              message: 'Buat sesi apel agar presensi dosen dapat dipantau.',
              buttonText: 'Buat Sesi',
              onButtonPressed: () => context.push('/admin/sesi/form'),
            );
          }
          return SessionStatusBuilder(
            key: ValueKey(sesi.id),
            sesi: sesi,
            builder: (context, rows) => _buildBody(sesi, rows),
          );
        },
      ),
    );
  }

  Widget _buildBody(ApelSesiModel sesi, List<DosenStatusRow> rows) {
    final filtered = rows.where(_matches).toList();
    final state = AttendanceUtils.getSessionState(sesi);

    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${sesi.namaLokasi}  •  ${AttendanceUtils.getSessionStateLabel(state)}',
                style: const TextStyle(fontSize: 12, color: AppConstants.textMuted),
              ),
              const SizedBox(height: 8),
              TextField(
                onChanged: (v) => setState(() => _query = v.trim()),
                decoration: const InputDecoration(
                  hintText: 'Cari nama atau NIDN/NIP',
                  prefixIcon: Icon(Icons.search),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _filters.entries.map((e) {
                    final count = e.key == 'semua'
                        ? rows.length
                        : rows.where((r) {
                            if (e.key == 'izin_all') {
                              return AdminUi.isLeaveStatus(r.status);
                            }
                            return r.status == e.key;
                          }).length;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('${e.value} ($count)'),
                        selected: _filter == e.key,
                        selectedColor: AppConstants.primaryLight,
                        onSelected: (_) => setState(() => _filter = e.key),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const EmptyState(
                  icon: Icons.person_search,
                  title: 'Tidak ada data',
                  message: 'Tidak ada dosen yang cocok dengan filter ini.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) => _buildRow(sesi, filtered[i]),
                ),
        ),
      ],
    );
  }

  Widget _buildRow(ApelSesiModel sesi, DosenStatusRow r) {
    final a = r.absensi;
    final canManual =
        r.status == 'belum_absen' || r.status == AppConstants.statusAlpha;

    String detail = r.user.jurusan;
    if (a != null) {
      detail =
          '${DateTimeUtils.formatTimestampTimeShort(a.waktuAbsen)}  •  '
          '${a.isManual ? 'Manual' : 'Wajah'}'
          '${a.isWajah ? '  •  ${LocationUtils.formatDistance(a.jarakMeter)}' : ''}';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppConstants.surface,
        borderRadius: BorderRadius.circular(AppConstants.radius16),
        border: Border.all(color: AppConstants.border),
        boxShadow: AppConstants.cardShadow,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r.user.nama,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  r.user.nidnNip,
                  style: const TextStyle(fontSize: 12, color: AppConstants.textMuted),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  style: const TextStyle(fontSize: 12, color: AppConstants.textMuted),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              StatusBadge(status: r.status),
              if (canManual)
                TextButton(
                  onPressed: () =>
                      context.push('/admin/absen-manual', extra: r.user.uid),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 30),
                  ),
                  child: const Text('Catat manual', style: TextStyle(fontSize: 12)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
