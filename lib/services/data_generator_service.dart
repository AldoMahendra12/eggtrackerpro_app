import 'dart:math';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/farm.dart';
import '../models/cage.dart';
import '../models/egg_log.dart';
import '../repositories/farm_repository.dart';
import '../repositories/cage_repository.dart';
import '../repositories/egg_log_repository.dart';

class DataGeneratorService {
  final FarmRepository _farmRepo = FarmRepository();
  final CageRepository _cageRepo = CageRepository();
  final EggLogRepository _logRepo = EggLogRepository();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final Random _random = Random();

  Future<void> generateOneMonthData() async {
    if (_auth.currentUser == null) throw Exception('No user logged in');
    final uid = _auth.currentUser!.uid;
    final now = DateTime.now();

    // 1. Ensure Demo Farm exists
    final farms = await _farmRepo.getFarms();
    Farm demoFarm;
    if (farms.any((f) => f.name.contains('Demo'))) {
      demoFarm = farms.firstWhere((f) => f.name.contains('Demo'));
    } else {
      final id = await _farmRepo.createFarm(Farm(
        name: 'EggTracker Pro Demo Farm',
        location: 'Surabaya, Indonesia',
        ownerName: _auth.currentUser?.displayName ?? 'Aldo Titip',
        createdDate: now.subtract(const Duration(days: 60)),
        animalType: 'Chicken',
        eggGrades: ['Brown', 'White', 'Broken'],
      ));
      demoFarm = (await _farmRepo.getFarms()).firstWhere((f) => f.id == id);
    }
    final farmId = demoFarm.id!;

    // 2. Ensure Demo Cages exist
    final existingCages = await _cageRepo.getCagesByFarm(farmId);
    List<Cage> cages = [];
    if (existingCages.isNotEmpty) {
      cages = existingCages;
    } else {
      final cageNames = ['Cage A-01 (Chickens)', 'Cage B-02 (Ducks)'];
      for (int i = 0; i < cageNames.length; i++) {
        final isDuck = i == 1;
        final id = await _cageRepo.createCage(Cage(
          farmId: farmId,
          name: cageNames[i],
          birdType: isDuck ? 'Duck' : 'Chicken',
          breed: isDuck ? 'Peking' : 'Isa Brown',
          initialBirds: 200,
          totalBirds: 195,
          ageInWeeks: 22,
          startProductionDate: now.subtract(const Duration(days: 90)),
          status: 'Active',
          dailyFeedTargetGrams: isDuck ? 150 : 115,
        ));
        cages.add((await _cageRepo.getCagesByFarm(farmId)).firstWhere((c) => c.id == id));
      }
    }

    // 3. Clear existing data for this farm
    await _logRepo.deleteLogsByFarm(farmId);
    final invoiceSnap = await FirebaseFirestore.instance.collection('users').doc(uid).collection('invoices').where('farm_id', isEqualTo: farmId.toString()).get();
    for (var doc in invoiceSnap.docs) { await doc.reference.delete(); }

    // 4. Generate 30 days of logs
    for (int i = 30; i >= 0; i--) {
      final logDate = now.subtract(Duration(days: i));
      for (var cage in cages) {
        final isDuck = cage.birdType.toLowerCase().contains('duck');
        final birdCount = cage.totalBirds;
        final layRate = 0.82 + (_random.nextDouble() * 0.12);
        final totalEggs = (birdCount * layRate).round();
        
        // Random mortality/cull
        int mortality = 0;
        int cull = 0;
        if (_random.nextDouble() > 0.85) mortality = 1;
        if (_random.nextDouble() > 0.95) cull = 1;

        Map<String, double>? grades;
        Map<String, double>? gradePrices;

        if (!isDuck) {
          // Chicken: Grades as weights (kg)
          final totalWeight = totalEggs * 0.062;
          grades = {
            'Brown': totalWeight * 0.7,
            'White': totalWeight * 0.25,
            'Broken': totalWeight * 0.05,
          };
          gradePrices = {
            'Brown': 26000.0 + (_random.nextInt(2000)),
            'White': 24000.0 + (_random.nextInt(2000)),
            'Broken': 15000.0,
          };
        } else {
          // Duck: Grades as counts (pieces)
          grades = {
            'Grade A': (totalEggs * 0.6).toDouble(),
            'Grade B': (totalEggs * 0.3).toDouble(),
            'Broken': (totalEggs * 0.1).toDouble(),
          };
          gradePrices = {
            'Grade A': 2800.0,
            'Grade B': 2400.0,
            'Broken': 1500.0,
          };
        }

        await _logRepo.createEggLog(EggLog(
          date: logDate,
          farmId: farmId,
          cageId: cage.id!,
          totalEggs: totalEggs,
          brokenEggs: (totalEggs * 0.05).round(),
          mortalityCount: mortality,
          cullCount: cull,
          grades: grades,
          gradePrices: gradePrices,
          feedKg: birdCount * (cage.dailyFeedTargetGrams / 1000.0),
          createdAt: now,
        ));
      }
    }

    // 5. Seed Settings
    await FirebaseFirestore.instance.collection('users').doc(uid).collection('settings').doc('egg_price_cards_$farmId').set({
      'cards': [
        {'id': 'Brown', 'label': 'Brown', 'price_per_kg': 27000.0},
        {'id': 'White', 'label': 'White', 'price_per_kg': 25000.0},
        {'id': 'Broken', 'label': 'Broken', 'price_per_kg': 15000.0},
      ],
    });

    await FirebaseFirestore.instance.collection('users').doc(uid).collection('settings').doc('financial_settings').set({
      'feed_price_per_kg': 8500.0,
      'other_costs_per_month': 1500000.0,
      'custom_costs': [
        {'label': 'Labour', 'amount': 1000000.0},
        {'label': 'Vitamin', 'amount': 500000.0},
      ],
    });

    // 6. Generate Dummy Invoices (Revenue)
    final buyerSnap = await FirebaseFirestore.instance.collection('users').doc(uid).collection('buyers').limit(1).get();
    String buyerId = 'demo_buyer';
    String buyerName = 'Pasar Induk Demo';
    if (buyerSnap.docs.isNotEmpty) {
      buyerId = buyerSnap.docs.first.id;
      buyerName = buyerSnap.docs.first.data()['name'] ?? buyerName;
    }

    for (int i = 0; i < 5; i++) {
      final invDate = now.subtract(Duration(days: i * 6));
      final invId = 'demo_inv_$i';
      await FirebaseFirestore.instance.collection('users').doc(uid).collection('invoices').doc(invId).set({
        'id': invId,
        'invoice_number': 'INV-2026-${(i + 1).toString().padLeft(3, '0')}',
        'buyer_id': buyerId,
        'buyer_name': buyerName,
        'farm_id': farmId.toString(),
        'farm_name': demoFarm.name,
        'items': [
          {'description': 'Telur Demo Premium', 'quantity': 100.0, 'unit': 'kg', 'price_per_unit': 27500.0},
        ],
        'date': invDate.toIso8601String(),
        'due_date': invDate.add(const Duration(days: 7)).toIso8601String(),
        'status': i == 0 ? 'unpaid' : 'paid',
        'created_at': now.toIso8601String(),
      });
    }

    // 7. Seed Stock
    await FirebaseFirestore.instance.collection('users').doc(uid).collection('stock').doc('egg_stock').set({
      'total_eggs': 1500,
      'updated_at': now.toIso8601String(),
    });

    await FirebaseFirestore.instance.collection('users').doc(uid).collection('feed').doc('stock').set({
      'current_stock_kg': 1250.0,
      'updated_at': now.toIso8601String(),
    });

    // Clean and seed stock logs
    final feedLogs = await FirebaseFirestore.instance.collection('users').doc(uid).collection('stock_logs').get();
    for (var doc in feedLogs.docs) { await doc.reference.delete(); }
    
    await FirebaseFirestore.instance.collection('users').doc(uid).collection('stock_logs').add({
      'type': 'ADDITION',
      'amount_kg': 2000.0,
      'timestamp': Timestamp.fromDate(now.subtract(const Duration(days: 28))),
      'notes': 'Initial demo stock',
      'is_addition': true,
    });
  }
}
