import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/buyer.dart';

class BuyerRepository {
  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  String get _uid => _auth.currentUser!.uid;

  CollectionReference get _col =>
      _db.collection('users').doc(_uid).collection('buyers');

  Stream<List<Buyer>> watchBuyers() =>
      _col.orderBy('name').snapshots().map((s) => s.docs
          .map((d) => Buyer.fromMap(d.data() as Map<String, dynamic>))
          .toList());

  Future<void> addBuyer(Buyer buyer) => _col.doc(buyer.id).set(buyer.toMap());

  Future<void> updateBuyer(Buyer buyer) =>
      _col.doc(buyer.id).update(buyer.toMap());

  Future<void> deleteBuyer(String id) => _col.doc(id).delete();
}
