import 'package:cloud_firestore/cloud_firestore.dart';

class JurusanModel {
  final String id;
  final String nama;

  const JurusanModel({
    required this.id,
    required this.nama,
  });

  factory JurusanModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final data = snapshot.data() ?? {};
    return JurusanModel(
      id: snapshot.id,
      nama: data['nama'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'nama': nama,
    };
  }
}
