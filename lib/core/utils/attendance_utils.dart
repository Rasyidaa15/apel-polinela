import 'package:cloud_firestore/cloud_firestore.dart';
import '../constants/app_constants.dart';
import '../../models/apel_sesi_model.dart';
import '../../models/absensi_model.dart';
import '../../models/izin_model.dart';

class AttendanceUtils {
  AttendanceUtils._();

  /// Derive attendance status from attendance timestamp and session threshold
  /// Returns [AppConstants.statusHadir] if on time or [AppConstants.statusTerlambat] if late
  static String deriveAttendanceStatus({
    required Timestamp waktuAbsen,
    required Timestamp batasTepatWaktu,
  }) {
    if (waktuAbsen.millisecondsSinceEpoch <= batasTepatWaktu.millisecondsSinceEpoch) {
      return AppConstants.statusHadir;
    }
    return AppConstants.statusTerlambat;
  }

  /// Derive current state of an apel session based on reference time (default: DateTime.now())
  /// - Belum buka (before jam_buka)
  /// - Buka (jam_buka..batas_tepat_waktu)
  /// - Terlambat (batas_tepat_waktu..jam_tutup)
  /// - Tutup (after jam_tutup)
  static String getSessionState(ApelSesiModel session, [DateTime? referenceTime]) {
    final now = referenceTime ?? DateTime.now();
    final nowMs = now.millisecondsSinceEpoch;
    final bukaMs = session.jamBuka.millisecondsSinceEpoch;
    final batasMs = session.batasTepatWaktu.millisecondsSinceEpoch;
    final tutupMs = session.jamTutup.millisecondsSinceEpoch;

    if (nowMs < bukaMs) {
      return AppConstants.sesiBelumBuka;
    } else if (nowMs <= batasMs) {
      return AppConstants.sesiBuka;
    } else if (nowMs <= tutupMs) {
      return AppConstants.sesiTerlambat;
    } else {
      return AppConstants.sesiTutup;
    }
  }

  /// Returns user-friendly Indonesian title for session state
  static String getSessionStateLabel(String state) {
    switch (state) {
      case AppConstants.sesiBelumBuka:
        return 'Belum Dibuka';
      case AppConstants.sesiBuka:
        return 'Sedang Berlangsung (Tepat Waktu)';
      case AppConstants.sesiTerlambat:
        return 'Sedang Berlangsung (Terlambat)';
      case AppConstants.sesiTutup:
        return 'Sudah Ditutup';
      default:
        return '-';
    }
  }

  /// Compute attendance status at read-time for a specific lecturer on a specific session.
  /// Used for: History, Monthly recap, Yearly recap, Admin monitoring.
  ///
  /// Returns one of:
  /// - 'hadir' (has absensi doc <= batas)
  /// - 'terlambat' (has absensi doc > batas)
  /// - 'izin' (has approved izin covering session date)
  /// - 'sakit' (has approved sakit covering session date)
  /// - 'dinas_luar' (has approved dinas luar covering session date)
  /// - 'alpha' (session is closed, no absensi, no approved izin)
  /// - 'belum_absen' (session is still open, no absensi yet)
  static String resolveLecturerStatusForSession({
    required ApelSesiModel session,
    required AbsensiModel? userAbsensi,
    required List<IzinModel> approvedLeaves,
    DateTime? referenceTime,
  }) {
    // 1. If lecturer has recorded attendance, derive status from waktuAbsen
    if (userAbsensi != null) {
      return deriveAttendanceStatus(
        waktuAbsen: userAbsensi.waktuAbsen,
        batasTepatWaktu: session.batasTepatWaktu,
      );
    }

    // 2. Check if there's an approved leave that covers session.tanggal
    final sessionDate = session.tanggal.toDate();
    final sessionDay = DateTime(sessionDate.year, sessionDate.month, sessionDate.day);

    for (final izin in approvedLeaves) {
      if (izin.status == AppConstants.izinDisetujui) {
        final start = izin.tanggalMulai.toDate();
        final startDay = DateTime(start.year, start.month, start.day);
        final end = izin.tanggalSelesai.toDate();
        final endDay = DateTime(end.year, end.month, end.day);

        if (!sessionDay.isBefore(startDay) && !sessionDay.isAfter(endDay)) {
          return izin.jenis; // 'izin', 'sakit', or 'dinas_luar'
        }
      }
    }

    // 3. If session is closed, lecturer is computed as Alpha
    final now = referenceTime ?? DateTime.now();
    if (now.isAfter(session.jamTutup.toDate())) {
      return AppConstants.statusAlpha;
    }

    // 4. If session is still open or hasn't started yet, status is "belum_absen"
    return 'belum_absen';
  }
}
