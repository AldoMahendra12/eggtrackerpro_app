import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../repositories/egg_log_repository.dart';
import '../models/egg_log.dart';
import 'farm_state_provider.dart';
import 'cage_state_provider.dart';

// Repository Instance
final eggLogRepositoryProvider = Provider<EggLogRepository>((ref) {
  return EggLogRepository();
});

// A FutureProvider to automatically fetch the most recent logs (paginated/limited)
final recentLogsProvider = FutureProvider<List<EggLog>>((ref) async {
  final farmsAsync = ref.watch(farmsProvider);
  final farms = farmsAsync.value ?? [];
  if (farms.isEmpty) return [];

  final selectedFarmId = ref.watch(selectedFarmIdProvider) ?? farms.first.id;
  if (selectedFarmId == null) return [];

  final repo = ref.watch(eggLogRepositoryProvider);
  return await repo.getRecentLogs(selectedFarmId, limit: 50);
});

// --- CLOUD AGGREGATIONS (Saves MASSIVE Document Reads) ---

final todayTotalEggsProvider = FutureProvider<int>((ref) async {
  final logs = await ref.watch(todayLogsForFarmProvider.future);
  return logs.fold<int>(0, (sum, l) => sum + l.totalEggs);
});

final todayGoodEggsProvider = FutureProvider<int>((ref) async {
  final logs = await ref.watch(todayLogsForFarmProvider.future);
  return logs.fold<int>(0, (sum, l) => sum + l.goodEggs);
});

final thisMonthTotalEggsProvider = FutureProvider<int>((ref) async {
  final farmsAsync = ref.watch(farmsProvider);
  final farms = farmsAsync.value ?? [];
  if (farms.isEmpty) return 0;

  final selectedFarmId = ref.watch(selectedFarmIdProvider) ?? farms.first.id;
  if (selectedFarmId == null) return 0;

  final repo = ref.watch(eggLogRepositoryProvider);
  return await repo.getTotalEggsThisMonth(selectedFarmId);
});

// A FutureProvider to explicitly fetch ALL logs for today for the selected farm
// to calculate precise barn-level summaries without running into limit issues.
final todayLogsForFarmProvider = FutureProvider<List<EggLog>>((ref) async {
  final farmsAsync = ref.watch(farmsProvider);
  final farms = farmsAsync.value ?? [];
  if (farms.isEmpty) return [];

  final selectedFarmId = ref.watch(selectedFarmIdProvider) ?? farms.first.id;
  if (selectedFarmId == null) return [];

  final repo = ref.watch(eggLogRepositoryProvider);
  final now = DateTime.now();
  final startOfDay = DateTime(now.year, now.month, now.day);
  final endOfDay = DateTime(now.year, now.month, now.day, 23, 59, 59);

  final result = await repo.getLogsByRange(
    selectedFarmId,
    startOfDay,
    endOfDay,
    limit: 500, // Should be enough for today
  );

  return result['logs'] as List<EggLog>;
});

// Logic to calculate AVERAGE FCR for a specific cage over the visible period
final averageCageFcrProvider =
    FutureProvider.family<double, int>((ref, cageId) async {
  final logs = await ref.watch(recentLogsProvider.future);
  
  final cagesAsync = ref.read(currentFarmCagesProvider);
  final cageList = cagesAsync.value ?? [];
  final cage = cageList.firstWhere(
    (c) => c.id == cageId,
    orElse: () => throw Exception('Cage not found'),
  );

  // Filter logs for this cage
  final relevantLogs = logs.where((l) => l.cageId == cageId).toList();
  if (relevantLogs.isEmpty) return 0.0;

  // Group logs by date to calculate Daily FCR
  final Map<DateTime, List<EggLog>> logsByDate = {};
  for (final log in relevantLogs) {
    final dateKey = DateTime(log.date.year, log.date.month, log.date.day);
    logsByDate.putIfAbsent(dateKey, () => []).add(log);
  }

  double totalFcr = 0.0;
  int count = 0;

  for (final dateLogs in logsByDate.values) {
    int dailyTotalEggs = 0;
    double dailyActualFeed = 0.0;
    double dailyActualEggWeight = 0.0;
    
    for(final log in dateLogs) {
      dailyTotalEggs += log.totalEggs;
      dailyActualFeed += (log.feedKg ?? 0.0);
      dailyActualEggWeight += (log.eggWeightKg ?? 0.0);
    }
    
    if (dailyTotalEggs == 0) continue; // Skip days with no production

    double? fcr;
    
    // Determine daily feed: prioritize actual logged feed, otherwise use target
    final feedKg = (dailyActualFeed > 0)
        ? dailyActualFeed
        : (cage.totalBirds * cage.dailyFeedTargetGrams) / 1000.0;

    final isDuck = cage.birdType.toLowerCase().contains('duck');
    final avgWt = isDuck ? 0.07 : 0.062;

    if (dailyActualEggWeight > 0) {
      fcr = feedKg / dailyActualEggWeight;
    } else {
      final estimatedWeight = dailyTotalEggs * avgWt;
      fcr = (estimatedWeight > 0) ? feedKg / estimatedWeight : 0.0;
    }
    if (fcr > 0) {
      totalFcr += fcr;
      count++;
    }
  }

  return count > 0 ? totalFcr / count : 0.0;
});
