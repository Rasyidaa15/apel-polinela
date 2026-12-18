import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/attendance_utils.dart';
import '../../models/absensi_model.dart';
import '../../models/apel_sesi_model.dart';
import '../../models/izin_model.dart';
import '../../models/user_model.dart';
import '../../services/absensi_service.dart';
import '../../services/izin_service.dart';
import '../../services/sesi_service.dart';
import '../../services/user_service.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_view.dart';
import 'admin_helpers.dart';

class _RekapRow {
  final UserModel user;
  int hadir = 0;
  int terlambat = 0;
  int izin = 0;
  int sakit = 0;
  int dinasLuar = 0;
  int alpha = 0;

  _RekapRow(this.user);

  int get total => hadir + terlambat + izin + sakit + dinasLuar + alpha;
  int get cuti => izin + sakit + dinasLuar;

  /// Persentase kehadiran fisik (hadir + terlambat) dari sesi yang sudah selesai.
  double get persen => total == 0 ? 0 : (hadir + terlambat) / total * 100;
}

/// Screen 28: Rekap presensi semua dosen per bulan
class RekapAdminScreen extends StatefulWidget {
  const RekapAdminScreen({super.key});

  @override
  State<RekapAdminScreen> createState() => _RekapAdminScreenState();
}

class _RekapAdminScreenState extends State<RekapAdminScreen> {
  late DateTime _bulan;
  String? _jurusan;
  bool _loading = true;
  String? _error;
  int _jumlahSesi = 0;
  List<_RekapRow> _rows = [];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _bulan = DateTime(now.year, now.month, 1);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final start = DateTime(_bulan.year, _bulan.month, 1);
      final end = DateTime(_bulan.year, _bulan.month + 1, 0, 23, 59, 59);

      final results = await Future.wait([
        SesiService().getSessionsByMonth(_bulan.year, _bulan.month),
        AbsensiService().getAllAttendancesInRange(startDate: start, endDate: end),
        UserService().getAllDosen(),
        IzinService().getAllApprovedLeaves(),
      ]);
      final sesiList = results[0] as List<ApelSesiModel>;
      final absensi = results[1] as List<AbsensiModel>;
      final dosen = (results[2] as List<UserModel>);
      final leaves = results[3] as List<IzinModel>;

      final absensiMap = <String, AbsensiModel>{
        for (final a in absensi) a.id: a,
      };
      final leavesByUser = <String, List<IzinModel>>{};
      for (final l in leaves) {
        leavesByUser.putIfAbsent(l.userId, () => []).add(l);
      }

      final rows = <_RekapRow>[];
      for (final u in dosen) {
        // Dosen nonaktif tetap muncul hanya bila punya data pada bulan ini.
        final row = _RekapRow(u);
        for (final s in sesiList) {
          final status = AttendanceUtils.resolveLecturerStatusForSession(
            session: s,
            userAbsensi: absensiMap[AbsensiService.makeDocId(s.id, u.uid)],
            approvedLeaves: leavesByUser[u.uid] ?? const [],
          );
          switch (status) {
            case AppConstants.statusHadir:
              row.hadir++;
              break;
            case AppConstants.statusTerlambat:
              row.terlambat++;
              break;
            case AppConstants.leaveTypeIzin:
              row.izin++;
              break;
            case AppConstants.leaveTypeSakit:
              row.sakit++;
              break;
            case AppConstants.leaveTypeDinasLuar:
              row.dinasLuar++;
              break;
            case AppConstants.statusAlpha:
              row.alpha++;
              break;
            default:
              break; // belum_absen: sesi belum selesai, tidak dihitung
          }
        }
        if (u.isActive || row.total > 0) rows.add(row);
      }
      rows.sort((a, b) => a.user.nama.toLowerCase().compareTo(b.user.nama.toLowerCase()));

      if (!mounted) return;
      setState(() {
        _rows = rows;
        _jumlahSesi = sesiList.length;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _shiftMonth(int delta) {
    setState(() => _bulan = DateTime(_bulan.year, _bulan.month + delta, 1));
    _load();
  }

  List<_RekapRow> get _filtered =>
      _jurusan == null ? _rows : _rows.where((r) => r.user.jurusan == _jurusan).toList();

  Future<void> _copyCsv() async {
    final label = DateFormat('MMMM yyyy', 'id_ID').format(_bulan);
    final buf = StringBuffer()
      ..writeln('Rekap Presensi Apel Polinela - $label')
      ..writeln(
        [
          'Nama', 'NIDN/NIP', 'Jurusan', 'Hadir', 'Terlambat', 'Izin', 'Sakit',
          'Dinas Luar', 'Alpha', 'Total Sesi', 'Kehadiran (%)',
        ].map(AdminUi.csvCell).join(','),
      );
    for (final r in _filtered) {
      buf.writeln(
        [
          r.user.nama,
          r.user.nidnNip,
          r.user.jurusan,
          '${r.hadir}',
          '${r.terlambat}',
          '${r.izin}',
          '${r.sakit}',
          '${r.dinasLuar}',
          '${r.alpha}',
          '${r.total}',
          r.persen.toStringAsFixed(1),
        ].map(AdminUi.csvCell).join(','),
      );
    }
    await Clipboard.setData(ClipboardData(text: buf.toString()));
    if (mounted) {
      AdminUi.snack(context, 'Rekap (CSV) disalin. Tempel ke Excel / Google Sheets.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = DateFormat('MMMM yyyy', 'id_ID').format(_bulan);
    final list = _filtered;

    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(
        title: const Text('Rekap Presensi'),
        actions: [
          IconButton(
            tooltip: 'Salin sebagai CSV',
            onPressed: _loading || list.isEmpty ? null : _copyCsv,
            icon: const Icon(Icons.copy_all_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(8, 0, 16, 12),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => _shiftMonth(-1),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ),
                    IconButton(
                      onPressed: () => _shiftMonth(1),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: DropdownButtonFormField<String?>(
                    initialValue: _jurusan,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Jurusan',
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Semua jurusan'),
                      ),
                      ...AppConstants.listJurusan.map(
                        (j) => DropdownMenuItem<String?>(value: j, child: Text(j)),
                      ),
                    ],
                    onChanged: (v) => setState(() => _jurusan = v),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: _buildBody(list)),
        ],
      ),
    );
  }

  Widget _buildBody(List<_RekapRow> list) {
    if (_loading) return const LoadingView(message: 'Menghitung rekap...');
    if (_error != null) {
      return EmptyState(
        icon: Icons.error_outline,
        title: 'Gagal memuat rekap',
        message: _error!,
        buttonText: 'Coba Lagi',
        onButtonPressed: _load,
      );
    }
    if (_jumlahSesi == 0) {
      return const EmptyState(
        icon: Icons.event_busy,
        title: 'Tidak ada sesi apel',
        message: 'Belum ada sesi apel pada bulan ini.',
      );
    }
    if (list.isEmpty) {
      return const EmptyState(
        icon: Icons.person_search,
        title: 'Tidak ada data',
        message: 'Tidak ada dosen pada filter ini.',
      );
    }

    final totalHadir = list.fold<int>(0, (a, r) => a + r.hadir);
    final totalTelat = list.fold<int>(0, (a, r) => a + r.terlambat);
    final totalCuti = list.fold<int>(0, (a, r) => a + r.cuti);
    final totalAlpha = list.fold<int>(0, (a, r) => a + r.alpha);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppConstants.primaryLight,
            borderRadius: BorderRadius.circular(AppConstants.radius14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$_jumlahSesi sesi apel  •  ${list.length} dosen',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(
                'Hadir $totalHadir  •  Terlambat $totalTelat  •  '
                'Izin/Sakit/DL $totalCuti  •  Alpha $totalAlpha',
                style: const TextStyle(fontSize: 12, color: AppConstants.textMuted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final r in list) ...[
          _buildRow(r),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _buildRow(_RekapRow r) {
    final persen = r.persen;
    final color = persen >= 90
        ? AppConstants.statusHadirColor
        : persen >= 75
            ? AppConstants.statusTerlambatColor
            : AppConstants.statusAlphaColor;
    final textColor = persen >= 90
        ? AppConstants.statusHadirText
        : persen >= 75
            ? AppConstants.statusTerlambatText
            : AppConstants.statusAlphaText;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppConstants.surface,
        borderRadius: BorderRadius.circular(AppConstants.radius16),
        border: Border.all(color: AppConstants.border),
        boxShadow: AppConstants.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  r.user.nama,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                '${persen.toStringAsFixed(0)}%',
                style: TextStyle(fontWeight: FontWeight.bold, color: textColor),
              ),
            ],
          ),
          Text(
            '${r.user.nidnNip}  •  ${r.user.jurusan}',
            style: const TextStyle(fontSize: 12, color: AppConstants.textMuted),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (persen / 100).clamp(0.0, 1.0),
              minHeight: 6,
              color: color,
              backgroundColor: AppConstants.border,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              _chip('Hadir', r.hadir, AppConstants.statusHadirText),
              _chip('Terlambat', r.terlambat, AppConstants.statusTerlambatText),
              _chip('Izin', r.izin, AppConstants.statusIzinText),
              _chip('Sakit', r.sakit, AppConstants.statusSakitText),
              _chip('DL', r.dinasLuar, AppConstants.statusDinasText),
              _chip('Alpha', r.alpha, AppConstants.statusAlphaText),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, int value, Color color) => Text(
        '$label $value',
        style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600),
      );
}
