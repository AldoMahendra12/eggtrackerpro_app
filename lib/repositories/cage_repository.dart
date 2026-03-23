import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/cage.dart';

class CageRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User not logged in');
    return user.uid;
  }

  Future<int> createCage(Cage cage) async {
    final int cageId = DateTime.now().millisecondsSinceEpoch;
    final Map<String, dynamic> data = cage.toMap();
    data['id'] = cageId;

    await _db
        .collection('users')
        .doc(_uid)
        .collection('cages')
        .doc(cageId.toString())
        .set(data);

    return cageId;
  }

  Future<List<Cage>> getCagesByFarm(int farmId) async {
    if (_auth.currentUser == null) return [];

    final snapshot = await _db
        .collection('users')
        .doc(_uid)
        .collection('cages')
        .where('farm_id', isEqualTo: farmId)
        .get(const GetOptions(source: Source.serverAndCache));

    final List<Cage> cages =
        snapshot.docs.map((doc) => Cage.fromMap(doc.data())).toList();

    // Sort in memory to avoid requiring a composite index in Firestore
    cages.sort((a, b) => a.name.compareTo(b.name));

    return cages;
  }

  Future<void> updateBirdCount(int cageId, int delta) async {
    if (_auth.currentUser == null) return;

    final docRef = _db
        .collection('users')
        .doc(_uid)
        .collection('cages')
        .doc(cageId.toString());

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) return;

      final currentCount = snapshot.data()?['total_birds'] as int? ?? 0;
      transaction.update(docRef, {'total_birds': currentCount + delta});
    });
  }
}
