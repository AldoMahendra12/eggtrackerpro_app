import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/egg_log.dart';
import '../providers/egg_log_state_provider.dart';
import '../providers/farm_state_provider.dart';
import '../providers/cage_state_provider.dart';
import '../providers/user_profile_provider.dart';
import '../providers/financial_report_provider.dart';

enum RevenueTimeframe { hari, minggu, bulan, tahun }

final revenueTimeframeProvider =
    StateProvider<RevenueTimeframe>((ref) => RevenueTimeframe.hari);

class RevenueData {
  final double totalRevenue;
  final Map<String, double> breakdown; // Grade -> Revenue contribution

  RevenueData({required this.totalRevenue, required this.breakdown});
}

final revenueProvider = FutureProvider<RevenueData>((ref) async {
  final timeframe = ref.watch(revenueTimeframeProvider);
  final farmId = ref.watch(selectedFarmIdProvider);
  if (farmId == null) return RevenueData(totalRevenue: 0.0, breakdown: {});

  final cagesAsync = ref.watch(currentFarmCagesProvider);
  final userProfile = ref.watch(userProfileProvider).value;
  final currentPrice =
      (userProfile?['current_egg_price'] as num?)?.toDouble() ?? 0.0;
  
  // Use the new egg price cards
  final eggPriceCards = await ref.watch(eggPriceCardsProvider.future);
  
  if (cagesAsync.isLoading) {
    return RevenueData(totalRevenue: 0.0, breakdown: {});
  }
  final cages = cagesAsync.value ?? [];
  if (cages.isEmpty) return RevenueData(totalRevenue: 0.0, breakdown: {});

  // Create a map for quick cage lookup
  final cageMap = {for (var c in cages) c.id: c};

  DateTime start;
  DateTime now = DateTime.now();

  switch (timeframe) {
    case RevenueTimeframe.hari:
      start = DateTime(now.year, now.month, now.day);
      break;
    case RevenueTimeframe.minggu:
      start = now.subtract(Duration(days: now.weekday - 1));
      start = DateTime(start.year, start.month, start.day);
      break;
    case RevenueTimeframe.bulan:
      start = DateTime(now.year, now.month, 1);
      break;
    case RevenueTimeframe.tahun:
      start = DateTime(now.year, 1, 1);
      break;
  }

  final repo = ref.read(eggLogRepositoryProvider);
  final result = await repo.getLogsByRange(farmId, start, now, limit: 1000);
  final List<EggLog> logs = result['logs'] as List<EggLog>;

  double totalRevenue = 0.0;
  Map<String, double> breakdown = {};

  for (var log in logs) {
    final cage = cageMap[log.cageId];
    if (cage == null) continue;
    
    // Determine the base calculation unit: duck is per egg, chicken is per kg usually, or vice versa?
    // Wait, let's use the new egg price cards. If a user sets price cards, we can assume weight or count basis depending on setup.
    // Let's use `log.eggPrice` if available historically, or fallback to the BEST matched price card.
    // If cards are empty, we fall back to `currentPrice` from profile.
    
    double defaultPricePerKg = eggPriceCards.isNotEmpty 
      ? eggPriceCards.first.pricePerKg 
      : currentPrice;

    if (log.grades != null && log.grades!.isNotEmpty) {
      final isDuck = cage.birdType.toLowerCase().contains('duck');
      log.grades!.forEach((gradeKey, value) {
        // 1. Try log-specific price first
        double? price = log.gradePrices?[gradeKey];

        // 2. Fallback to matched price card
        if (price == null || price <= 0) {
          final card = eggPriceCards.firstWhere(
            (c) => c.id == gradeKey || c.label.toLowerCase() == gradeKey.toLowerCase(),
            orElse: () => EggPriceCard(id: '', label: '', pricePerKg: defaultPricePerKg),
          );
          price = card.pricePerKg;
        }

        // 3. Fallback to default
        if (price <= 0) price = defaultPricePerKg;

        // For chicken: grades are in pieces (butir), convert to kg using 0.062 kg/egg
        // For duck: grades are pieces, price is per-egg
        final effectiveValue = isDuck ? value : (value * 0.062);
        final revenue = effectiveValue * price;
        totalRevenue += revenue;
        breakdown[gradeKey] = (breakdown[gradeKey] ?? 0) + revenue;
      });
    }
 else {
      double fallbackPrice = log.eggPrice ?? defaultPricePerKg;

      final isDuck = cage.birdType.toLowerCase().contains('duck');
      
      // Calculate revenue based on weight or un-specified total eggs
      if (isDuck) {
        // Typically duck eggs priced per piece
        final revenue = log.totalEggs * fallbackPrice;
        totalRevenue += revenue;
        breakdown['unspecified'] = (breakdown['unspecified'] ?? 0) + revenue;
      } else {
        // Typically chicken eggs priced per kg
        double weight = log.eggWeightKg ?? (log.totalEggs * 0.062);
        final revenue = weight * fallbackPrice;
        totalRevenue += revenue;
        breakdown['unspecified'] = (breakdown['unspecified'] ?? 0) + revenue;
      }
    }
  }

  return RevenueData(totalRevenue: totalRevenue, breakdown: breakdown);
});

