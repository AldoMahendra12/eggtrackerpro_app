import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/feed_stock.dart';
import '../models/stock_log.dart';

class FeedRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User not logged in');
    return user.uid;
  }

  Stream<FeedStock> watchFeedStock() {
    return _db
        .collection('users')
        .doc(_uid)
        .collection('feed')
        .doc('stock')
        .snapshots()
        .map((doc) => doc.exists
            ? FeedStock.fromMap(doc.data()!)
            : FeedStock(currentStockKg: 0));
  }

  Future<void> updateStock(double newStock) async {
    await _db
        .collection('users')
        .doc(_uid)
        .collection('feed')
        .doc('stock')
        .set({'current_stock_kg': newStock}, SetOptions(merge: true));
  }

  Future<void> addStockLog(StockLog log) async {
    final batch = _db.batch();

    // Add log
    final logRef =
        _db.collection('users').doc(_uid).collection('stock_logs').doc();
    batch.set(logRef, log.toMap());

    // Update current stock
    final stockRef =
        _db.collection('users').doc(_uid).collection('feed').doc('stock');

    final stockDoc = await stockRef.get();
    double currentStock =
        (stockDoc.data()?['current_stock_kg'] as num?)?.toDouble() ?? 0.0;

    // Add amount (if type is ADDITION, amount is positive; if MANUAL/AUTO_DECAY, amount is negative)
    batch.set(stockRef, {'current_stock_kg': currentStock + log.amountKg}, SetOptions(merge: true));

    await batch.commit();
  }

  Future<void> syncFeedStock(double dailyTargetKg, int daysPassed) async {
    final stockRef =
        _db.collection('users').doc(_uid).collection('feed').doc('stock');
    final logRef =
        _db.collection('users').doc(_uid).collection('stock_logs').doc();

    await _db.runTransaction((transaction) async {
      final stockDoc = await transaction.get(stockRef);
      double currentStock =
          (stockDoc.data()?['current_stock_kg'] as num?)?.toDouble() ?? 0.0;

      double totalReduction = dailyTargetKg * daysPassed;
      double newStock =
          (currentStock - totalReduction).clamp(0.0, double.infinity);

      // Update stock
      transaction.set(
          stockRef,
          {
            'current_stock_kg': newStock,
            'last_decay_timestamp': DateTime.now().toIso8601String(),
          },
          SetOptions(merge: true));

      // Create log
      transaction.set(logRef, {
        'type': 'AUTO_DECAY',
        'amount_kg': -totalReduction,
        'timestamp': FieldValue.serverTimestamp(),
        'notes': 'Auto-deducted for $daysPassed days',
        'days_passed': daysPassed,
      });
    });
  }

  Future<void> manualStockAdjustment(
      double amount, bool isAddition, String reason) async {
    final stockRef =
        _db.collection('users').doc(_uid).collection('feed').doc('stock');
    final logRef =
        _db.collection('users').doc(_uid).collection('stock_logs').doc();

    await _db.runTransaction((transaction) async {
      final stockDoc = await transaction.get(stockRef);
      double currentStock =
          (stockDoc.data()?['current_stock_kg'] as num?)?.toDouble() ?? 0.0;

      double adjustment = isAddition ? amount : -amount;
      double newStock = (currentStock + adjustment).clamp(0.0, double.infinity);

      // Update stock
      transaction.set(
          stockRef,
          {
            'current_stock_kg': newStock,
          },
          SetOptions(merge: true));

      // Create log
      transaction.set(logRef, {
        'type': 'MANUAL_ADJ',
        'amount_kg': adjustment,
        'is_addition': isAddition,
        'reason': reason,
        'timestamp': FieldValue.serverTimestamp(),
      });
    });
  }

  Stream<List<StockLog>> watchStockLogs() {
    return _db
        .collection('users')
        .doc(_uid)
        .collection('stock_logs')
        .orderBy('timestamp', descending: true)
        .limit(50)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => StockLog.fromMap(doc.data(), doc.id))
            .toList());
  }
}
