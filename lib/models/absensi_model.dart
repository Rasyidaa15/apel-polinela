import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/constants/app_constants.dart';

class AbsensiModel {
  final String id; // format: {sesiId}_{userId}
  final String userId;
  final String sesiId;
  final Timestamp tanggal;
  final Timestamp waktuAbsen;
  final double latitude;
  final double longitude;
  final double jarakMeter;
  final double? faceMatchScore;
  final String deviceId;
  final String metode; // 'wajah' or 'manual'
  final String? alasanManual;
  final String? dicatatOleh; // admin uid if manual

  const AbsensiModel({
    required this.id,
    required this.userId,
    required this.sesiId,
    required this.tanggal,
    required this.waktuAbsen,
    required this.latitude,
    required this.longitude,
    required this.jarakMeter,
    this.faceMatchScore,
    required this.deviceId,
    this.metode = AppConstants.metodeWajah,
    this.alasanManual,
    this.dicatatOleh,
  });

  bool get isWajah => metode == AppConstants.metodeWajah;
  bool get isManual => metode == AppConstants.metodeManual;

  factory AbsensiModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final data = snapshot.data() ?? {};
    return AbsensiModel(
      id: snapshot.id,
      userId: data['user_id'] as String? ?? '',
      sesiId: data['sesi_id'] as String? ?? '',
      tanggal: data['tanggal'] as Timestamp? ?? Timestamp.now(),
      waktuAbsen: data['waktu_absen'] as Timestamp? ?? Timestamp.now(),
      latitude: (data['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (data['longitude'] as num?)?.toDouble() ?? 0.0,
      jarakMeter: (data['jarak_meter'] as num?)?.toDouble() ?? 0.0,
      faceMatchScore: (data['face_match_score'] as num?)?.toDouble(),
      deviceId: data['device_id'] as String? ?? '',
      metode: data['metode'] as String? ?? AppConstants.metodeWajah,
      alasanManual: data['alasan_manual'] as String?,
      dicatatOleh: data['dicatat_oleh'] as String?,
    );
  }

  Map<String, dynamic> toMap({bool useServerTimestampForWaktuAbsen = false}) {
    return {
      'user_id': userId,
      'sesi_id': sesiId,
      'tanggal': tanggal,
      'waktu_absen': useServerTimestampForWaktuAbsen
          ? FieldValue.serverTimestamp()
          : waktuAbsen,
      'latitude': latitude,
      'longitude': longitude,
      'jarak_meter': jarakMeter,
      'face_match_score': faceMatchScore,
      'device_id': deviceId,
      'metode': metode,
      'alasan_manual': alasanManual,
      'dicatat_oleh': dicatatOleh,
    };
  }
}
