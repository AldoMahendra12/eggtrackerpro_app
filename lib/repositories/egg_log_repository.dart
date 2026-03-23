import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import '../models/egg_log.dart';

class EggLogRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User not logged in');
    return user.uid;
  }

  Future<int> createEggLog(EggLog log) async {
    final int logId = DateTime.now().millisecondsSinceEpoch;
    final Map<String, dynamic> data = log.toMap();
    data['id'] = logId;
    // Current price is already in log.eggPrice if passed correctly by the form

    final WriteBatch batch = _db.batch();

    final DocumentReference logRef = _db
        .collection('users')
        .doc(_uid)
        .collection('egg_logs')
        .doc(logId.toString());

    batch.set(logRef, data);

    // Data Denormalization: Increment monthly_summary in the parent coop
    final DocumentReference cageRef = _db
        .collection('users')
        .doc(_uid)
        .collection('cages')
        .doc(log.cageId.toString());

    final String yearMonthStr =
        log.date.toIso8601String().substring(0, 7); // e.g., '2023-10'

    final int totalDeath = log.mortalityCount + log.cullCount;

    Map<String, dynamic> cageUpdates = {
      'monthly_summary': {
        yearMonthStr: {
          'total_eggs': FieldValue.increment(log.totalEggs),
          'broken_eggs': FieldValue.increment(log.brokenEggs),
        }
      }
    };

    if (totalDeath > 0) {
      cageUpdates['total_birds'] = FieldValue.increment(-totalDeath);
    }

    batch.set(cageRef, cageUpdates, SetOptions(merge: true));

    await batch.commit();

    return logId;
  }

  Future<List<EggLog>> getRecentLogs(int farmId, {int limit = 50}) async {
    if (_auth.currentUser == null) return [];

    QuerySnapshot? snapshot;

    // Try fetching from cache first so data is always available offline
    try {
      snapshot = await _db
          .collection('users')
          .doc(_uid)
          .collection('egg_logs')
          .where('farm_id', isEqualTo: farmId)
          .orderBy('date', descending: true)
          .limit(limit)
          .get(const GetOptions(source: Source.cache));
    } catch (_) {
      // Cache empty or unavailable – fall back to server
    }

    // If cache had no docs, try server
    if (snapshot == null || snapshot.docs.isEmpty) {
      try {
        snapshot = await _db
            .collection('users')
            .doc(_uid)
            .collection('egg_logs')
            .where('farm_id', isEqualTo: farmId)
            .orderBy('date', descending: true)
            .limit(limit)
            .get(const GetOptions(source: Source.server));
      } catch (_) {
        return [];
      }
    }

    final logs = snapshot.docs
        .map((doc) => EggLog.fromMap(doc.data() as Map<String, dynamic>))
        .toList();

    // No need to sort manually if the query is already ordered
    return logs;
  }

  Future<void> updateEggLog(EggLog log) async {
    if (_auth.currentUser == null) return;
    if (log.id == null) return;
    final data = log.toMap();
    data['updated_at'] = DateTime.now().toIso8601String();
    await _db
        .collection('users')
        .doc(_uid)
        .collection('egg_logs')
        .doc(log.id.toString())
        .update(data);
  }

  Future<void> deleteEggLog(int logId) async {
    if (_auth.currentUser == null) return;
    await _db
        .collection('users')
        .doc(_uid)
        .collection('egg_logs')
        .doc(logId.toString())
        .delete();
  }

  // --- 10k Scale: Cloud Aggregations (Saves Reads!) ---
  // NOTE: In cloud_firestore 6.x, aggregation types are lowercase classes:
  // sum('field'), count(), average('field') — results via getSum/getAverage/count

  Future<int> getTotalEggsToday(int farmId) async {
    if (_auth.currentUser == null) return 0;
    final String todayStr = DateTime.now().toIso8601String().split('T')[0];

    // ignore: deprecated_member_use
    final snapshot = await _db
        .collection('users')
        .doc(_uid)
        .collection('egg_logs')
        .where('farm_id', isEqualTo: farmId)
        .where('date', isEqualTo: todayStr)
        .aggregate(sum('total_eggs'))
        .get();

    return (snapshot.getSum('total_eggs') as num?)?.toInt() ?? 0;
  }

  Future<int> getGoodEggsToday(int farmId) async {
    if (_auth.currentUser == null) return 0;
    final String todayStr = DateTime.now().toIso8601String().split('T')[0];

    final snapshot = await _db
        .collection('users')
        .doc(_uid)
        .collection('egg_logs')
        .where('farm_id', isEqualTo: farmId)
        .where('date', isEqualTo: todayStr)
        .aggregate(
          sum('total_eggs'),
          sum('broken_eggs'),
        )
        .get();

    final int total = (snapshot.getSum('total_eggs') as num?)?.toInt() ?? 0;
    final int broken = (snapshot.getSum('broken_eggs') as num?)?.toInt() ?? 0;

    return total - broken;
  }

  Future<int> getTotalEggsThisMonth(int farmId) async {
    if (_auth.currentUser == null) return 0;

    final DateTime now = DateTime.now();
    final String startStr =
        DateTime(now.year, now.month, 1).toIso8601String().split('T')[0];
    final String endStr =
        DateTime(now.year, now.month + 1, 0).toIso8601String().split('T')[0];

    final snapshot = await _db
        .collection('users')
        .doc(_uid)
        .collection('egg_logs')
        .where('farm_id', isEqualTo: farmId)
        .where('date', isGreaterThanOrEqualTo: startStr)
        .where('date', isLessThanOrEqualTo: endStr)
        .aggregate(sum('total_eggs'))
        .get();

    return (snapshot.getSum('total_eggs') as num?)?.toInt() ?? 0;
  }

  Future<Map<String, dynamic>> getLogsByRange(
      int farmId, DateTime start, DateTime end,
      {DocumentSnapshot? startAfter, int limit = 100}) async {
    if (_auth.currentUser == null) return {'logs': <EggLog>[], 'lastDoc': null};
    final String startStr = start.toIso8601String().split('T')[0];
    final String endStr = end.toIso8601String().split('T')[0];

    // To prevent Firebase from demanding a complex composite index (farm_id ASC, date ASC, __name__ DESC) 
    // that fails on Web/Debug, we fetch logs by farm_id, then filter and sort locally.
    final QuerySnapshot snapshot = await _db
        .collection('users')
        .doc(_uid)
        .collection('egg_logs')
        .where('farm_id', isEqualTo: farmId)
        .get(const GetOptions(source: Source.serverAndCache));

    // Filter in Dart
    List<EggLog> logs = snapshot.docs
        .map((doc) => EggLog.fromMap(doc.data() as Map<String, dynamic>))
        .where((log) => 
            // Only convert log.date to ISO string for safe comparison with startStr/endStr
            // because start/end might have times attached, but we just want YYYY-MM-DD
            log.date.toIso8601String().split('T')[0].compareTo(startStr) >= 0 && 
            log.date.toIso8601String().split('T')[0].compareTo(endStr) <= 0)
        .toList();

    // Sort descending by date
    logs.sort((a, b) => b.date.compareTo(a.date));

    // Apply manual pagination limit if necessary
    final DocumentSnapshot? lastDoc = null; // startAfter pagination disabled for local sort

    if (logs.length > limit) {
      logs = logs.take(limit).toList();
    }

    return {
      'logs': logs,
      'lastDoc': lastDoc,
    };
  }

  Future<void> deleteLogsByFarm(int farmId) async {
    if (_auth.currentUser == null) return;

    final QuerySnapshot snapshot = await _db
        .collection('users')
        .doc(_uid)
        .collection('egg_logs')
        .where('farm_id', isEqualTo: farmId)
        .get();

    final WriteBatch batch = _db.batch();
    for (var doc in snapshot.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  // --- Price Settings Matrix ---

  Future<Map<String, dynamic>> getPriceSettings() async {
    if (_auth.currentUser == null) return {};
    final doc = await _db
        .collection('users')
        .doc(_uid)
        .collection('settings')
        .doc('price_settings')
        .get(const GetOptions(source: Source.server));

    if (!doc.exists) {
      // Return default empty structure
      return {
        'duck': {'grade_a': 0.0, 'grade_b': 0.0, 'grade_c': 0.0},
        'chicken': {'brown': 0.0, 'white': 0.0}
      };
    }

    return doc.data() as Map<String, dynamic>;
  }

  Future<void> updatePriceSettings(Map<String, dynamic> settings) async {
    if (_auth.currentUser == null) return;
    await _db
        .collection('users')
        .doc(_uid)
        .collection('settings')
        .doc('price_settings')
        .set(settings, SetOptions(merge: true));
  }

  Future<bool> checkExistingLog(int cageId, DateTime date) async {
    if (_auth.currentUser == null) return false;
    final String dateStr = DateFormat('yyyy-MM-dd').format(date);

    final snapshot = await _db
        .collection('users')
        .doc(_uid)
        .collection('egg_logs')
        .where('cage_id', isEqualTo: cageId)
        .where('date', isEqualTo: dateStr)
        .limit(1)
        .get(const GetOptions(source: Source.serverAndCache));

    return snapshot.docs.isNotEmpty;
  }
}
