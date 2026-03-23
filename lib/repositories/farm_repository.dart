import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/farm.dart';

class FarmRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User not logged in');
    return user.uid;
  }

  Future<int> createFarm(Farm farm) async {
    final int farmId = DateTime.now().millisecondsSinceEpoch;
    final Map<String, dynamic> data = farm.toMap();
    data['id'] = farmId;

    await _db
        .collection('users')
        .doc(_uid)
        .collection('farms')
        .doc(farmId.toString())
        .set(data);

    return farmId;
  }

  Future<List<Farm>> getFarms() async {
    if (_auth.currentUser == null) return [];

    final snapshot = await _db
        .collection('users')
        .doc(_uid)
        .collection('farms')
        .orderBy('name', descending: false)
        .get(const GetOptions(source: Source.serverAndCache));

    return snapshot.docs.map((doc) => Farm.fromMap(doc.data())).toList();
  }

  Future<void> updateFarm(Farm farm) async {
    if (farm.id == null) return;
    await _db
        .collection('users')
        .doc(_uid)
        .collection('farms')
        .doc(farm.id.toString())
        .update(farm.toMap());
  }
}
