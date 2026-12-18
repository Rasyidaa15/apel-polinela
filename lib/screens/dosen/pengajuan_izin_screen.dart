import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/datetime_utils.dart';
import '../../models/izin_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/izin_service.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_view.dart';
import '../../widgets/status_badge.dart';

class PengajuanIzinScreen extends StatefulWidget {
  const PengajuanIzinScreen({super.key});

  @override
  State<PengajuanIzinScreen> createState() => _PengajuanIzinScreenState();
}

class _PengajuanIzinScreenState extends State<PengajuanIzinScreen> {
  final IzinService _izinService = IzinService();

  void _showFormDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const _FormIzinSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final uid = auth.firebaseUser?.uid;

    if (uid == null) {
      return const Scaffold(
        body: Center(child: Text('Sesi tidak valid')),
      );
    }

    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(
        title: const Text('Pengajuan Izin Apel'),
        centerTitle: false,
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Ajukan Izin'),
        onPressed: _showFormDialog,
      ),
      body: SafeArea(
        child: StreamBuilder<List<IzinModel>>(
          stream: _izinService.streamUserIzin(uid),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const LoadingView(message: 'Memuat riwayat pengajuan izin...');
            }

            final list = snapshot.data ?? [];
            if (list.isEmpty) {
              return const EmptyState(
                icon: Icons.assignment_turned_in_outlined,
                title: 'Belum Ada Pengajuan Izin',
                message: 'Klik tombol "Ajukan Izin" jika Anda berhalangan hadir apel karena sakit, izin, atau tugas dinas luar.',
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppConstants.space12),
              itemBuilder: (context, index) {
                final item = list[index];
                return _buildIzinCard(item);
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildIzinCard(IzinModel item) {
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
          // Header: Jenis Izin & Status Badge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              StatusBadge(status: item.jenis),
              StatusBadge(status: item.status),
            ],
          ),
          const SizedBox(height: AppConstants.space12),

          // Date Range
          Row(
            children: [
              const Icon(Icons.date_range, size: 16, color: AppConstants.primary),
              const SizedBox(width: 8),
              Text(
                '${DateTimeUtils.formatShortDate(item.tanggalMulai.toDate())} - ${DateTimeUtils.formatShortDate(item.tanggalSelesai.toDate())}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppConstants.textDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Reason
          Text(
            item.alasan,
            style: const TextStyle(
              fontSize: 12,
              color: AppConstants.textMuted,
              height: 1.4,
            ),
          ),

          // Attachment indicator (if any)
          if (item.lampiranUrl != null && item.lampiranUrl!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.attach_file, size: 14, color: AppConstants.primary),
                const SizedBox(width: 4),
                const Text(
                  'Lampiran berkas disertakan',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppConstants.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],

          // Admin notes if decided
          if (item.catatanAdmin != null && item.catatanAdmin!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppConstants.softChipBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.admin_panel_settings_outlined, size: 16, color: AppConstants.textMuted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Catatan Admin: ${item.catatanAdmin}',
                      style: const TextStyle(fontSize: 11, color: AppConstants.textDark),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FormIzinSheet extends StatefulWidget {
  const _FormIzinSheet();

  @override
  State<_FormIzinSheet> createState() => _FormIzinSheetState();
}

class _FormIzinSheetState extends State<_FormIzinSheet> {
  final _formKey = GlobalKey<FormState>();
  final _alasanController = TextEditingController();
  final IzinService _izinService = IzinService();
  final ImagePicker _picker = ImagePicker();

  String _jenisIzin = AppConstants.leaveTypeIzin;
  DateTime _tanggalMulai = DateTime.now();
  DateTime _tanggalSelesai = DateTime.now();
  File? _lampiranFile;
  bool _isLoading = false;

  @override
  void dispose() {
    _alasanController.dispose();
    super.dispose();
  }

  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now().add(const Duration(days: 90)),
      initialDateRange: DateTimeRange(start: _tanggalMulai, end: _tanggalSelesai),
    );

    if (picked != null && mounted) {
      setState(() {
        _tanggalMulai = picked.start;
        _tanggalSelesai = picked.end;
      });
    }
  }

  Future<void> _pickImage() async {
    final image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );

    if (image != null && mounted) {
      setState(() {
        _lampiranFile = File(image.path);
      });
    }
  }

  Future<void> _handleSubmit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final auth = context.read<AuthProvider>();
    final user = auth.userModel;
    if (user == null) return;

    final messenger = ScaffoldMessenger.of(context);

    setState(() {
      _isLoading = true;
    });

    try {
      String? lampiranUrl;
      if (_lampiranFile != null) {
        lampiranUrl = await _izinService.uploadLampiran(_lampiranFile!, user.uid);
      }

      final newIzin = IzinModel(
        id: '',
        userId: user.uid,
        namaUser: user.nama,
        jenis: _jenisIzin,
        tanggalMulai: Timestamp.fromDate(DateTime(_tanggalMulai.year, _tanggalMulai.month, _tanggalMulai.day)),
        tanggalSelesai: Timestamp.fromDate(DateTime(_tanggalSelesai.year, _tanggalSelesai.month, _tanggalSelesai.day, 23, 59, 59)),
        alasan: _alasanController.text.trim(),
        lampiranUrl: lampiranUrl,
        status: AppConstants.izinMenunggu,
        createdAt: Timestamp.now(),
      );

      await _izinService.submitIzin(newIzin);

      if (!mounted) return;
      Navigator.pop(context);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Pengajuan izin berhasil dikirimkan.'),
          backgroundColor: AppConstants.primary,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      messenger.showSnackBar(
        SnackBar(
          content: Text('Gagal mengirim izin: ${e.toString()}'),
          backgroundColor: AppConstants.statusAlphaColor,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppConstants.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: AppConstants.space16),
              const Text(
                'Formulir Pengajuan Izin Apel',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: AppConstants.space16),

              // Jenis Izin Dropdown
              const Text('Jenis Permohonan', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: _jenisIzin,
                decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12)),
                items: const [
                  DropdownMenuItem(value: AppConstants.leaveTypeIzin, child: Text('Izin')),
                  DropdownMenuItem(value: AppConstants.leaveTypeSakit, child: Text('Sakit')),
                  DropdownMenuItem(value: AppConstants.leaveTypeDinasLuar, child: Text('Dinas Luar')),
                ],
                onChanged: (val) {
                  if (val != null) {
                    setState(() {
                      _jenisIzin = val;
                    });
                  }
                },
              ),
              const SizedBox(height: AppConstants.space16),

              // Date Range Picker Button
              const Text('Rentang Tanggal', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              InkWell(
                onTap: _pickDateRange,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppConstants.border),
                    borderRadius: BorderRadius.circular(AppConstants.radius16),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.date_range, size: 20, color: AppConstants.primary),
                      const SizedBox(width: 10),
                      Text(
                        '${DateTimeUtils.formatShortDate(_tanggalMulai)} s/d ${DateTimeUtils.formatShortDate(_tanggalSelesai)}',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppConstants.space16),

              // Alasan Text Field
              AppTextField(
                label: 'Keterangan / Alasan',
                hint: 'Tuliskan alasan permohonan izin secara lengkap...',
                controller: _alasanController,
                maxLines: 3,
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Alasan tidak boleh kosong';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppConstants.space16),

              // Attachment Picker
              const Text('Lampiran Bukti (Foto/Dokumen)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              InkWell(
                onTap: _pickImage,
                child: Container(
                  padding: const EdgeInsets.all(AppConstants.space12),
                  decoration: BoxDecoration(
                    color: AppConstants.softSurface,
                    border: Border.all(color: AppConstants.border, style: BorderStyle.solid),
                    borderRadius: BorderRadius.circular(AppConstants.radius14),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.upload_file, color: AppConstants.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _lampiranFile != null
                              ? 'Berkas dipilih: ${_lampiranFile!.path.split(Platform.pathSeparator).last}'
                              : 'Unggah surat keterangan sakit / surat tugas (Opsional)',
                          style: TextStyle(
                            fontSize: 12,
                            color: _lampiranFile != null ? AppConstants.textDark : AppConstants.textMuted,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppConstants.space24),

              // Submit Button
              AppButton(
                text: 'Kirim Pengajuan',
                isLoading: _isLoading,
                onPressed: _handleSubmit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
