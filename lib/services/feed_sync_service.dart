import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/farm_state_provider.dart';
import '../providers/cage_state_provider.dart';
import '../providers/feed_provider.dart';

final feedSyncServiceProvider = Provider<FeedSyncService>((ref) {
  return FeedSyncService(ref);
});

class FeedSyncService {
  final Ref _ref;

  FeedSyncService(this._ref);

  Future<void> checkAndSync() async {
    final farmId = _ref.read(selectedFarmIdProvider);
    if (farmId == null) return;

    final feedRepo = _ref.read(feedRepositoryProvider);
    final cageRepo = _ref.read(cageRepositoryProvider);

    // 1. Fetch data
    final cages = await cageRepo.getCagesByFarm(farmId);
    if (cages.isEmpty) return;

    // Use a one-time get for stock to check timestamp
    final stockDoc = await feedRepo.watchFeedStock().first;

    final lastUpdate = stockDoc.lastDecayTimestamp ?? DateTime.now();
    final now = DateTime.now();
    final daysPassed = now.difference(lastUpdate).inDays;

    if (daysPassed >= 1) {
      // 2. Calculate daily target
      double dailyTargetKg = cages.fold(0.0, (sum, cage) {
        return sum + (cage.totalBirds * (cage.dailyFeedTargetGrams)) / 1000;
      });

      if (dailyTargetKg > 0) {
        // 3. Perform Transaction
        await feedRepo.syncFeedStock(dailyTargetKg, daysPassed);
      }
    }
  }
}
