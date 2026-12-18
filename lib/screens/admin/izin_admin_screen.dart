import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/datetime_utils.dart';
import '../../models/izin_model.dart';
import '../../services/izin_service.dart';
import '../../services/log_service.dart';
import '../../widgets/app_button.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_view.dart';
import '../../widgets/status_badge.dart';
import 'admin_helpers.dart';

/// Screen 23-24: Daftar & detail pengajuan izin (detail = bottom sheet)
class IzinAdminScreen extends StatefulWidget {
  const IzinAdminScreen({super.key});

  @override
  State<IzinAdminScreen> createState() => _IzinAdminScreenState();
}

class _IzinAdminScreenState extends State<IzinAdminScreen> {
  final _izinService = IzinService();
  late final Stream<List<IzinModel>> _stream;
  String _filter = AppConstants.izinMenunggu;

  static const _filters = <String, String>{
    AppConstants.izinMenunggu: 'Menunggu',
    AppConstants.izinDisetujui: 'Disetujui',
    AppConstants.izinDitolak: 'Ditolak',
    'semua': 'Semua',
  };

  @override
  void initState() {
    super.initState();
    // Tanpa filter status di query (hindari composite index), disaring di sisi klien.
    _stream = _izinService.streamAllIzin();
  }

  void _openDetail(IzinModel izin) {
    final parentMessenger = ScaffoldMessenger.of(context);
    final adminUid = AdminUi.adminUid(context);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _IzinDetailSheet(
        izin: izin,
        izinService: _izinService,
        adminUid: adminUid,
        parentMessenger: parentMessenger,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(title: const Text('Pengajuan Izin')),
      body: Column(
        children: [
          Container(
            color: AppConstants.surface,
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _filters.entries
                    .map(
                      (e) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(e.value),
                          selected: _filter == e.key,
                          selectedColor: AppConstants.primaryLight,
                          onSelected: (_) => setState(() => _filter = e.key),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<IzinModel>>(
              stream: _stream,
              builder: (context, snap) {
                if (snap.hasError) {
                  return const EmptyState(
                    icon: Icons.error_outline,
                    title: 'Gagal memuat pengajuan',
                    message: 'Periksa koneksi dan aturan Firestore.',
                  );
                }
                if (!snap.hasData) return const LoadingView();
                final list = snap.data!
                    .where((i) => _filter == 'semua' || i.status == _filter)
                    .toList();
                if (list.isEmpty) {
                  return const EmptyState(
                    icon: Icons.assignment_outlined,
                    title: 'Tidak ada pengajuan',
                    message: 'Belum ada pengajuan pada kategori ini.',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final izin = list[i];
                    return InkWell(
                      onTap: () => _openDetail(izin),
                      borderRadius:
                          BorderRadius.circular(AppConstants.radius16),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppConstants.surface,
                          borderRadius:
                              BorderRadius.circular(AppConstants.radius16),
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
                                    izin.namaUser,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600),
                                  ),
                                ),
                                StatusBadge(status: izin.status),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                StatusBadge(status: izin.jenis),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${DateTimeUtils.formatShortDate(izin.tanggalMulai.toDate())} - '
                                    '${DateTimeUtils.formatShortDate(izin.tanggalSelesai.toDate())}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppConstants.textMuted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              izin.alasan,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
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

class _IzinDetailSheet extends StatefulWidget {
  final IzinModel izin;
  final IzinService izinService;
  final String adminUid;
  final ScaffoldMessengerState parentMessenger;

  const _IzinDetailSheet({
    required this.izin,
    required this.izinService,
    required this.adminUid,
    required this.parentMessenger,
  });

  @override
  State<_IzinDetailSheet> createState() => _IzinDetailSheetState();
}

class _IzinDetailSheetState extends State<_IzinDetailSheet> {
  late final TextEditingController _catatanCtrl;
  bool _processing = false;

  @override
  void initState() {
    super.initState();
    _catatanCtrl = TextEditingController(text: widget.izin.catatanAdmin ?? '');
  }

  @override
  void dispose() {
    _catatanCtrl.dispose();
    super.dispose();
  }

  Future<void> _decide(String newStatus) async {
    final catatan = _catatanCtrl.text.trim();
    if (newStatus == AppConstants.izinDitolak && catatan.isEmpty) {
      AdminUi.snack(
        context,
        'Isi catatan sebagai alasan penolakan.',
        error: true,
      );
      return;
    }

    setState(() => _processing = true);

    try {
      await widget.izinService.updateIzinStatus(
        izinId: widget.izin.id,
        newStatus: newStatus,
        adminUid: widget.adminUid,
        catatanAdmin: catatan.isEmpty ? null : catatan,
      );
      await LogService().logAction(
        adminId: widget.adminUid,
        aksi: newStatus == AppConstants.izinDisetujui
            ? 'setujui_izin'
            : 'tolak_izin',
        targetUser: widget.izin.userId,
        keterangan:
            '${AdminUi.jenisLabel(widget.izin.jenis)} ${widget.izin.namaUser} '
            '(${DateTimeUtils.formatShortDate(widget.izin.tanggalMulai.toDate())} - '
            '${DateTimeUtils.formatShortDate(widget.izin.tanggalSelesai.toDate())})',
      );

      if (!mounted) return;
      Navigator.of(context).pop();
      widget.parentMessenger.showSnackBar(
        SnackBar(
          content: Text(
            newStatus == AppConstants.izinDisetujui
                ? 'Pengajuan disetujui.'
                : 'Pengajuan ditolak.',
          ),
          backgroundColor: AppConstants.primary,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _processing = false);
      AdminUi.snack(context, 'Gagal memproses: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final izin = widget.izin;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    izin.namaUser,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                StatusBadge(status: izin.status),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                StatusBadge(status: izin.jenis),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${DateTimeUtils.formatShortDate(izin.tanggalMulai.toDate())} - '
                    '${DateTimeUtils.formatShortDate(izin.tanggalSelesai.toDate())}',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text('Alasan', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(izin.alasan),
            if (izin.lampiranUrl != null && izin.lampiranUrl!.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('Lampiran',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  izin.lampiranUrl!,
                  height: 200,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  loadingBuilder: (c, child, p) => p == null
                      ? child
                      : const SizedBox(height: 200, child: LoadingView()),
                  errorBuilder: (c, e, s) => Container(
                    height: 80,
                    alignment: Alignment.center,
                    color: AppConstants.background,
                    child: const Text('Lampiran tidak dapat ditampilkan'),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            if (izin.isMenunggu) ...[
              TextField(
                controller: _catatanCtrl,
                enabled: !_processing,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Catatan admin (wajib jika menolak)',
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      text: 'Tolak',
                      isOutlined: true,
                      isDanger: true,
                      isLoading: _processing,
                      onPressed: _processing
                          ? null
                          : () => _decide(AppConstants.izinDitolak),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppButton(
                      text: 'Setujui',
                      isLoading: _processing,
                      onPressed: _processing
                          ? null
                          : () => _decide(AppConstants.izinDisetujui),
                    ),
                  ),
                ],
              ),
            ] else ...[
              Text(
                'Diputuskan: ${DateTimeUtils.formatTimestamp(izin.diputuskanAt)}',
                style:
                    const TextStyle(fontSize: 12, color: AppConstants.textMuted),
              ),
              if ((izin.catatanAdmin ?? '').isNotEmpty) ...[
                const SizedBox(height: 4),
                Text('Catatan: ${izin.catatanAdmin}'),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
