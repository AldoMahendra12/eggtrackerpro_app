import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/egg_stock.dart';
import '../models/egg_stock_log.dart';

class EggStockRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? get _userId => _auth.currentUser?.uid;

  CollectionReference get _userCollection => _firestore.collection('users');

  DocumentReference get _stockDoc => _userCollection.doc(_userId).collection('stock').doc('egg_stock');

  CollectionReference get _stockLogsCollection => _userCollection.doc(_userId).collection('egg_stock_logs');

  Stream<EggStock> watchStock() {
    return _stockDoc.snapshots().map((snapshot) {
      if (!snapshot.exists) return EggStock(totalEggs: 0);
      return EggStock.fromMap(snapshot.data() as Map<String, dynamic>);
    });
  }

  Stream<List<EggStockLog>> watchLogs({int limit = 20}) {
    return _stockLogsCollection
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return EggStockLog.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  Future<void> updateStock(int delta, String reason, String type, {Map<String, dynamic>? metadata}) async {
    final uid = _userId;
    if (uid == null) return;

    await _firestore.runTransaction((transaction) async {
      final stockSnapshot = await transaction.get(_stockDoc);
      int currentTotal = 0;
      if (stockSnapshot.exists) {
        currentTotal = (stockSnapshot.data() as Map<String, dynamic>)['total_eggs'] ?? 0;
      }

      int newTotal = currentTotal + delta;
      if (newTotal < 0) newTotal = 0;

      transaction.set(_stockDoc, {
        'total_eggs': newTotal,
        'updated_at': DateTime.now().toIso8601String(),
      }, SetOptions(merge: true));

      final logDoc = _stockLogsCollection.doc();
      transaction.set(logDoc, {
        'type': type,
        'amount': delta,
        'reason': reason,
        'timestamp': FieldValue.serverTimestamp(),
        'metadata': metadata,
      });
    });
  }

  Future<void> setStock(int total) async {
    await _stockDoc.set({
      'total_eggs': total,
      'updated_at': DateTime.now().toIso8601String(),
    }, SetOptions(merge: true));
  }
}
