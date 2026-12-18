import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/attendance_utils.dart';
import '../../models/absensi_model.dart';
import '../../models/apel_sesi_model.dart';
import '../../models/izin_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/absensi_service.dart';
import '../../services/izin_service.dart';
import '../../services/user_service.dart';
import '../../widgets/loading_view.dart';

/// Kumpulan helper UI kecil yang dipakai semua layar admin.
class AdminUi {
  AdminUi._();

  static String adminUid(BuildContext context) =>
      context.read<AuthProvider>().firebaseUser?.uid ?? '';

  static void snack(BuildContext context, String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            error ? AppConstants.statusAlphaColor : AppConstants.primary,
      ),
    );
  }

  static Future<bool> confirm(
    BuildContext context, {
    required String title,
    required String message,
    String confirmText = 'Ya',
    bool danger = false,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: danger
                  ? AppConstants.statusAlphaColor
                  : AppConstants.primary,
              foregroundColor: Colors.white,
            ),
            child: Text(confirmText),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  static String jenisLabel(String jenis) {
    switch (jenis) {
      case AppConstants.leaveTypeIzin:
        return 'Izin';
      case AppConstants.leaveTypeSakit:
        return 'Sakit';
      case AppConstants.leaveTypeDinasLuar:
        return 'Dinas Luar';
      default:
        return jenis;
    }
  }

  static String aksiLabel(String aksi) {
    switch (aksi) {
      case 'buat_sesi':
        return 'Membuat sesi apel';
      case 'ubah_sesi':
        return 'Mengubah sesi apel';
      case 'hapus_sesi':
        return 'Menghapus sesi apel';
      case 'setujui_izin':
        return 'Menyetujui izin';
      case 'tolak_izin':
        return 'Menolak izin';
      case 'reset_wajah':
        return 'Reset data wajah';
      case 'reset_perangkat':
        return 'Reset perangkat';
      case 'reset_wajah_dan_perangkat':
        return 'Reset wajah & perangkat';
      case 'nonaktifkan_akun':
        return 'Menonaktifkan akun';
      case 'aktifkan_akun':
        return 'Mengaktifkan akun';
      case 'absen_manual':
        return 'Absen manual';
      default:
        return aksi;
    }
  }

  /// Status "izin" gabungan untuk hitungan ringkasan.
  static bool isLeaveStatus(String status) =>
      status == AppConstants.leaveTypeIzin ||
      status == AppConstants.leaveTypeSakit ||
      status == AppConstants.leaveTypeDinasLuar;

  static String csvCell(String value) {
    final escaped = value.replaceAll('"', '""');
    return '"$escaped"';
  }
}

/// Satu baris status dosen pada sebuah sesi apel.
class DosenStatusRow {
  final UserModel user;
  final AbsensiModel? absensi;
  final String status;

  const DosenStatusRow({
    required this.user,
    required this.absensi,
    required this.status,
  });
}

/// Menggabungkan 3 stream (dosen, absensi sesi, izin) menjadi daftar status
/// dosen untuk satu sesi. Status dihitung saat dibaca (bukan disimpan).
class SessionStatusBuilder extends StatefulWidget {
  final ApelSesiModel sesi;
  final Widget Function(BuildContext context, List<DosenStatusRow> rows) builder;

  const SessionStatusBuilder({
    super.key,
    required this.sesi,
    required this.builder,
  });

  @override
  State<SessionStatusBuilder> createState() => _SessionStatusBuilderState();
}

class _SessionStatusBuilderState extends State<SessionStatusBuilder> {
  late final Stream<List<UserModel>> _dosenStream;
  late final Stream<List<AbsensiModel>> _absensiStream;
  late final Stream<List<IzinModel>> _izinStream;

  @override
  void initState() {
    super.initState();
    _dosenStream = UserService().streamAllDosen();
    _absensiStream = AbsensiService().streamSessionAttendances(widget.sesi.id);
    _izinStream = IzinService().streamAllIzin();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<UserModel>>(
      stream: _dosenStream,
      builder: (context, dosenSnap) {
        return StreamBuilder<List<AbsensiModel>>(
          stream: _absensiStream,
          builder: (context, absSnap) {
            return StreamBuilder<List<IzinModel>>(
              stream: _izinStream,
              builder: (context, izinSnap) {
                if (dosenSnap.hasError || absSnap.hasError || izinSnap.hasError) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Gagal memuat data. Periksa koneksi dan aturan Firestore.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                if (!dosenSnap.hasData || !absSnap.hasData || !izinSnap.hasData) {
                  return const LoadingView(message: 'Memuat data...');
                }

                final absensiByUser = <String, AbsensiModel>{
                  for (final a in absSnap.data!) a.userId: a,
                };
                final approved = izinSnap.data!
                    .where((i) => i.status == AppConstants.izinDisetujui)
                    .toList();

                final rows = dosenSnap.data!
                    .where((u) => u.isActive)
                    .map((u) {
                      final status = AttendanceUtils.resolveLecturerStatusForSession(
                        session: widget.sesi,
                        userAbsensi: absensiByUser[u.uid],
                        approvedLeaves:
                            approved.where((i) => i.userId == u.uid).toList(),
                      );
                      return DosenStatusRow(
                        user: u,
                        absensi: absensiByUser[u.uid],
                        status: status,
                      );
                    })
                    .toList()
                  ..sort((a, b) => a.user.nama.toLowerCase().compareTo(b.user.nama.toLowerCase()));

                return widget.builder(context, rows);
              },
            );
          },
        );
      },
    );
  }
}
