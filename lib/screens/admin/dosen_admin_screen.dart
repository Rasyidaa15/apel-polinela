import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/datetime_utils.dart';
import '../../models/user_model.dart';
import '../../services/log_service.dart';
import '../../services/user_service.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_view.dart';
import '../../widgets/status_badge.dart';
import 'admin_helpers.dart';

/// Screen 25-26: Daftar dosen & detail (detail = bottom sheet)
class DosenAdminScreen extends StatefulWidget {
  const DosenAdminScreen({super.key});

  @override
  State<DosenAdminScreen> createState() => _DosenAdminScreenState();
}

class _DosenAdminScreenState extends State<DosenAdminScreen> {
  final _userService = UserService();
  late final Stream<List<UserModel>> _stream;
  String _query = '';
  String? _jurusan;

  @override
  void initState() {
    super.initState();
    _stream = _userService.streamAllDosen();
  }

  Future<void> _runAction({
    required UserModel user,
    required String title,
    required String message,
    required String aksi,
    required String keterangan,
    required Future<void> Function() action,
    required String successMessage,
    bool danger = true,
  }) async {
    final ok = await AdminUi.confirm(
      context,
      title: title,
      message: message,
      confirmText: 'Lanjutkan',
      danger: danger,
    );
    if (!ok || !mounted) return;
    final adminUid = AdminUi.adminUid(context);
    try {
      await action();
      await LogService().logAction(
        adminId: adminUid,
        aksi: aksi,
        targetUser: user.uid,
        keterangan: keterangan,
      );
      if (mounted) AdminUi.snack(context, successMessage);
    } catch (e) {
      if (mounted) AdminUi.snack(context, 'Gagal: $e', error: true);
    }
  }

  void _openDetail(UserModel user) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      user.nama,
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                  ),
                  StatusBadge(status: user.statusAkun),
                ],
              ),
              const SizedBox(height: 12),
              _info('NIDN/NIP', user.nidnNip),
              _info('Email', user.email),
              _info('Jurusan', user.jurusan),
              _info(
                'Data wajah',
                user.isFaceRegistered
                    ? 'Terdaftar (${DateTimeUtils.formatTimestamp(user.faceRegisteredAt)})'
                    : 'Belum terdaftar',
              ),
              _info('Perangkat', user.hasRegisteredDevice ? 'Terikat' : 'Belum terikat'),
              const Divider(height: 28),
              _actionTile(
                icon: Icons.edit_note,
                label: 'Catat absen manual',
                onTap: () {
                  Navigator.pop(ctx);
                  context.push('/admin/absen-manual', extra: user.uid);
                },
              ),
              if (user.isFaceRegistered || user.hasRegisteredDevice)
                _actionTile(
                  icon: Icons.restart_alt,
                  label: 'Reset Wajah & Perangkat',
                  color: AppConstants.primaryDark,
                  onTap: () {
                    Navigator.pop(ctx);
                    _runAction(
                      user: user,
                      title: 'Reset Wajah & Perangkat',
                      message:
                          'Menghapus data wajah dan ikatan perangkat ${user.nama} sekaligus. '
                          'Gunakan opsi ini jika dosen berganti/pindah HP atau mengalami kendala daftar ulang. Lanjutkan?',
                      aksi: 'reset_wajah_dan_perangkat',
                      keterangan: 'Reset wajah & perangkat ${user.nama}',
                      action: () => _userService.resetFaceAndDevice(user.uid),
                      successMessage: 'Data wajah dan perangkat berhasil direset.',
                    );
                  },
                ),
              if (user.isFaceRegistered)
                _actionTile(
                  icon: Icons.face_retouching_off,
                  label: 'Reset data wajah',
                  onTap: () {
                    Navigator.pop(ctx);
                    _runAction(
                      user: user,
                      title: 'Reset Data Wajah',
                      message:
                          '${user.nama} harus mendaftarkan wajah ulang sebelum bisa presensi.\n\n'
                          'Catatan: Jika dosen pindah ke HP baru, gunakan "Reset Wajah & Perangkat" agar perangkat baru dapat didaftarkan. Lanjutkan?',
                      aksi: 'reset_wajah',
                      keterangan: 'Reset wajah ${user.nama}',
                      action: () => _userService.resetFace(user.uid),
                      successMessage: 'Data wajah direset.',
                    );
                  },
                ),
              if (user.hasRegisteredDevice)
                _actionTile(
                  icon: Icons.phonelink_erase,
                  label: 'Reset perangkat',
                  onTap: () {
                    Navigator.pop(ctx);
                    _runAction(
                      user: user,
                      title: 'Reset Perangkat',
                      message:
                          '${user.nama} dapat mengikat perangkat baru saat registrasi wajah berikutnya.\n\n'
                          'Catatan: Jika pindah ke HP baru, biasanya perlu "Reset Wajah & Perangkat" agar wajah dapat didaftarkan ulang di HP baru. Lanjutkan?',
                      aksi: 'reset_perangkat',
                      keterangan: 'Reset perangkat ${user.nama}',
                      action: () => _userService.resetDevice(user.uid),
                      successMessage: 'Perangkat direset.',
                    );
                  },
                ),
              if (user.isActive)
                _actionTile(
                  icon: Icons.block,
                  label: 'Nonaktifkan akun',
                  color: AppConstants.statusAlphaColor,
                  onTap: () {
                    Navigator.pop(ctx);
                    _runAction(
                      user: user,
                      title: 'Nonaktifkan Akun',
                      message:
                          '${user.nama} tidak akan bisa presensi dan tidak dihitung dalam monitoring. Lanjutkan?',
                      aksi: 'nonaktifkan_akun',
                      keterangan: 'Nonaktifkan akun ${user.nama}',
                      action: () => _userService.updateAccountStatus(
                        user.uid,
                        AppConstants.statusNonaktif,
                      ),
                      successMessage: 'Akun dinonaktifkan.',
                    );
                  },
                )
              else
                _actionTile(
                  icon: Icons.check_circle_outline,
                  label: 'Aktifkan akun',
                  onTap: () {
                    Navigator.pop(ctx);
                    _runAction(
                      user: user,
                      title: 'Aktifkan Akun',
                      message: 'Aktifkan kembali akun ${user.nama}?',
                      aksi: 'aktifkan_akun',
                      keterangan: 'Aktifkan akun ${user.nama}',
                      action: () => _userService.updateAccountStatus(
                        user.uid,
                        AppConstants.statusAktif,
                      ),
                      successMessage: 'Akun diaktifkan.',
                      danger: false,
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _info(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 96,
              child: Text(
                label,
                style: const TextStyle(fontSize: 13, color: AppConstants.textMuted),
              ),
            ),
            Expanded(child: Text(value.isEmpty ? '-' : value)),
          ],
        ),
      );

  Widget _actionTile({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color color = AppConstants.textDark,
  }) =>
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon, color: color),
        title: Text(label, style: TextStyle(color: color)),
        onTap: onTap,
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(title: const Text('Daftar Dosen')),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              children: [
                TextField(
                  onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                  decoration: const InputDecoration(
                    hintText: 'Cari nama, NIDN/NIP, atau email',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String?>(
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
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<List<UserModel>>(
              stream: _stream,
              builder: (context, snap) {
                if (snap.hasError) {
                  return const EmptyState(
                    icon: Icons.error_outline,
                    title: 'Gagal memuat dosen',
                    message: 'Periksa koneksi dan aturan Firestore.',
                  );
                }
                if (!snap.hasData) return const LoadingView();
                final list = snap.data!.where((u) {
                  if (_jurusan != null && u.jurusan != _jurusan) return false;
                  if (_query.isEmpty) return true;
                  return u.nama.toLowerCase().contains(_query) ||
                      u.nidnNip.toLowerCase().contains(_query) ||
                      u.email.toLowerCase().contains(_query);
                }).toList()
                  ..sort((a, b) => a.nama.toLowerCase().compareTo(b.nama.toLowerCase()));

                if (list.isEmpty) {
                  return const EmptyState(
                    icon: Icons.person_search,
                    title: 'Dosen tidak ditemukan',
                    message: 'Coba ubah kata kunci atau filter jurusan.',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final u = list[i];
                    return InkWell(
                      onTap: () => _openDetail(u),
                      borderRadius: BorderRadius.circular(AppConstants.radius16),
                      child: Container(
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
                                    u.nama,
                                    style: const TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${u.nidnNip}  •  ${u.jurusan}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppConstants.textMuted,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    u.isFaceRegistered
                                        ? 'Wajah terdaftar'
                                        : 'Wajah belum terdaftar',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: u.isFaceRegistered
                                          ? AppConstants.primary
                                          : AppConstants.statusTerlambatText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            StatusBadge(status: u.statusAkun),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
