import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/datetime_utils.dart';
import '../../models/apel_sesi_model.dart';
import '../../models/user_model.dart';
import '../../services/absensi_service.dart';
import '../../services/log_service.dart';
import '../../services/sesi_service.dart';
import '../../services/user_service.dart';
import '../../widgets/app_button.dart';
import '../../widgets/loading_view.dart';
import 'admin_helpers.dart';

/// Screen 27: Catat Absen Manual (oleh admin, wajib disertai alasan)
class AbsenManualScreen extends StatefulWidget {
  /// UID dosen yang sudah dipilih sebelumnya (opsional).
  final String? preselectedUserId;

  const AbsenManualScreen({super.key, this.preselectedUserId});

  @override
  State<AbsenManualScreen> createState() => _AbsenManualScreenState();
}

class _AbsenManualScreenState extends State<AbsenManualScreen> {
  final _formKey = GlobalKey<FormState>();
  final _alasanCtrl = TextEditingController();

  List<ApelSesiModel> _sesiList = [];
  List<UserModel> _dosenList = [];
  ApelSesiModel? _sesi;
  UserModel? _dosen;
  bool _tepatWaktu = true;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _alasanCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final now = DateTime.now();
      // Sesi bulan ini dan bulan lalu (cukup untuk koreksi presensi terbaru)
      final prev = DateTime(now.year, now.month - 1, 1);
      final sesiService = SesiService();
      final results = await Future.wait([
        sesiService.getSessionsByMonth(prev.year, prev.month),
        sesiService.getSessionsByMonth(now.year, now.month),
        UserService().getAllDosen(),
      ]);
      final sesi = <ApelSesiModel>[
        ...(results[0] as List<ApelSesiModel>),
        ...(results[1] as List<ApelSesiModel>),
      ]..sort((a, b) => b.tanggal.compareTo(a.tanggal));
      final dosen = (results[2] as List<UserModel>)
          .where((u) => u.isActive)
          .toList()
        ..sort((a, b) => a.nama.toLowerCase().compareTo(b.nama.toLowerCase()));

      ApelSesiModel? defaultSesi;
      for (final s in sesi) {
        if (DateTimeUtils.isSameDay(s.tanggal.toDate(), now)) {
          defaultSesi = s;
          break;
        }
      }
      defaultSesi ??= sesi.isNotEmpty ? sesi.first : null;

      UserModel? pre;
      if (widget.preselectedUserId != null) {
        for (final u in dosen) {
          if (u.uid == widget.preselectedUserId) pre = u;
        }
      }

      if (!mounted) return;
      setState(() {
        _sesiList = sesi;
        _dosenList = dosen;
        _sesi = defaultSesi;
        _dosen = pre;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      AdminUi.snack(context, 'Gagal memuat data: $e', error: true);
    }
  }

  Future<void> _pickDosen() async {
    final picked = await showModalBottomSheet<UserModel>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _DosenPicker(dosen: _dosenList),
    );
    if (picked != null && mounted) setState(() => _dosen = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final sesi = _sesi;
    final dosen = _dosen;
    if (sesi == null) {
      AdminUi.snack(context, 'Pilih sesi apel terlebih dahulu.', error: true);
      return;
    }
    if (dosen == null) {
      AdminUi.snack(context, 'Pilih dosen terlebih dahulu.', error: true);
      return;
    }

    final ok = await AdminUi.confirm(
      context,
      title: 'Catat Absen Manual',
      message:
          'Catat ${dosen.nama} sebagai ${_tepatWaktu ? 'hadir tepat waktu' : 'terlambat'} '
          'pada sesi ${DateTimeUtils.formatShortDate(sesi.tanggal.toDate())}? '
          'Catatan tidak dapat diubah setelah disimpan.',
      confirmText: 'Simpan',
    );
    if (!ok || !mounted) return;

    setState(() => _saving = true);
    final adminUid = AdminUi.adminUid(context);
    final alasan = _alasanCtrl.text.trim();
    try {
      await AbsensiService().submitManualAttendance(
        sesiId: sesi.id,
        userId: dosen.uid,
        sessionDate: sesi.tanggal,
        adminUid: adminUid,
        alasanManual: alasan,
        // Tepat waktu: pakai jam buka sesi. Terlambat: waktu server saat ini.
        waktuAbsen: _tepatWaktu ? sesi.jamBuka : null,
      );
      await LogService().logAction(
        adminId: adminUid,
        aksi: 'absen_manual',
        targetUser: dosen.uid,
        keterangan:
            '${dosen.nama} - ${DateTimeUtils.formatShortDate(sesi.tanggal.toDate())} '
            '(${_tepatWaktu ? 'tepat waktu' : 'terlambat'}): $alasan',
      );
      if (!mounted) return;
      AdminUi.snack(context, 'Absen manual berhasil dicatat.');
      context.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      AdminUi.snack(context, e.toString().replaceFirst('Exception: ', ''), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(title: const Text('Catat Absen Manual')),
      body: _loading
          ? const LoadingView(message: 'Memuat data...')
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(AppConstants.space16),
                children: [
                  const Text(
                    'Sesi Apel',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    key: ValueKey(_sesi?.id),
                    initialValue: _sesi?.id,
                    isExpanded: true,
                    hint: const Text('Pilih sesi'),
                    items: _sesiList
                        .map(
                          (s) => DropdownMenuItem<String>(
                            value: s.id,
                            child: Text(
                              DateTimeUtils.formatFullDate(s.tanggal.toDate()),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (id) => setState(
                      () => _sesi = _sesiList.firstWhere((s) => s.id == id),
                    ),
                  ),
                  const SizedBox(height: AppConstants.space16),
                  const Text(
                    'Dosen',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: _pickDosen,
                    borderRadius: BorderRadius.circular(AppConstants.radius12),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(AppConstants.radius12),
                        border: Border.all(color: AppConstants.border),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.person_outline, color: AppConstants.textMuted),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _dosen == null
                                  ? 'Pilih dosen'
                                  : '${_dosen!.nama} (${_dosen!.nidnNip})',
                              style: TextStyle(
                                color: _dosen == null
                                    ? AppConstants.textMuted
                                    : AppConstants.textDark,
                              ),
                            ),
                          ),
                          const Icon(Icons.arrow_drop_down),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppConstants.space16),
                  const Text(
                    'Status Kehadiran',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, label: Text('Tepat waktu')),
                      ButtonSegment(value: false, label: Text('Terlambat')),
                    ],
                    selected: {_tepatWaktu},
                    onSelectionChanged: (s) => setState(() => _tepatWaktu = s.first),
                  ),
                  const SizedBox(height: AppConstants.space16),
                  const Text(
                    'Alasan (wajib)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _alasanCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      hintText: 'Contoh: HP rusak, kamera tidak berfungsi, GPS bermasalah',
                    ),
                    validator: (v) => (v == null || v.trim().length < 5)
                        ? 'Alasan minimal 5 karakter'
                        : null,
                  ),
                  const SizedBox(height: AppConstants.space24),
                  AppButton(
                    text: 'Simpan Absen Manual',
                    icon: Icons.save_outlined,
                    isLoading: _saving,
                    onPressed: _save,
                  ),
                ],
              ),
            ),
    );
  }
}

class _DosenPicker extends StatefulWidget {
  final List<UserModel> dosen;

  const _DosenPicker({required this.dosen});

  @override
  State<_DosenPicker> createState() => _DosenPickerState();
}

class _DosenPickerState extends State<_DosenPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final list = widget.dosen
        .where((u) =>
            _q.isEmpty ||
            u.nama.toLowerCase().contains(_q) ||
            u.nidnNip.toLowerCase().contains(_q))
        .toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                autofocus: false,
                onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
                decoration: const InputDecoration(
                  hintText: 'Cari nama atau NIDN/NIP',
                  prefixIcon: Icon(Icons.search),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: list.isEmpty
                  ? const Center(child: Text('Dosen tidak ditemukan'))
                  : ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (context, i) => ListTile(
                        title: Text(list[i].nama),
                        subtitle: Text('${list[i].nidnNip}  •  ${list[i].jurusan}'),
                        onTap: () => Navigator.pop(context, list[i]),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
