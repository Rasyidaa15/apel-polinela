import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/attendance_utils.dart';
import '../../core/utils/datetime_utils.dart';
import '../../models/absensi_model.dart';
import '../../models/apel_sesi_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/absensi_service.dart';
import '../../services/izin_service.dart';
import '../../services/sesi_service.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_view.dart';
import '../../widgets/status_badge.dart';

class RekapSessionItem {
  final ApelSesiModel session;
  final AbsensiModel? absensi;
  final String status;

  RekapSessionItem({
    required this.session,
    this.absensi,
    required this.status,
  });
}

class RekapBulananScreen extends StatefulWidget {
  const RekapBulananScreen({super.key});

  @override
  State<RekapBulananScreen> createState() => _RekapBulananScreenState();
}

class _RekapBulananScreenState extends State<RekapBulananScreen> {
  final SesiService _sesiService = SesiService();
  final AbsensiService _absensiService = AbsensiService();
  final IzinService _izinService = IzinService();

  late int _selectedYear;
  late int _selectedMonth;

  bool _isLoading = true;
  int _countHadir = 0;
  int _countTerlambat = 0;
  int _countIzin = 0;
  int _countAlpha = 0;
  List<RekapSessionItem> _sessionItems = [];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedYear = now.year;
    _selectedMonth = now.month;
    _loadRekapData();
  }

  Future<void> _loadRekapData() async {
    setState(() {
      _isLoading = true;
    });

    final auth = context.read<AuthProvider>();
    final uid = auth.firebaseUser?.uid;
    if (uid == null) {
      setState(() {
        _isLoading = false;
      });
      return;
    }

    try {
      final startOfMonth = DateTime(_selectedYear, _selectedMonth, 1);
      final nextMonth = _selectedMonth == 12
          ? DateTime(_selectedYear + 1, 1, 1)
          : DateTime(_selectedYear, _selectedMonth + 1, 1);
      final endOfMonth = nextMonth.subtract(const Duration(seconds: 1));

      final results = await Future.wait([
        _sesiService.getSessionsByMonth(_selectedYear, _selectedMonth),
        _izinService.getApprovedLeavesForUser(uid),
        _absensiService.getUserAttendancesInRange(
          userId: uid,
          startDate: startOfMonth,
          endDate: endOfMonth,
        ),
      ]);

      final sessions = results[0] as List<ApelSesiModel>;
      final leaves = results[1] as dynamic;
      final attendances = results[2] as List<AbsensiModel>;

      final attMap = <String, AbsensiModel>{};
      for (final a in attendances) {
        attMap[a.sesiId] = a;
      }

      int hadir = 0;
      int terlambat = 0;
      int izin = 0;
      int alpha = 0;
      final List<RekapSessionItem> items = [];

      for (final s in sessions) {
        final att = attMap[s.id];
        final status = AttendanceUtils.resolveLecturerStatusForSession(
          session: s,
          userAbsensi: att,
          approvedLeaves: leaves,
        );

        if (status == AppConstants.statusHadir) {
          hadir++;
        } else if (status == AppConstants.statusTerlambat) {
          terlambat++;
        } else if (status == AppConstants.leaveTypeIzin ||
            status == AppConstants.leaveTypeSakit ||
            status == AppConstants.leaveTypeDinasLuar) {
          izin++;
        } else if (status == AppConstants.statusAlpha) {
          alpha++;
        }

        items.add(RekapSessionItem(
          session: s,
          absensi: att,
          status: status,
        ));
      }

      items.sort((a, b) => b.session.tanggal.compareTo(a.session.tanggal));

      if (mounted) {
        setState(() {
          _countHadir = hadir;
          _countTerlambat = terlambat;
          _countIzin = izin;
          _countAlpha = alpha;
          _sessionItems = items;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _countHadir + _countTerlambat + _countIzin + _countAlpha;
    final double hadirPercentage = total > 0 ? (_countHadir / total) * 100 : 0.0;

    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(
        title: const Text('Rekap Bulanan'),
        centerTitle: false,
      ),
      body: SafeArea(
        child: _isLoading
            ? const LoadingView(message: 'Menghitung rekapitulasi...')
            : RefreshIndicator(
                color: AppConstants.primary,
                onRefresh: _loadRekapData,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Month selector header
                      _buildMonthSelectorHeader(),
                      const SizedBox(height: AppConstants.space16),

                      if (total == 0)
                        const EmptyState(
                          icon: Icons.pie_chart_outline,
                          title: 'Belum Ada Data Sesi Apel',
                          message: 'Tidak ditemukan jadwal apel pada bulan ini.',
                        )
                      else ...[
                        // Donut Chart Card
                        _buildDonutChartCard(total, hadirPercentage),
                        const SizedBox(height: AppConstants.space20),

                        // Daily Session Breakdown List
                        const Text(
                          'Daftar Rincian Sesi Harian',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppConstants.textDark,
                          ),
                        ),
                        const SizedBox(height: AppConstants.space12),

                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _sessionItems.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppConstants.space8),
                          itemBuilder: (context, index) {
                            final item = _sessionItems[index];
                            return _buildDailyRow(item);
                          },
                        ),
                      ],
                      const SizedBox(height: AppConstants.space24),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildMonthSelectorHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppConstants.surface,
        borderRadius: BorderRadius.circular(AppConstants.radius16),
        border: Border.all(color: AppConstants.border),
        boxShadow: AppConstants.cardShadow,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const Icon(Icons.calendar_month,
                  color: AppConstants.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                DateFormat('MMMM yyyy', 'id_ID')
                    .format(DateTime(_selectedYear, _selectedMonth)),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppConstants.textDark,
                ),
              ),
            ],
          ),
          TextButton(
            onPressed: _showMonthDialog,
            child: const Text('Ganti Bulan', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  void _showMonthDialog() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppConstants.space20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Pilih Bulan',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: AppConstants.space16),
                SizedBox(
                  height: 220,
                  child: GridView.builder(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      childAspectRatio: 2.2,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                    ),
                    itemCount: 12,
                    itemBuilder: (context, i) {
                      final m = i + 1;
                      final isSelected = m == _selectedMonth;
                      return InkWell(
                        onTap: () {
                          Navigator.pop(context);
                          setState(() {
                            _selectedMonth = m;
                          });
                          _loadRekapData();
                        },
                        borderRadius:
                            BorderRadius.circular(AppConstants.radius12),
                        child: Container(
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppConstants.primary
                                : AppConstants.softChipBg,
                            borderRadius:
                                BorderRadius.circular(AppConstants.radius12),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            DateFormat('MMMM', 'id_ID')
                                .format(DateTime(2026, m)),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: isSelected
                                  ? Colors.white
                                  : AppConstants.textDark,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDonutChartCard(int total, double hadirPct) {
    return Container(
      padding: const EdgeInsets.all(AppConstants.space20),
      decoration: BoxDecoration(
        color: AppConstants.surface,
        borderRadius: BorderRadius.circular(AppConstants.radius16),
        border: Border.all(color: AppConstants.border),
        boxShadow: AppConstants.cardShadow,
      ),
      child: Column(
        children: [
          SizedBox(
            height: 190,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  PieChartData(
                    sectionsSpace: 2,
                    centerSpaceRadius: 55,
                    startDegreeOffset: -90,
                    sections: [
                      if (_countHadir > 0)
                        PieChartSectionData(
                          color: AppConstants.statusHadirColor,
                          value: _countHadir.toDouble(),
                          title: '',
                          radius: 26,
                        ),
                      if (_countTerlambat > 0)
                        PieChartSectionData(
                          color: AppConstants.statusTerlambatColor,
                          value: _countTerlambat.toDouble(),
                          title: '',
                          radius: 26,
                        ),
                      if (_countIzin > 0)
                        PieChartSectionData(
                          color: AppConstants.statusIzinColor,
                          value: _countIzin.toDouble(),
                          title: '',
                          radius: 26,
                        ),
                      if (_countAlpha > 0)
                        PieChartSectionData(
                          color: AppConstants.statusAlphaColor,
                          value: _countAlpha.toDouble(),
                          title: '',
                          radius: 26,
                        ),
                    ],
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${hadirPct.toStringAsFixed(0)}%',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: AppConstants.primary,
                      ),
                    ),
                    const Text(
                      'Tepat Waktu',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppConstants.textMuted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppConstants.space16),
          const Divider(height: 1),
          const SizedBox(height: AppConstants.space16),

          // Legend grid
          Row(
            children: [
              Expanded(
                child: _buildLegendItem(
                  'Hadir',
                  _countHadir,
                  total,
                  AppConstants.statusHadirColor,
                  AppConstants.statusHadirText,
                ),
              ),
              Expanded(
                child: _buildLegendItem(
                  'Terlambat',
                  _countTerlambat,
                  total,
                  AppConstants.statusTerlambatColor,
                  AppConstants.statusTerlambatText,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.space12),
          Row(
            children: [
              Expanded(
                child: _buildLegendItem(
                  'Izin/Sakit/Dinas',
                  _countIzin,
                  total,
                  AppConstants.statusIzinColor,
                  AppConstants.statusIzinText,
                ),
              ),
              Expanded(
                child: _buildLegendItem(
                  'Alpha',
                  _countAlpha,
                  total,
                  AppConstants.statusAlphaColor,
                  AppConstants.statusAlphaText,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(
    String label,
    int count,
    int total,
    Color swatchColor,
    Color textColor,
  ) {
    final pct = total > 0 ? (count / total * 100).toStringAsFixed(1) : '0';
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: swatchColor,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                    fontSize: 11, color: AppConstants.textMuted),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                '$count ($pct%)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDailyRow(RekapSessionItem item) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                  DateTimeUtils.formatTimestampDate(item.session.tanggal),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppConstants.textDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item.absensi != null
                      ? 'Waktu Absen: ${DateTimeUtils.formatTimestampTime(item.absensi!.waktuAbsen)} (${item.absensi!.jarakMeter.toStringAsFixed(0)} m)'
                      : item.session.namaLokasi,
                  style: const TextStyle(
                      fontSize: 11, color: AppConstants.textMuted),
                ),
              ],
            ),
          ),
          StatusBadge(status: item.status),
        ],
      ),
    );
  }
}
