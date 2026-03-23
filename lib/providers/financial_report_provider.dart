import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/egg_log.dart';
import '../models/farm.dart';
import '../providers/egg_log_state_provider.dart';
import '../providers/farm_state_provider.dart';
import '../providers/cage_state_provider.dart';
import '../providers/user_profile_provider.dart';

// ─── Time-period enum (shared with revenue) ───────────────────────────────────
enum FinancialTimeframe { day, week, month, year }

final financialTimeframeProvider =
    StateProvider<FinancialTimeframe>((ref) => FinancialTimeframe.month);

// ─── Data models ──────────────────────────────────────────────────────────────

class PeriodicEntry {
  final String label;
  final double revenue;
  final double feedCost;
  final double otherCost;

  PeriodicEntry({
    required this.label,
    required this.revenue,
    required this.feedCost,
    required this.otherCost,
  });

  double get netProfit => revenue - feedCost - otherCost;
}

class FinancialReportData {
  final double totalRevenue;
  final double totalFeedCost;
  final double totalOtherCost;
  final List<PeriodicEntry> breakdown;
  final List<CustomCostEntry> customCosts;
  final double feedPricePerKg;

  FinancialReportData({
    required this.totalRevenue,
    required this.totalFeedCost,
    required this.totalOtherCost,
    required this.breakdown,
    required this.customCosts,
    required this.feedPricePerKg,
  });

  double get netProfit => totalRevenue - totalFeedCost - totalOtherCost;
  double get profitMargin =>
      totalRevenue > 0 ? (netProfit / totalRevenue) * 100 : 0.0;
}

class CustomCostEntry {
  final String label;
  final double amount;

  CustomCostEntry({required this.label, required this.amount});

  Map<String, dynamic> toMap() => {'label': label, 'amount': amount};

  factory CustomCostEntry.fromMap(Map<String, dynamic> map) => CustomCostEntry(
        label: map['label'] as String? ?? '',
        amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
      );
}

class FinancialSettings {
  final double feedPricePerKg;
  final double feedCostPerMonth; // Fixed monthly feed cost
  final double otherCostsPerMonth;
  final List<CustomCostEntry> customCosts;

  const FinancialSettings({
    this.feedPricePerKg = 0.0,
    this.feedCostPerMonth = 0.0,
    this.otherCostsPerMonth = 0.0,
    this.customCosts = const [],
  });

  Map<String, dynamic> toMap() => {
        'feed_price_per_kg': feedPricePerKg,
        'feed_cost_per_month': feedCostPerMonth,
        'other_costs_per_month': otherCostsPerMonth,
        'custom_costs': customCosts.map((c) => c.toMap()).toList(),
      };

  factory FinancialSettings.fromMap(Map<String, dynamic> map) {
    final customList = map['custom_costs'] as List<dynamic>? ?? [];
    return FinancialSettings(
      feedPricePerKg: (map['feed_price_per_kg'] as num?)?.toDouble() ?? 0.0,
      feedCostPerMonth: (map['feed_cost_per_month'] as num?)?.toDouble() ?? 0.0,
      otherCostsPerMonth:
          (map['other_costs_per_month'] as num?)?.toDouble() ?? 0.0,
      customCosts: customList
          .map((e) => CustomCostEntry.fromMap(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

// ─── Egg Price Cards ─────────────────────────────────────────────────────────

class EggPriceCard {
  final String id;
  final String label;
  final double pricePerKg;

  EggPriceCard({
    required this.id,
    required this.label,
    required this.pricePerKg,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'label': label,
        'price_per_kg': pricePerKg,
      };

  EggPriceCard copyWith({String? id, String? label, double? pricePerKg}) {
    return EggPriceCard(
      id: id ?? this.id,
      label: label ?? this.label,
      pricePerKg: pricePerKg ?? this.pricePerKg,
    );
  }

  factory EggPriceCard.fromMap(Map<String, dynamic> map) => EggPriceCard(
        id: map['id'] as String? ?? '',
        label: map['label'] as String? ?? '',
        pricePerKg: (map['price_per_kg'] as num?)?.toDouble() ?? 0.0,
      );
}

final eggPriceCardsProvider = FutureProvider<List<EggPriceCard>>((ref) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return [];

  final farmId = ref.watch(selectedFarmIdProvider);
  if (farmId == null) return [];

  final farms = ref.watch(farmsProvider).value ?? [];
  final currentFarm = farms.firstWhere((f) => f.id == farmId, 
      orElse: () => Farm(name: '', createdDate: DateTime.now()));

  final isDuckType = currentFarm.animalType?.toLowerCase().contains('duck') ?? false;
  final farmGrades = List<String>.from(currentFarm.eggGrades ?? (isDuckType 
      ? ['grade_a', 'grade_b', 'grade_c'] 
      : ['brown', 'white']));
  if (!farmGrades.contains('broken')) {
    farmGrades.add('broken');
  }

  final doc = await FirebaseFirestore.instance
      .collection('users')
      .doc(uid)
      .collection('settings')
      .doc('egg_price_cards_$farmId') // Per farm price cards
      .get();

  // Try to find LATEST grade prices from real logs first (sticky prices)
  final latestLogDoc = await FirebaseFirestore.instance
      .collection('users')
      .doc(uid)
      .collection('farms')
      .doc(farmId.toString())
      .collection('egg_logs')
      .orderBy('date', descending: true)
      .limit(5) // some logs might not have prices
      .get();
  
  Map<String, double>? latestGradePrices;
  for (var d in latestLogDoc.docs) {
    final log = EggLog.fromMap(d.data());
    if (log.gradePrices != null && log.gradePrices!.isNotEmpty) {
      latestGradePrices = log.gradePrices;
      break;
    }
  }

  List<EggPriceCard> cards = [];
  if (doc.exists && doc.data() != null && doc.data()!['cards'] != null) {
    final list = doc.data()!['cards'] as List<dynamic>;
    cards = list
        .map((e) => EggPriceCard.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  // Sync with farm grades
  List<EggPriceCard> syncedCards = [];
  for (var grade in farmGrades) {
    // 1. Try LATEST LOG entry prices first (requested "sticky" behavior)
    final latestPrice = latestGradePrices?[grade];

    // 2. Try existing settings cards
    final existingSetting = cards.firstWhere(
      (c) => c.label.toLowerCase() == grade.toLowerCase() || c.id == grade,
      orElse: () => EggPriceCard(id: '', label: '', pricePerKg: 0),
    );

    if (latestPrice != null && latestPrice > 0) {
      syncedCards.add(EggPriceCard(id: grade, label: grade, pricePerKg: latestPrice));
      continue;
    }
    
    if (existingSetting.pricePerKg > 0) {
      syncedCards.add(existingSetting.copyWith(label: grade, id: grade));
      continue;
    }

    // Default fallback
    double defaultPrice = isDuckType ? 2500 : 25000;
    if (grade.toLowerCase().contains('a')) defaultPrice = 3000;
    if (grade.toLowerCase().contains('b')) defaultPrice = 2500;
    if (grade.toLowerCase().contains('c')) defaultPrice = 2000;
    if (grade.toLowerCase().contains('white')) defaultPrice = 24000;
    
    syncedCards.add(EggPriceCard(id: grade, label: grade, pricePerKg: defaultPrice));
  }

  return syncedCards;
});

Future<void> saveEggPriceCards(List<EggPriceCard> cards, String? farmId) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null || farmId == null) return;

  await FirebaseFirestore.instance
      .collection('users')
      .doc(uid)
      .collection('settings')
      .doc('egg_price_cards_$farmId')
      .set({
    'cards': cards.map((c) => c.toMap()).toList(),
  }, SetOptions(merge: true));
}

// ─── Financial Settings Provider ─────────────────────────────────────────────

final financialSettingsProvider = StreamProvider<FinancialSettings>((ref) {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return Stream.value(const FinancialSettings());

  return FirebaseFirestore.instance
      .collection('users')
      .doc(uid)
      .collection('settings')
      .doc('financial_settings')
      .snapshots()
      .map((doc) => doc.exists
          ? FinancialSettings.fromMap(doc.data() as Map<String, dynamic>)
          : const FinancialSettings());
});

Future<void> saveFinancialSettings(FinancialSettings settings) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return;
  await FirebaseFirestore.instance
      .collection('users')
      .doc(uid)
      .collection('settings')
      .doc('financial_settings')
      .set(settings.toMap(), SetOptions(merge: true));
}

// ─── Main Financial Report Provider ──────────────────────────────────────────

final financialReportProvider =
    FutureProvider<FinancialReportData>((ref) async {
  final timeframe = ref.watch(financialTimeframeProvider);
  final farmId = ref.watch(selectedFarmIdProvider);
  if (farmId == null) {
    return FinancialReportData(
      totalRevenue: 0,
      totalFeedCost: 0,
      totalOtherCost: 0,
      breakdown: [],
      customCosts: [],
      feedPricePerKg: 0,
    );
  }

  final cagesAsync = ref.watch(currentFarmCagesProvider);
  final userProfile = ref.watch(userProfileProvider).value;
  final currentPrice =
      (userProfile?['current_egg_price'] as num?)?.toDouble() ?? 0.0;

  final financialSettAsync = ref.watch(financialSettingsProvider);
  if (financialSettAsync.isLoading || cagesAsync.isLoading) {
    return FinancialReportData(
      totalRevenue: 0,
      totalFeedCost: 0,
      totalOtherCost: 0,
      breakdown: [],
      customCosts: [],
      feedPricePerKg: 0,
    );
  }

  final financialSett = financialSettAsync.value ?? const FinancialSettings();
  final cages = cagesAsync.value ?? [];
  final now = DateTime.now();
  final start = FinancialCalculator.getStartDate(timeframe, now);

  final repo = ref.read(eggLogRepositoryProvider);
  final result = await repo.getLogsByRange(farmId, start, now, limit: 2000);
  final List<EggLog> logs = result['logs'] as List<EggLog>;
  final eggPriceCards = await ref.read(eggPriceCardsProvider.future);

  return FinancialCalculator.calculate(
    logs: logs,
    eggPriceCards: eggPriceCards,
    cages: cages,
    financialSett: financialSett,
    currentEggPrice: currentPrice,
    start: start,
    end: now,
    timeframe: timeframe,
  );
});

class FinancialCalculator {
  static DateTime getStartDate(FinancialTimeframe timeframe, DateTime now) {
    switch (timeframe) {
      case FinancialTimeframe.day:
        return DateTime(now.year, now.month, now.day);
      case FinancialTimeframe.week:
        final start = now.subtract(Duration(days: now.weekday - 1));
        return DateTime(start.year, start.month, start.day);
      case FinancialTimeframe.month:
        return DateTime(now.year, now.month, 1);
      case FinancialTimeframe.year:
        return DateTime(now.year, 1, 1);
    }
  }

  static FinancialReportData calculate({
    required List<EggLog> logs,
    required List<EggPriceCard> eggPriceCards,
    required List<dynamic> cages,
    required FinancialSettings financialSett,
    required double currentEggPrice,
    required DateTime start,
    required DateTime end,
    FinancialTimeframe? timeframe,
  }) {
    final Map<int?, dynamic> cageMap = {
      for (var c in cages) (c as dynamic).id: c
    };

    double totalRevenue = 0.0;
    double totalFeedCost = 0.0;

    for (var log in logs) {
      final cage = cageMap[log.cageId];
      if (cage == null) continue;

      final isDuck = cage.birdType.toLowerCase().contains('duck');

      if (log.grades != null && log.grades!.isNotEmpty) {
        log.grades!.forEach((gradeKey, value) {
          // 1. Try log-specific price first
          double? price = log.gradePrices?[gradeKey];
          
          // 2. Fallback to settings card
          if (price == null || price <= 0) {
            final card = eggPriceCards.firstWhere(
              (c) => c.id == gradeKey || c.label.toLowerCase() == gradeKey.toLowerCase(),
              orElse: () => EggPriceCard(id: '', label: '', pricePerKg: 0.0),
            );
            price = card.pricePerKg;
          }

          // 3. Last fallback to generic price if still 0
          if (price <= 0) price = currentEggPrice;
          
          // For chicken: grades are pieces (butir), convert to kg for revenue
          // For duck: grades are pieces, price is per-egg
          final effectiveValue = isDuck ? value : (value * 0.062);
          totalRevenue += effectiveValue * price;
        });
      } else if (log.eggPrice != null && log.eggPrice! > 0) {
        if (isDuck) {
          totalRevenue += log.totalEggs * log.eggPrice!;
        } else {
          double weight = log.eggWeightKg ?? (log.totalEggs * 0.062);
          totalRevenue += weight * log.eggPrice!;
        }
      } else {
        double fallbackPrice = currentEggPrice;

        if (eggPriceCards.isNotEmpty) {
          fallbackPrice = eggPriceCards.first.pricePerKg;
        }

        if (isDuck) {
          totalRevenue += log.totalEggs * fallbackPrice;
        } else {
          double weight = log.eggWeightKg ?? (log.totalEggs * 0.062);
          totalRevenue += weight * fallbackPrice;
        }
      }

      // Calculate Feed Cost
      if (financialSett.feedPricePerKg > 0) {
        double feedUsedKg = log.feedKg ?? 0.0;
        if (feedUsedKg <= 0) {
          feedUsedKg = (cage.totalBirds * cage.dailyFeedTargetGrams) / 1000.0;
        }
        totalFeedCost += feedUsedKg * financialSett.feedPricePerKg;
      }
    }

    final int totalDays = end.difference(start).inDays + 1;
    final double baseMonthlyOther = financialSett.otherCostsPerMonth +
        financialSett.customCosts.fold(0.0, (s, c) => s + c.amount);
    final double baseMonthlyFeed = financialSett.feedCostPerMonth;

    double otherCostForPeriod = 0;
    double fixedFeedCostForPeriod = 0;
    if (timeframe != null) {
      final multiplier = timeframe == FinancialTimeframe.year
          ? 12.0
          : timeframe == FinancialTimeframe.month
              ? 1.0
              : timeframe == FinancialTimeframe.week
                  ? 1 / 4.0
                  : totalDays / 30.0;
      otherCostForPeriod = baseMonthlyOther * multiplier;
      fixedFeedCostForPeriod = baseMonthlyFeed * multiplier;
    } else {
      // For custom ranges, use daily pro-rating
      otherCostForPeriod = (baseMonthlyOther / 30) * totalDays;
      fixedFeedCostForPeriod = (baseMonthlyFeed / 30) * totalDays;
    }

    final List<PeriodicEntry> breakdown = timeframe != null
        ? _buildBreakdown(
            logs,
            eggPriceCards,
            cageMap,
            financialSett,
            timeframe,
            start,
            end,
            currentEggPrice,
            baseMonthlyOther,
            baseMonthlyFeed)
        : [];

    return FinancialReportData(
      totalRevenue: totalRevenue,
      totalFeedCost: totalFeedCost + fixedFeedCostForPeriod,
      totalOtherCost: otherCostForPeriod,
      breakdown: breakdown,
      customCosts: financialSett.customCosts,
      feedPricePerKg: financialSett.feedPricePerKg,
    );
  }

  static List<PeriodicEntry> _buildBreakdown(
    List<EggLog> logs,
    List<EggPriceCard> eggPriceCards,
    Map<int?, dynamic> cageMap,
    FinancialSettings settings,
    FinancialTimeframe timeframe,
    DateTime start,
    DateTime now,
    double fallbackPrice,
    double baseMonthlyOther,
    double baseMonthlyFeed,
  ) {
    final entries = <PeriodicEntry>[];

    if (timeframe == FinancialTimeframe.day) {
      final barnGroups = <int, List<EggLog>>{};
      for (final log in logs) {
        barnGroups.putIfAbsent(log.cageId, () => []).add(log);
      }
      barnGroups.forEach((cageId, barnLogs) {
        final cage = cageMap[cageId];
        final label = cage?.name ?? 'Barn $cageId';
        entries.add(_calcEntry(
            label, barnLogs, eggPriceCards, cageMap, settings, fallbackPrice));
      });
      // Add general expenses (pro-rated other costs) for the day
      if (baseMonthlyOther > 0 || baseMonthlyFeed > 0) {
        entries.add(PeriodicEntry(
          label: 'General Expenses',
          revenue: 0,
          feedCost: baseMonthlyFeed / 30,
          otherCost: baseMonthlyOther / 30,
        ));
      }
    } else if (timeframe == FinancialTimeframe.week) {
      final dailyOther = baseMonthlyOther / 30;
      final dailyFeedFixed = baseMonthlyFeed / 30;
      for (int i = 0; i <= now.difference(start).inDays; i++) {
        final day = start.add(Duration(days: i));
        final dayLogs = logs
            .where((l) =>
                l.date.year == day.year &&
                l.date.month == day.month &&
                l.date.day == day.day)
            .toList();
        final label = '${day.day}/${day.month}';
        entries.add(_calcEntry(label, dayLogs, eggPriceCards, cageMap, settings,
            fallbackPrice,
            overrideOtherCost: dailyOther,
            overrideFixedFeed: dailyFeedFixed));
      }
    } else if (timeframe == FinancialTimeframe.month) {
      final weeklyOther = baseMonthlyOther / 4;
      final weeklyFeedFixed = baseMonthlyFeed / 4;
      DateTime weekStart = start;
      int weekNum = 1;
      while (weekStart.isBefore(now)) {
        final weekEnd = weekStart.add(const Duration(days: 6));
        final effectiveEnd = weekEnd.isAfter(now) ? now : weekEnd;
        final weekLogs = logs
            .where((l) =>
                !l.date.isBefore(weekStart) && !l.date.isAfter(effectiveEnd))
            .toList();
        entries.add(_calcEntry(
          'W$weekNum (${weekStart.day}/${weekStart.month}–${effectiveEnd.day}/${effectiveEnd.month})',
          weekLogs,
          eggPriceCards,
          cageMap,
          settings,
          fallbackPrice,
          overrideOtherCost: weeklyOther,
          overrideFixedFeed: weeklyFeedFixed,
        ));
        weekStart = weekStart.add(const Duration(days: 7));
        weekNum++;
      }
    } else {
      for (int m = 1; m <= now.month; m++) {
        final mLogs = logs
            .where((l) => l.date.month == m && l.date.year == now.year)
            .toList();
        final entry = _calcEntry(
          _monthName(m),
          mLogs,
          eggPriceCards,
          cageMap,
          settings,
          fallbackPrice,
          overrideOtherCost: baseMonthlyOther,
          overrideFixedFeed: baseMonthlyFeed,
        );
        entries.add(entry);
      }
    }
    return entries;
  }

  static PeriodicEntry _calcEntry(
    String label,
    List<EggLog> logs,
    List<EggPriceCard> eggPriceCards,
    Map<int?, dynamic> cageMap,
    FinancialSettings settings,
    double fallbackPrice, {
    double? overrideOtherCost,
    double? overrideFixedFeed,
  }) {
    double rev = 0;
    double feed = 0;

    for (final log in logs) {
      final cage = cageMap[log.cageId];
      final isDuck = cage?.birdType.toLowerCase().contains('duck') ?? false;

      if (log.grades != null && log.grades!.isNotEmpty) {
        log.grades!.forEach((k, v) {
          // 1. Try log-specific price first
          double? p = log.gradePrices?[k];

          // 2. Fallback to settings card
          if (p == null || p <= 0) {
            final card = eggPriceCards.firstWhere(
              (c) => c.id == k || c.label.toLowerCase() == k.toLowerCase(),
              orElse: () => EggPriceCard(id: '', label: '', pricePerKg: 0.0),
            );
            p = card.pricePerKg;
          }

          // 3. Last fallback
          if (p <= 0) p = fallbackPrice;

          // For chicken: grades are pieces (butir), convert to kg for revenue
          // For duck: grades are pieces, price is per-egg
          final effectiveValue = isDuck ? v : (v * 0.062);
          rev += effectiveValue * p;
        });
      } else if (log.eggPrice != null && log.eggPrice! > 0) {
        if (isDuck) {
          rev += log.totalEggs * log.eggPrice!;
        } else {
          final w = log.eggWeightKg ?? (log.totalEggs * 0.062);
          rev += w * log.eggPrice!;
        }
      } else {
        double fp = fallbackPrice;

        if (eggPriceCards.isNotEmpty) {
          fp = eggPriceCards.first.pricePerKg;
        }

        if (isDuck) {
          rev += log.totalEggs * fp;
        } else {
          final w = log.eggWeightKg ?? (log.totalEggs * 0.062);
          rev += w * fp;
        }
      }

      // Calculate Feed Cost for Breakdown Entry
      if (settings.feedPricePerKg > 0) {
        double feedUsedKg = log.feedKg ?? 0.0;
        if (feedUsedKg <= 0 && cage != null) {
          feedUsedKg = (cage.totalBirds * cage.dailyFeedTargetGrams) / 1000.0;
        }
        feed += feedUsedKg * settings.feedPricePerKg;
      }
    }

    return PeriodicEntry(
      label: label,
      revenue: rev,
      feedCost: feed + (overrideFixedFeed ?? 0),
      otherCost: overrideOtherCost ?? 0,
    );
  }

  static String _monthName(int m) {
    const months = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return months[m];
  }
}
