import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/datetime_utils.dart';
import '../../models/apel_sesi_model.dart';
import '../../services/location_service.dart';
import '../../services/log_service.dart';
import '../../services/sesi_service.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';
import 'admin_helpers.dart';

/// Screen 21: Form Sesi Apel (tambah / ubah) dengan map picker OpenStreetMap.
class SesiFormScreen extends StatefulWidget {
  final ApelSesiModel? existing;

  const SesiFormScreen({super.key, this.existing});

  @override
  State<SesiFormScreen> createState() => _SesiFormScreenState();
}

class _SesiFormScreenState extends State<SesiFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _sesiService = SesiService();
  final _mapController = MapController();
  late final TextEditingController _lokasiCtrl;

  late DateTime _tanggal;
  late TimeOfDay _jamBuka;
  late TimeOfDay _batas;
  late TimeOfDay _jamTutup;
  late LatLng _titik;
  late double _radius;

  bool _saving = false;
  bool _locating = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _tanggal = DateTimeUtils.toDateOnly(e.tanggal.toDate());
      _jamBuka = TimeOfDay.fromDateTime(e.jamBuka.toDate());
      _batas = TimeOfDay.fromDateTime(e.batasTepatWaktu.toDate());
      _jamTutup = TimeOfDay.fromDateTime(e.jamTutup.toDate());
      _titik = LatLng(e.latitude, e.longitude);
      _radius = e.radiusMeter.clamp(20.0, 500.0).toDouble();
      _lokasiCtrl = TextEditingController(text: e.namaLokasi);
    } else {
      _tanggal = DateTimeUtils.toDateOnly(DateTime.now());
      _jamBuka = const TimeOfDay(hour: 6, minute: 30);
      _batas = const TimeOfDay(hour: 7, minute: 15);
      _jamTutup = const TimeOfDay(hour: 8, minute: 0);
      _titik = const LatLng(
        AppConstants.defaultCampusLat,
        AppConstants.defaultCampusLng,
      );
      _radius = AppConstants.defaultRadiusMeters;
      _lokasiCtrl =
          TextEditingController(text: AppConstants.defaultSessionLocationName);
      // Automatically center default pin on admin's current GPS position if available
      _useMyLocation(silent: true);
    }
  }

  @override
  void dispose() {
    _lokasiCtrl.dispose();
    _mapController.dispose();
    super.dispose();
  }

  DateTime _combine(TimeOfDay t) =>
      DateTime(_tanggal.year, _tanggal.month, _tanggal.day, t.hour, t.minute);

  String _fmt(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _tanggal,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (picked != null && mounted) setState(() => _tanggal = picked);
  }

  Future<TimeOfDay?> _pickTime(TimeOfDay initial) {
    return showTimePicker(
      context: context,
      initialTime: initial,
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
  }

  Future<void> _useMyLocation({bool silent = false}) async {
    setState(() => _locating = true);
    final result = await LocationService().getCurrentPositionSafely();
    if (!mounted) return;
    setState(() => _locating = false);
    if (result.isSuccess && result.position != null) {
      final p = result.position!;
      final point = LatLng(p.latitude, p.longitude);
      setState(() => _titik = point);
      _mapController.move(point, 17);
    } else if (!silent) {
      AdminUi.snack(
        context,
        result.errorMessage ?? 'Tidak dapat mengambil lokasi saat ini.',
        error: true,
      );
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final buka = _combine(_jamBuka);
    final batas = _combine(_batas);
    final tutup = _combine(_jamTutup);
    if (!buka.isBefore(batas) || !batas.isBefore(tutup)) {
      AdminUi.snack(
        context,
        'Urutan waktu harus: jam buka < batas tepat waktu < jam tutup.',
        error: true,
      );
      return;
    }

    setState(() => _saving = true);
    final adminUid = AdminUi.adminUid(context);
    try {
      // Satu hari hanya boleh punya satu sesi (aplikasi dosen membaca 1 sesi/hari).
      final sameMonth =
          await _sesiService.getSessionsByMonth(_tanggal.year, _tanggal.month);
      final conflict = sameMonth.any((s) =>
          DateTimeUtils.isSameDay(s.tanggal.toDate(), _tanggal) &&
          s.id != widget.existing?.id);
      if (conflict) {
        if (mounted) {
          AdminUi.snack(
            context,
            'Sudah ada sesi apel pada tanggal tersebut. Ubah sesi yang ada.',
            error: true,
          );
          setState(() => _saving = false);
        }
        return;
      }

      final model = ApelSesiModel(
        id: widget.existing?.id ?? '',
        tanggal: Timestamp.fromDate(_tanggal),
        jamBuka: Timestamp.fromDate(buka),
        batasTepatWaktu: Timestamp.fromDate(batas),
        jamTutup: Timestamp.fromDate(tutup),
        namaLokasi: _lokasiCtrl.text.trim(),
        latitude: _titik.latitude,
        longitude: _titik.longitude,
        radiusMeter: _radius.roundToDouble(),
        dibuatOleh: widget.existing?.dibuatOleh ?? adminUid,
        createdAt: widget.existing?.createdAt ?? Timestamp.now(),
      );

      final tglLabel = DateTimeUtils.formatShortDate(_tanggal);
      if (_isEdit) {
        await _sesiService.updateSession(model);
        await LogService().logAction(
          adminId: adminUid,
          aksi: 'ubah_sesi',
          targetUser: '-',
          keterangan: 'Ubah sesi $tglLabel (${model.namaLokasi})',
        );
      } else {
        await _sesiService.createSession(model);
        await LogService().logAction(
          adminId: adminUid,
          aksi: 'buat_sesi',
          targetUser: '-',
          keterangan: 'Buat sesi $tglLabel (${model.namaLokasi})',
        );
      }

      if (!mounted) return;
      AdminUi.snack(context, 'Sesi apel berhasil disimpan.');
      context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        AdminUi.snack(context, 'Gagal menyimpan sesi: $e', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(title: Text(_isEdit ? 'Ubah Sesi Apel' : 'Sesi Apel Baru')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppConstants.space16),
          children: [
            _label('Tanggal'),
            _pickerTile(
              icon: Icons.calendar_today,
              text: DateTimeUtils.formatFullDate(_tanggal),
              onTap: _pickDate,
            ),
            const SizedBox(height: AppConstants.space16),
            Row(
              children: [
                Expanded(child: _timeField('Jam Buka', _jamBuka, (t) => _jamBuka = t)),
                const SizedBox(width: 8),
                Expanded(child: _timeField('Batas Tepat Waktu', _batas, (t) => _batas = t)),
                const SizedBox(width: 8),
                Expanded(child: _timeField('Jam Tutup', _jamTutup, (t) => _jamTutup = t)),
              ],
            ),
            const SizedBox(height: AppConstants.space16),
            AppTextField(
              label: 'Nama Lokasi',
              controller: _lokasiCtrl,
              prefixIcon: Icons.place_outlined,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Nama lokasi wajib diisi' : null,
            ),
            const SizedBox(height: AppConstants.space16),
            _label('Titik Lokasi Apel'),
            const Text(
              'Ketuk peta untuk memindahkan titik. Lingkaran hijau adalah area presensi yang valid.',
              style: TextStyle(fontSize: 12, color: AppConstants.textMuted),
            ),
            const SizedBox(height: AppConstants.space8),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppConstants.radius16),
              child: SizedBox(
                height: 280,
                child: FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _titik,
                    initialZoom: 17,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                    ),
                    onTap: (tapPosition, point) => setState(() => _titik = point),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'id.ac.polinela.apel_polinela',
                    ),
                    CircleLayer(
                      circles: [
                        CircleMarker(
                          point: _titik,
                          radius: _radius,
                          useRadiusInMeter: true,
                          color: AppConstants.primary.withValues(alpha: 0.2),
                          borderColor: AppConstants.primary,
                          borderStrokeWidth: 2,
                        ),
                      ],
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: _titik,
                          width: 40,
                          height: 40,
                          alignment: Alignment.topCenter,
                          child: const Icon(
                            Icons.location_on,
                            color: AppConstants.statusAlphaColor,
                            size: 40,
                          ),
                        ),
                      ],
                    ),
                    const RichAttributionWidget(
                      attributions: [
                        TextSourceAttribution('© OpenStreetMap contributors'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppConstants.space8),
            Text(
              'Koordinat: ${_titik.latitude.toStringAsFixed(6)}, ${_titik.longitude.toStringAsFixed(6)}',
              style: const TextStyle(fontSize: 12, color: AppConstants.textMuted),
            ),
            const SizedBox(height: AppConstants.space8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _locating ? null : _useMyLocation,
                icon: _locating
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location, size: 18),
                label: const Text('Gunakan lokasi saya'),
              ),
            ),
            const SizedBox(height: AppConstants.space8),
            _label('Radius Presensi: ${_radius.round()} meter'),
            Wrap(
              spacing: 8,
              children: [50.0, 100.0, 200.0, 500.0].map((preset) {
                final selected = _radius.round() == preset.round();
                return ChoiceChip(
                  label: Text('${preset.round()} m'),
                  selected: selected,
                  onSelected: (_) => setState(() => _radius = preset),
                );
              }).toList(),
            ),
            Slider(
              value: _radius,
              min: 20,
              max: 500,
              divisions: 48,
              label: '${_radius.round()} m',
              activeColor: AppConstants.primary,
              onChanged: (v) => setState(() => _radius = v),
            ),
            const SizedBox(height: AppConstants.space24),
            AppButton(
              text: _isEdit ? 'Simpan Perubahan' : 'Simpan Sesi',
              icon: Icons.save_outlined,
              isLoading: _saving,
              onPressed: _save,
            ),
            const SizedBox(height: AppConstants.space24),
          ],
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppConstants.textDark,
          ),
        ),
      );

  Widget _pickerTile({
    required IconData icon,
    required String text,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppConstants.radius12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppConstants.radius12),
          border: Border.all(color: AppConstants.border),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppConstants.textMuted),
            const SizedBox(width: 10),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
  }

  Widget _timeField(String label, TimeOfDay value, void Function(TimeOfDay) set) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 6),
        _pickerTile(
          icon: Icons.schedule,
          text: _fmt(value),
          onTap: () async {
            final t = await _pickTime(value);
            if (t != null && mounted) setState(() => set(t));
          },
        ),
      ],
    );
  }
}
