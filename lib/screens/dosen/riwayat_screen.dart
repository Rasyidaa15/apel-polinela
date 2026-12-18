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

class RiwayatItemData {
  final ApelSesiModel session;
  final AbsensiModel? absensi;
  final String status;

  RiwayatItemData({
    required this.session,
    this.absensi,
    required this.status,
  });
}

class RiwayatScreen extends StatefulWidget {
  const RiwayatScreen({super.key});

  @override
  State<RiwayatScreen> createState() => _RiwayatScreenState();
}

class _RiwayatScreenState extends State<RiwayatScreen> {
  final SesiService _sesiService = SesiService();
  final AbsensiService _absensiService = AbsensiService();
  final IzinService _izinService = IzinService();

  late int _selectedYear;
  late int _selectedMonth;

  bool _isLoading = true;
  List<RiwayatItemData> _items = [];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedYear = now.year;
    _selectedMonth = now.month;
    _loadHistory();
  }

  Future<void> _loadHistory() async {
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
      final sessions = await _sesiService.getSessionsByMonth(_selectedYear, _selectedMonth);
      final leaves = await _izinService.getApprovedLeavesForUser(uid);

      final startOfMonth = DateTime(_selectedYear, _selectedMonth, 1);
      final nextMonth = _selectedMonth == 12
          ? DateTime(_selectedYear + 1, 1, 1)
          : DateTime(_selectedYear, _selectedMonth + 1, 1);
      final endOfMonth = nextMonth.subtract(const Duration(seconds: 1));
      final attendances = await _absensiService.getUserAttendancesInRange(
        userId: uid,
        startDate: startOfMonth,
        endDate: endOfMonth,
      );

      final attMap = <String, AbsensiModel>{};
      for (final a in attendances) {
        attMap[a.sesiId] = a;
      }

      final List<RiwayatItemData> list = [];
      for (final s in sessions) {
        final att = attMap[s.id];
        final status = AttendanceUtils.resolveLecturerStatusForSession(
          session: s,
          userAbsensi: att,
          approvedLeaves: leaves,
        );

        list.add(RiwayatItemData(
          session: s,
          absensi: att,
          status: status,
        ));
      }

      // Sort newest first
      list.sort((a, b) => b.session.tanggal.compareTo(a.session.tanggal));

      if (mounted) {
        setState(() {
          _items = list;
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
    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(
        title: const Text('Riwayat Apel'),
        centerTitle: false,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Month & Year Filter Bar
            _buildFilterBar(),

            // Content List / Loading / Empty
            Expanded(
              child: _isLoading
                  ? const LoadingView(message: 'Memuat riwayat kehadiran...')
                  : _items.isEmpty
                      ? const EmptyState(
                          icon: Icons.history,
                          title: 'Belum Ada Riwayat Apel',
                          message: 'Tidak ada catatan apel atau jadwal apel pada bulan ini.',
                        )
                      : RefreshIndicator(
                          color: AppConstants.primary,
                          onRefresh: _loadHistory,
                          child: ListView.separated(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                            itemCount: _items.length,
                            separatorBuilder: (_, index) => const SizedBox(height: AppConstants.space12),
                            itemBuilder: (context, index) {
                              final item = _items[index];
                              return _buildRiwayatCard(item);
                            },
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterBar() {
    return Container(
      color: AppConstants.surface,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const Icon(Icons.calendar_today, size: 16, color: AppConstants.primary),
              const SizedBox(width: 8),
              Text(
                DateFormat('MMMM yyyy', 'id_ID').format(DateTime(_selectedYear, _selectedMonth)),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppConstants.textDark,
                ),
              ),
            ],
          ),
          OutlinedButton.icon(
            onPressed: _showMonthPicker,
            icon: const Icon(Icons.filter_list, size: 16),
            label: const Text('Ubah Bulan', style: TextStyle(fontSize: 12)),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              side: const BorderSide(color: AppConstants.border),
              foregroundColor: AppConstants.textDark,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppConstants.radius12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showMonthPicker() {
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
                  'Pilih Bulan & Tahun',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppConstants.textDark,
                  ),
                ),
                const SizedBox(height: AppConstants.space16),
                SizedBox(
                  height: 220,
                  child: GridView.builder(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      childAspectRatio: 2.2,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                    ),
                    itemCount: 12,
                    itemBuilder: (context, i) {
                      final monthIndex = i + 1;
                      final isSelected = monthIndex == _selectedMonth;
                      final monthName = DateFormat('MMM', 'id_ID').format(DateTime(2026, monthIndex));

                      return InkWell(
                        onTap: () {
                          Navigator.pop(context);
                          setState(() {
                            _selectedMonth = monthIndex;
                          });
                          _loadHistory();
                        },
                        borderRadius: BorderRadius.circular(AppConstants.radius12),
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
                            monthName,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                              color: isSelected ? Colors.white : AppConstants.textDark,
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

  Widget _buildRiwayatCard(RiwayatItemData item) {
    final s = item.session;
    final a = item.absensi;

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
          // Header: Date & Status Badge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                DateTimeUtils.formatTimestampDate(s.tanggal),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppConstants.textDark,
                ),
              ),
              StatusBadge(status: item.status),
            ],
          ),
          const SizedBox(height: AppConstants.space8),
          const Divider(height: 1),
          const SizedBox(height: AppConstants.space10),

          // Location
          Row(
            children: [
              const Icon(Icons.location_on_outlined, size: 15, color: AppConstants.textMuted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  s.namaLokasi.isNotEmpty ? s.namaLokasi : 'Lapangan Gedung Utama',
                  style: const TextStyle(fontSize: 12, color: AppConstants.textMuted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),

          // Time info
          Row(
            children: [
              const Icon(Icons.access_time, size: 15, color: AppConstants.textMuted),
              const SizedBox(width: 6),
              Text(
                a != null
                    ? 'Waktu Absen: ${DateTimeUtils.formatTimestampTime(a.waktuAbsen)}'
                    : 'Batas Hadir: ${DateTimeUtils.formatTimestampTimeShort(s.batasTepatWaktu)}',
                style: TextStyle(
                  fontSize: 12,
                  color: a != null ? AppConstants.textDark : AppConstants.textMuted,
                  fontWeight: a != null ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
              if (a != null) ...[
                const Spacer(),
                Text(
                  '${a.jarakMeter.toStringAsFixed(0)} m',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppConstants.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
