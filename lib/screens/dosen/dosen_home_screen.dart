import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/attendance_utils.dart';
import '../../core/utils/datetime_utils.dart';
import '../../core/utils/location_utils.dart';
import '../../models/absensi_model.dart';
import '../../models/apel_sesi_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/absensi_service.dart';
import '../../services/izin_service.dart';
import '../../services/location_service.dart';
import '../../services/sesi_service.dart';
import '../../widgets/app_button.dart';
import '../../widgets/stat_card.dart';
import '../../widgets/status_badge.dart';

class DosenHomeScreen extends StatefulWidget {
  const DosenHomeScreen({super.key});

  @override
  State<DosenHomeScreen> createState() => _DosenHomeScreenState();
}

class _DosenHomeScreenState extends State<DosenHomeScreen> {
  final SesiService _sesiService = SesiService();
  final AbsensiService _absensiService = AbsensiService();
  final IzinService _izinService = IzinService();
  final LocationService _locationService = LocationService();

  late final Stream<ApelSesiModel?> _todaySessionStream;

  Timer? _clockTimer;
  DateTime _currentTime = DateTime.now();

  Position? _currentPosition;
  bool _isGpsEnabled = false;
  bool _isLocationPermissionGranted = false;
  bool _isCheckingLocation = true;
  String? _locationErrorMessage;

  // Monthly stats
  int _statHadir = 0;
  int _statTerlambat = 0;
  int _statIzin = 0;
  int _statAlpha = 0;
  bool _isLoadingStats = true;

  @override
  void initState() {
    super.initState();
    _todaySessionStream = _sesiService.streamTodaySession();
    _startLiveClock();
    _checkLocation();
    _loadMonthlyStats();
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  void _startLiveClock() {
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _currentTime = DateTime.now();
        });
      }
    });
  }

  Future<void> _checkLocation() async {
    if (mounted) {
      setState(() {
        _isCheckingLocation = true;
      });
    }

    final isServiceEnabled = await _locationService.isLocationServiceEnabled();
    final permission = await _locationService.checkAndRequestPermission();
    if (!mounted) return;

    final hasPermission = permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse;

    if (!isServiceEnabled) {
      setState(() {
        _isGpsEnabled = false;
        _isLocationPermissionGranted = hasPermission;
        _isCheckingLocation = false;
        _locationErrorMessage = 'Layanan GPS pada perangkat Anda belum aktif.';
      });
      return;
    }

    if (!hasPermission) {
      setState(() {
        _isGpsEnabled = true;
        _isLocationPermissionGranted = false;
        _isCheckingLocation = false;
        _locationErrorMessage =
            'Izin lokasi belum diberikan untuk validasi apel.';
      });
      return;
    }

    try {
      final checkResult = await _locationService.getCurrentPositionSafely();
      if (!mounted) return;

      if (checkResult.isSuccess && checkResult.position != null) {
        setState(() {
          _isGpsEnabled = true;
          _isLocationPermissionGranted = true;
          _currentPosition = checkResult.position!;
          _locationErrorMessage = null;
          _isCheckingLocation = false;
        });
      } else {
        setState(() {
          _isGpsEnabled = true;
          _isLocationPermissionGranted = true;
          _locationErrorMessage =
              checkResult.errorMessage ?? 'Gagal membaca koordinat GPS.';
          _isCheckingLocation = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _locationErrorMessage = 'Error GPS: ${e.toString()}';
          _isCheckingLocation = false;
        });
      }
    }
  }

  Future<void> _loadMonthlyStats() async {
    final auth = context.read<AuthProvider>();
    final uid = auth.firebaseUser?.uid;
    if (uid == null) {
      if (mounted) {
        setState(() {
          _isLoadingStats = false;
        });
      }
      return;
    }

    try {
      final now = DateTime.now();
      final startOfMonth = DateTime(now.year, now.month, 1);
      final nextMonth = now.month == 12
          ? DateTime(now.year + 1, 1, 1)
          : DateTime(now.year, now.month + 1, 1);
      final endOfMonth = nextMonth.subtract(const Duration(seconds: 1));

      final results = await Future.wait([
        _sesiService.getSessionsByMonth(now.year, now.month),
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

      final attendanceMap = <String, AbsensiModel>{};
      for (final att in attendances) {
        attendanceMap[att.sesiId] = att;
      }

      int hadir = 0;
      int terlambat = 0;
      int izin = 0;
      int alpha = 0;

      for (final ses in sessions) {
        final att = attendanceMap[ses.id];
        final status = AttendanceUtils.resolveLecturerStatusForSession(
          session: ses,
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
      }

      if (mounted) {
        setState(() {
          _statHadir = hadir;
          _statTerlambat = terlambat;
          _statIzin = izin;
          _statAlpha = alpha;
          _isLoadingStats = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoadingStats = false;
        });
      }
    }
  }

  String _getGreeting() {
    final hour = _currentTime.hour;
    if (hour >= 4 && hour < 11) return 'Selamat Pagi';
    if (hour >= 11 && hour < 15) return 'Selamat Siang';
    if (hour >= 15 && hour < 18) return 'Selamat Sore';
    return 'Selamat Malam';
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.userModel;

    return Scaffold(
      backgroundColor: AppConstants.background,
      body: SafeArea(
        child: RefreshIndicator(
          color: AppConstants.primary,
          onRefresh: () async {
            await _checkLocation();
            await _loadMonthlyStats();
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Header: Greeting, Lecturer Name & Avatar
                _buildHeader(user),
                const SizedBox(height: AppConstants.space20),

                // Live Clock Card
                _buildLiveClockCard(),
                const SizedBox(height: AppConstants.space20),

                // Stream Today's Apel Session
                StreamBuilder<ApelSesiModel?>(
                  stream: _todaySessionStream,
                  builder: (context, snapshot) {
                    final session = snapshot.data;

                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(32.0),
                          child: CircularProgressIndicator(
                            valueColor: AlwaysStoppedAnimation<Color>(
                                AppConstants.primary),
                          ),
                        ),
                      );
                    }

                    if (session == null) {
                      return _buildNoSessionCard();
                    }

                    final double? distanceMeters = _currentPosition != null
                        ? LocationUtils.calculateDistanceMeters(
                            _currentPosition!.latitude,
                            _currentPosition!.longitude,
                            session.latitude,
                            session.longitude,
                          )
                        : null;

                    // Stream user attendance for today's session
                    return StreamBuilder<AbsensiModel?>(
                      stream: user != null
                          ? _absensiService.streamUserSessionAbsensi(
                              session.id, user.uid)
                          : const Stream.empty(),
                      builder: (context, absensiSnap) {
                        final userAbsensi = absensiSnap.data;
                        return _buildSessionSection(
                          session,
                          userAbsensi,
                          distanceMeters,
                        );
                      },
                    );
                  },
                ),

                const SizedBox(height: AppConstants.space24),

                // Monthly Statistics Title
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Rekap Presensi Bulan Ini',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppConstants.textDark,
                      ),
                    ),
                    Text(
                      DateFormat('MMMM yyyy', 'id_ID').format(_currentTime),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppConstants.textMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppConstants.space12),

                // 4 Monthly Stat Cards
                _buildStatCards(),
                const SizedBox(height: AppConstants.space24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(UserModel? user) {
    return Row(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: AppConstants.primaryLight,
            borderRadius: BorderRadius.circular(16),
            border:
                Border.all(color: AppConstants.primary.withValues(alpha: 0.3)),
          ),
          child: const Center(
            child: Icon(
              Icons.person,
              color: AppConstants.primary,
              size: 30,
            ),
          ),
        ),
        const SizedBox(width: AppConstants.space12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_getGreeting()},',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppConstants.textMuted,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                user?.nama.isNotEmpty == true ? user!.nama : 'Dosen Polinela',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppConstants.textDark,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                user?.jurusan.isNotEmpty == true
                    ? user!.jurusan
                    : AppConstants.campusName,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppConstants.textMuted,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLiveClockCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        gradient: AppConstants.headerGradient,
        borderRadius: BorderRadius.circular(AppConstants.radius16),
        boxShadow: [
          BoxShadow(
            color: AppConstants.primary.withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Waktu Sekarang',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${DateFormat('HH:mm:ss').format(_currentTime)} WIB',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.0,
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Icon(
                Icons.calendar_month_outlined,
                color: AppConstants.accent,
                size: 20,
              ),
              const SizedBox(height: 4),
              Text(
                DateTimeUtils.formatFullDate(_currentTime),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSessionSection(
    ApelSesiModel session,
    AbsensiModel? userAbsensi,
    double? distanceMeters,
  ) {
    final state = AttendanceUtils.getSessionState(session, _currentTime);
    final hasAttended = userAbsensi != null;

    final isWithinRadius =
        distanceMeters != null && distanceMeters <= session.radiusMeter;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // GPS State Warnings
        if (!_isGpsEnabled || !_isLocationPermissionGranted)
          _buildGpsDisabledBanner()
        else if (distanceMeters != null && !isWithinRadius && !hasAttended)
          _buildOutsideRadiusBanner(session, distanceMeters),

        const SizedBox(height: AppConstants.space12),

        // Session Card (Apel Hari Ini)
        Container(
          decoration: BoxDecoration(
            color: AppConstants.surface,
            borderRadius: BorderRadius.circular(AppConstants.radius16),
            border: Border.all(color: AppConstants.border),
            boxShadow: AppConstants.cardShadow,
          ),
          padding: const EdgeInsets.all(AppConstants.space16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header: Title & GPS Chip
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppConstants.primaryLight,
                      borderRadius: BorderRadius.circular(AppConstants.radius12),
                    ),
                    child: const Icon(
                      Icons.campaign_outlined,
                      color: AppConstants.primary,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: AppConstants.space12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          session.namaLokasi.isNotEmpty
                              ? session.namaLokasi
                              : 'Apel Pagi Gedung Utama',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppConstants.textDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Radius: ${session.radiusMeter.toStringAsFixed(0)} meter',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppConstants.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _buildGpsChip(distanceMeters, isWithinRadius),
                ],
              ),

              const SizedBox(height: AppConstants.space16),
              const Divider(height: 1),
              const SizedBox(height: AppConstants.space16),

              // 3 Session Times
              Row(
                children: [
                  _buildTimeItem(
                    label: 'Buka',
                    time: DateTimeUtils.formatTimestampTimeShort(session.jamBuka),
                    color: AppConstants.primary,
                    icon: Icons.login,
                  ),
                  _buildVerticalDivider(),
                  _buildTimeItem(
                    label: 'Batas Hadir',
                    time: DateTimeUtils.formatTimestampTimeShort(
                        session.batasTepatWaktu),
                    color: AppConstants.statusTerlambatText,
                    icon: Icons.timer_outlined,
                  ),
                  _buildVerticalDivider(),
                  _buildTimeItem(
                    label: 'Tutup',
                    time: DateTimeUtils.formatTimestampTimeShort(
                        session.jamTutup),
                    color: AppConstants.statusAlphaText,
                    icon: Icons.lock_clock_outlined,
                  ),
                ],
              ),

              const SizedBox(height: AppConstants.space16),

              // Countdown / Session Status Box
              _buildCountdownBox(session, state, userAbsensi),

              const SizedBox(height: AppConstants.space16),

              // Attendance Action Button
              _buildAttendanceButton(
                  session, state, userAbsensi, isWithinRadius),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGpsDisabledBanner() {
    return Container(
      padding: const EdgeInsets.all(AppConstants.space14),
      decoration: BoxDecoration(
        color: AppConstants.statusAlphaBg,
        borderRadius: BorderRadius.circular(AppConstants.radius14),
        border: Border.all(color: AppConstants.statusAlphaBorder),
      ),
      child: Row(
        children: [
          const Icon(Icons.location_off,
              color: AppConstants.statusAlphaColor, size: 24),
          const SizedBox(width: AppConstants.space12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'GPS Belum Aktif',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppConstants.statusAlphaText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _locationErrorMessage ??
                      'Aktifkan GPS & izinkan lokasi untuk presensi.',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppConstants.statusAlphaText,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () async {
              if (!_isGpsEnabled) {
                await _locationService.openLocationSettings();
              } else {
                await _locationService.openAppSettings();
              }
              if (!mounted) return;
              _checkLocation();
            },
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              backgroundColor: AppConstants.statusAlphaColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppConstants.radius8),
              ),
            ),
            child: const Text('Aktifkan', style: TextStyle(fontSize: 11)),
          ),
        ],
      ),
    );
  }

  Widget _buildOutsideRadiusBanner(
      ApelSesiModel session, double distanceMeters) {
    return Container(
      padding: const EdgeInsets.all(AppConstants.space14),
      decoration: BoxDecoration(
        color: AppConstants.statusTerlambatBg,
        borderRadius: BorderRadius.circular(AppConstants.radius14),
        border: Border.all(color: AppConstants.statusTerlambatBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.near_me_disabled_outlined,
              color: AppConstants.statusTerlambatText, size: 24),
          const SizedBox(width: AppConstants.space12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Di Luar Area Apel',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppConstants.statusTerlambatText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Jarak Anda: ${LocationUtils.formatDistance(distanceMeters)} (Maks: ${session.radiusMeter.toStringAsFixed(0)} m). Anda harus berada di lokasi apel untuk melakukan presensi.',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppConstants.statusTerlambatText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGpsChip(double? distanceMeters, bool isWithinRadius) {
    if (_isCheckingLocation) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: AppConstants.softChipBg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 10,
              height: 10,
              child: CircularProgressIndicator(
                strokeWidth: 1.5,
                valueColor: AlwaysStoppedAnimation<Color>(AppConstants.primary),
              ),
            ),
            SizedBox(width: 4),
            Text(
              'Cek GPS...',
              style: TextStyle(
                fontSize: 10,
                color: AppConstants.textMuted,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );
    }

    if (!_isGpsEnabled || !_isLocationPermissionGranted) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: AppConstants.statusAlphaBg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.location_off,
                size: 12, color: AppConstants.statusAlphaText),
            SizedBox(width: 4),
            Text(
              'GPS Mati',
              style: TextStyle(
                fontSize: 10,
                color: AppConstants.statusAlphaText,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );
    }

    if (distanceMeters == null) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isWithinRadius
            ? AppConstants.statusHadirBg
            : AppConstants.statusTerlambatBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isWithinRadius ? Icons.check_circle : Icons.warning_amber_rounded,
            size: 12,
            color: isWithinRadius
                ? AppConstants.statusHadirText
                : AppConstants.statusTerlambatText,
          ),
          const SizedBox(width: 4),
          Text(
            isWithinRadius
                ? '${distanceMeters.toStringAsFixed(0)} m (Aman)'
                : '${LocationUtils.formatDistance(distanceMeters)} (Jauh)',
            style: TextStyle(
              fontSize: 10,
              color: isWithinRadius
                  ? AppConstants.statusHadirText
                  : AppConstants.statusTerlambatText,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCountdownBox(
    ApelSesiModel session,
    String state,
    AbsensiModel? userAbsensi,
  ) {
    if (userAbsensi != null) {
      final statusHadir = AttendanceUtils.deriveAttendanceStatus(
        waktuAbsen: userAbsensi.waktuAbsen,
        batasTepatWaktu: session.batasTepatWaktu,
      );

      return Container(
        padding: const EdgeInsets.all(AppConstants.space12),
        decoration: BoxDecoration(
          color: AppConstants.primaryLight,
          borderRadius: BorderRadius.circular(AppConstants.radius12),
        ),
        child: Row(
          children: [
            const Icon(Icons.check_circle, color: AppConstants.primary),
            const SizedBox(width: AppConstants.space12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Anda Sudah Melakukan Presensi',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppConstants.primaryDark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Dicatat pukul ${DateTimeUtils.formatTimestampTime(userAbsensi.waktuAbsen)} (${userAbsensi.jarakMeter.toStringAsFixed(0)} m dari pusat)',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppConstants.primaryDark,
                    ),
                  ),
                ],
              ),
            ),
            StatusBadge(status: statusHadir),
          ],
        ),
      );
    }

    String countdownText;
    Color boxColor;
    Color textColor;

    switch (state) {
      case AppConstants.sesiBelumBuka:
        countdownText =
            'Apel dibuka dalam: ${DateTimeUtils.getCountdownString(session.jamBuka.toDate())}';
        boxColor = AppConstants.softChipBg;
        textColor = AppConstants.textMuted;
        break;
      case AppConstants.sesiBuka:
        countdownText =
            'Sisa waktu tepat waktu: ${DateTimeUtils.getCountdownString(session.batasTepatWaktu.toDate())}';
        boxColor = AppConstants.primaryLight;
        textColor = AppConstants.primaryDark;
        break;
      case AppConstants.sesiTerlambat:
        countdownText =
            'Status TERLAMBAT! Apel ditutup dalam: ${DateTimeUtils.getCountdownString(session.jamTutup.toDate())}';
        boxColor = AppConstants.statusTerlambatBg;
        textColor = AppConstants.statusTerlambatText;
        break;
      case AppConstants.sesiTutup:
      default:
        countdownText = 'Sesi apel hari ini telah ditutup.';
        boxColor = AppConstants.statusAlphaBg;
        textColor = AppConstants.statusAlphaText;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: boxColor,
        borderRadius: BorderRadius.circular(AppConstants.radius12),
      ),
      child: Center(
        child: Text(
          countdownText,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  Widget _buildAttendanceButton(
    ApelSesiModel session,
    String state,
    AbsensiModel? userAbsensi,
    bool isWithinRadius,
  ) {
    if (userAbsensi != null) {
      return AppButton(
        text: 'Lihat Bukti Presensi',
        icon: Icons.receipt_long_outlined,
        isOutlined: true,
        onPressed: () {
          context.push(
            '/dosen/absen-success',
            extra: {
              'absensi': userAbsensi,
              'session': session,
            },
          );
        },
      );
    }

    final bool isSessionOpen =
        state == AppConstants.sesiBuka || state == AppConstants.sesiTerlambat;

    final bool bypassLocation = AppConstants.debugSkipLocationRadius;
    final bool canCheckIn = isSessionOpen &&
        (bypassLocation ||
            (_isGpsEnabled &&
                _isLocationPermissionGranted &&
                isWithinRadius));

    String buttonText = 'Absen Sekarang';
    if (state == AppConstants.sesiBelumBuka) {
      buttonText =
          'Apel Dibuka Pukul ${DateTimeUtils.formatTimestampTimeShort(session.jamBuka)}';
    } else if (state == AppConstants.sesiTutup) {
      buttonText = 'Sesi Apel Telah Ditutup';
    } else if (!bypassLocation &&
        (!_isGpsEnabled || !_isLocationPermissionGranted)) {
      buttonText = 'Aktifkan GPS Terlebih Dahulu';
    } else if (!bypassLocation && !isWithinRadius) {
      buttonText = 'Di Luar Radius Area Apel';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (bypassLocation && isSessionOpen)
          Container(
            margin: const EdgeInsets.only(bottom: AppConstants.space10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppConstants.statusTerlambatBg,
              borderRadius: BorderRadius.circular(AppConstants.radius8),
              border: Border.all(color: AppConstants.statusTerlambatBorder),
            ),
            child: const Row(
              children: [
                Icon(Icons.bug_report_outlined,
                    size: 16, color: AppConstants.statusTerlambatText),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'MODE DEBUG: lokasi dilewati',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppConstants.statusTerlambatText,
                    ),
                  ),
                ),
              ],
            ),
          ),
        AppButton(
          text: buttonText,
          icon: Icons.camera_front,
          isDanger: state == AppConstants.sesiTerlambat,
          onPressed: canCheckIn
              ? () {
                  context.push(
                    '/dosen/scan-absen',
                    extra: session,
                  );
                }
              : null,
        ),
      ],
    );
  }

  Widget _buildNoSessionCard() {
    return Container(
      padding: const EdgeInsets.all(AppConstants.space24),
      decoration: BoxDecoration(
        color: AppConstants.surface,
        borderRadius: BorderRadius.circular(AppConstants.radius16),
        border: Border.all(color: AppConstants.border),
        boxShadow: AppConstants.cardShadow,
      ),
      child: const Column(
        children: [
          Icon(Icons.event_busy, size: 48, color: AppConstants.textLight),
          SizedBox(height: AppConstants.space12),
          Text(
            'Tidak Ada Jadwal Apel Hari Ini',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppConstants.textDark,
            ),
          ),
          SizedBox(height: AppConstants.space4),
          Text(
            'Jadwal apel pagi akan muncul secara otomatis saat admin membuka sesi.',
            style: TextStyle(
              fontSize: 12,
              color: AppConstants.textMuted,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildStatCards() {
    if (_isLoadingStats) {
      return const SizedBox(
        height: 120,
        child: Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(AppConstants.primary),
          ),
        ),
      );
    }

    return GridView.count(
      crossAxisCount: 2,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.5,
      children: [
        StatCard(
          title: 'Hadir Tepat Waktu',
          value: '$_statHadir',
          icon: Icons.check_circle_outline,
          color: AppConstants.statusHadirColor,
        ),
        StatCard(
          title: 'Terlambat',
          value: '$_statTerlambat',
          icon: Icons.access_time,
          color: AppConstants.statusTerlambatColor,
        ),
        StatCard(
          title: 'Izin / Sakit / Dinas',
          value: '$_statIzin',
          icon: Icons.assignment_outlined,
          color: AppConstants.statusIzinColor,
        ),
        StatCard(
          title: 'Alpha',
          value: '$_statAlpha',
          icon: Icons.cancel_outlined,
          color: AppConstants.statusAlphaColor,
        ),
      ],
    );
  }

  Widget _buildVerticalDivider() {
    return Container(
      height: 36,
      width: 1,
      color: AppConstants.border,
      margin: const EdgeInsets.symmetric(horizontal: 8),
    );
  }

  Widget _buildTimeItem({
    required String label,
    required String time,
    required Color color,
    required IconData icon,
  }) {
    return Expanded(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 12, color: color),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: AppConstants.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            time,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
