import 'package:cloud_firestore/cloud_firestore.dart';

class ApelSesiModel {
  final String id;
  final Timestamp tanggal;
  final Timestamp jamBuka;
  final Timestamp batasTepatWaktu;
  final Timestamp jamTutup;
  final String namaLokasi;
  final double latitude;
  final double longitude;
  final double radiusMeter;
  final String dibuatOleh;
  final Timestamp createdAt;

  const ApelSesiModel({
    required this.id,
    required this.tanggal,
    required this.jamBuka,
    required this.batasTepatWaktu,
    required this.jamTutup,
    required this.namaLokasi,
    required this.latitude,
    required this.longitude,
    required this.radiusMeter,
    required this.dibuatOleh,
    required this.createdAt,
  });

  factory ApelSesiModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final data = snapshot.data() ?? {};
    return ApelSesiModel(
      id: snapshot.id,
      tanggal: data['tanggal'] as Timestamp? ?? Timestamp.now(),
      jamBuka: data['jam_buka'] as Timestamp? ?? Timestamp.now(),
      batasTepatWaktu: data['batas_tepat_waktu'] as Timestamp? ?? Timestamp.now(),
      jamTutup: data['jam_tutup'] as Timestamp? ?? Timestamp.now(),
      namaLokasi: data['nama_lokasi'] as String? ?? '',
      latitude: (data['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (data['longitude'] as num?)?.toDouble() ?? 0.0,
      radiusMeter: (data['radius_meter'] as num?)?.toDouble() ?? 100.0,
      dibuatOleh: data['dibuat_oleh'] as String? ?? '',
      createdAt: data['created_at'] as Timestamp? ?? Timestamp.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'tanggal': tanggal,
      'jam_buka': jamBuka,
      'batas_tepat_waktu': batasTepatWaktu,
      'jam_tutup': jamTutup,
      'nama_lokasi': namaLokasi,
      'latitude': latitude,
      'longitude': longitude,
      'radius_meter': radiusMeter,
      'dibuat_oleh': dibuatOleh,
      'created_at': createdAt,
    };
  }

  ApelSesiModel copyWith({
    String? id,
    Timestamp? tanggal,
    Timestamp? jamBuka,
    Timestamp? batasTepatWaktu,
    Timestamp? jamTutup,
    String? namaLokasi,
    double? latitude,
    double? longitude,
    double? radiusMeter,
    String? dibuatOleh,
    Timestamp? createdAt,
  }) {
    return ApelSesiModel(
      id: id ?? this.id,
      tanggal: tanggal ?? this.tanggal,
      jamBuka: jamBuka ?? this.jamBuka,
      batasTepatWaktu: batasTepatWaktu ?? this.batasTepatWaktu,
      jamTutup: jamTutup ?? this.jamTutup,
      namaLokasi: namaLokasi ?? this.namaLokasi,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      radiusMeter: radiusMeter ?? this.radiusMeter,
      dibuatOleh: dibuatOleh ?? this.dibuatOleh,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
