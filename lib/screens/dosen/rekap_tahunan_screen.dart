import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/attendance_utils.dart';
import '../../models/absensi_model.dart';
import '../../models/apel_sesi_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/absensi_service.dart';
import '../../services/izin_service.dart';
import '../../services/sesi_service.dart';
import '../../widgets/loading_view.dart';
import '../../widgets/stat_card.dart';

class MonthStats {
  final int month;
  int hadir;
  int terlambat;
  int izin;
  int alpha;

  MonthStats({
    required this.month,
    this.hadir = 0,
    this.terlambat = 0,
    this.izin = 0,
    this.alpha = 0,
  });

  int get total => hadir + terlambat + izin + alpha;
}

class RekapTahunanScreen extends StatefulWidget {
  const RekapTahunanScreen({super.key});

  @override
  State<RekapTahunanScreen> createState() => _RekapTahunanScreenState();
}

class _RekapTahunanScreenState extends State<RekapTahunanScreen> {
  final SesiService _sesiService = SesiService();
  final AbsensiService _absensiService = AbsensiService();
  final IzinService _izinService = IzinService();

  late int _selectedYear;
  bool _isLoading = true;

  int _totalHadir = 0;
  int _totalTerlambat = 0;
  int _totalIzin = 0;
  int _totalAlpha = 0;

  final List<MonthStats> _monthlyData = [];

  @override
  void initState() {
    super.initState();
    _selectedYear = DateTime.now().year;
    _loadYearData();
  }

  Future<void> _loadYearData() async {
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
      final startOfYear = DateTime(_selectedYear, 1, 1);
      final endOfYear = DateTime(_selectedYear, 12, 31, 23, 59, 59);

      final results = await Future.wait([
        _sesiService.getSessionsByYear(_selectedYear),
        _izinService.getApprovedLeavesForUser(uid),
        _absensiService.getUserAttendancesInRange(
          userId: uid,
          startDate: startOfYear,
          endDate: endOfYear,
        ),
      ]);

      final allSessions = results[0] as List<ApelSesiModel>;
      final leaves = results[1] as dynamic;
      final attendances = results[2] as List<AbsensiModel>;

      final attMap = <String, AbsensiModel>{};
      for (final a in attendances) {
        attMap[a.sesiId] = a;
      }

      int tHadir = 0;
      int tTerlambat = 0;
      int tIzin = 0;
      int tAlpha = 0;

      final List<MonthStats> mData = List.generate(
        12,
        (i) => MonthStats(month: i + 1),
      );

      for (final s in allSessions) {
        final monthIdx = s.tanggal.toDate().month - 1;
        if (monthIdx < 0 || monthIdx >= 12) continue;

        final att = attMap[s.id];
        final status = AttendanceUtils.resolveLecturerStatusForSession(
          session: s,
          userAbsensi: att,
          approvedLeaves: leaves,
        );

        if (status == AppConstants.statusHadir) {
          mData[monthIdx].hadir++;
          tHadir++;
        } else if (status == AppConstants.statusTerlambat) {
          mData[monthIdx].terlambat++;
          tTerlambat++;
        } else if (status == AppConstants.leaveTypeIzin ||
            status == AppConstants.leaveTypeSakit ||
            status == AppConstants.leaveTypeDinasLuar) {
          mData[monthIdx].izin++;
          tIzin++;
        } else if (status == AppConstants.statusAlpha) {
          mData[monthIdx].alpha++;
          tAlpha++;
        }
      }

      if (mounted) {
        setState(() {
          _totalHadir = tHadir;
          _totalTerlambat = tTerlambat;
          _totalIzin = tIzin;
          _totalAlpha = tAlpha;
          _monthlyData.clear();
          _monthlyData.addAll(mData);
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
    final totalSessions =
        _totalHadir + _totalTerlambat + _totalIzin + _totalAlpha;
    final double attendanceRate = totalSessions > 0
        ? ((_totalHadir + _totalTerlambat) / totalSessions) * 100
        : 0.0;

    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(
        title: const Text('Rekap Tahunan'),
        centerTitle: false,
      ),
      body: SafeArea(
        child: _isLoading
            ? const LoadingView(message: 'Menghitung rekapitulasi tahunan...')
            : RefreshIndicator(
                color: AppConstants.primary,
                onRefresh: _loadYearData,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Year Filter Card
                      _buildYearSelectorCard(),
                      const SizedBox(height: AppConstants.space16),

                      // Attendance Rate Banner
                      _buildRateBanner(attendanceRate, totalSessions),
                      const SizedBox(height: AppConstants.space16),

                      // Bar Chart per Month
                      _buildBarChartCard(),
                      const SizedBox(height: AppConstants.space20),

                      // 4 Total Stat Cards
                      const Text(
                        'Total Akumulasi Kehadiran',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppConstants.textDark,
                        ),
                      ),
                      const SizedBox(height: AppConstants.space12),

                      _buildStatGrid(),
                      const SizedBox(height: AppConstants.space24),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildYearSelectorCard() {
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
              const Icon(Icons.calendar_today,
                  color: AppConstants.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                'Tahun $_selectedYear',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppConstants.textDark,
                ),
              ),
            ],
          ),
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: () {
                  setState(() {
                    _selectedYear--;
                  });
                  _loadYearData();
                },
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: () {
                  setState(() {
                    _selectedYear++;
                  });
                  _loadYearData();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRateBanner(double rate, int total) {
    return Container(
      padding: const EdgeInsets.all(AppConstants.space16),
      decoration: BoxDecoration(
        gradient: AppConstants.headerGradient,
        borderRadius: BorderRadius.circular(AppConstants.radius16),
        boxShadow: AppConstants.cardShadow,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.trending_up,
                color: AppConstants.accent, size: 28),
          ),
          const SizedBox(width: AppConstants.space16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tingkat Kehadiran Kumulatif',
                  style: TextStyle(fontSize: 12, color: Colors.white70),
                ),
                const SizedBox(height: 2),
                Text(
                  '${rate.toStringAsFixed(1)}%',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                Text(
                  'Dari total $total sesi apel yang diselenggarakan',
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBarChartCard() {
    double maxY = 10;
    for (final m in _monthlyData) {
      if (m.total.toDouble() > maxY) {
        maxY = m.total.toDouble();
      }
    }

    return Container(
      padding: const EdgeInsets.all(AppConstants.space16),
      decoration: BoxDecoration(
        color: AppConstants.surface,
        borderRadius: BorderRadius.circular(AppConstants.radius16),
        border: Border.all(color: AppConstants.border),
        boxShadow: AppConstants.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Grafik Kehadiran Per Bulan',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppConstants.textDark,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Distribusi sesi apel setiap bulan (Jan - Des)',
            style: TextStyle(fontSize: 12, color: AppConstants.textMuted),
          ),
          const SizedBox(height: AppConstants.space20),
          SizedBox(
            height: 200,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: maxY + 2,
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final idx = group.x.toInt();
                      if (idx < 0 || idx >= _monthlyData.length) return null;
                      final m = _monthlyData[idx];
                      return BarTooltipItem(
                        '${DateFormat('MMMM', 'id_ID').format(DateTime(_selectedYear, m.month))}\nHadir: ${m.hadir}\nTerlambat: ${m.terlambat}\nAlpha: ${m.alpha}',
                        const TextStyle(color: Colors.white, fontSize: 11),
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx < 0 || idx >= 12) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            DateFormat('MMM', 'id_ID')
                                .format(DateTime(2026, idx + 1))
                                .substring(0, 1),
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: AppConstants.textMuted,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                barGroups: List.generate(12, (index) {
                  final item = _monthlyData.length > index
                      ? _monthlyData[index]
                      : MonthStats(month: index + 1);

                  return BarChartGroupData(
                    x: index,
                    barRods: [
                      BarChartRodData(
                        toY: (item.hadir + item.terlambat).toDouble(),
                        color: AppConstants.primary,
                        width: 12,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatGrid() {
    return GridView.count(
      crossAxisCount: 2,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.5,
      children: [
        StatCard(
          title: 'Total Hadir',
          value: '$_totalHadir',
          icon: Icons.check_circle_outline,
          color: AppConstants.statusHadirColor,
        ),
        StatCard(
          title: 'Total Terlambat',
          value: '$_totalTerlambat',
          icon: Icons.access_time,
          color: AppConstants.statusTerlambatColor,
        ),
        StatCard(
          title: 'Total Izin / Sakit',
          value: '$_totalIzin',
          icon: Icons.assignment_outlined,
          color: AppConstants.statusIzinColor,
        ),
        StatCard(
          title: 'Total Alpha',
          value: '$_totalAlpha',
          icon: Icons.cancel_outlined,
          color: AppConstants.statusAlphaColor,
        ),
      ],
    );
  }
}
