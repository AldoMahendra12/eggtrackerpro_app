import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/feed_stock.dart';
import '../models/stock_log.dart';
import '../repositories/feed_repository.dart';
import 'cage_state_provider.dart';

final feedRepositoryProvider =
    Provider<FeedRepository>((ref) => FeedRepository());

final feedStockProvider = StreamProvider<FeedStock>((ref) {
  return ref.watch(feedRepositoryProvider).watchFeedStock();
});

final stockLogsProvider = StreamProvider<List<StockLog>>((ref) {
  return ref.watch(feedRepositoryProvider).watchStockLogs();
});

final feedAlertProvider = Provider<FeedAlertStatus>((ref) {
  final stockAsync = ref.watch(feedStockProvider);
  final cagesAsync = ref.watch(currentFarmCagesProvider);

  if (stockAsync.hasValue && cagesAsync.hasValue) {
    final stock = stockAsync.value;
    final cages = cagesAsync.value;

    // Null-safe guard even inside hasValue (handles edge case with null data)
    if (stock == null || cages == null) {
      return FeedAlertStatus(daysRemaining: 99.0, isLowStock: false);
    }

    double dailyTargetKg = cages.fold(0.0, (sum, cage) {
      return sum + (cage.totalBirds * cage.dailyFeedTargetGrams) / 1000;
    });

    if (dailyTargetKg <= 0) {
      return FeedAlertStatus(daysRemaining: 99.0, isLowStock: false);
    }

    final daysRemaining = stock.currentStockKg / dailyTargetKg;
    return FeedAlertStatus(
      daysRemaining: daysRemaining,
      isLowStock: daysRemaining <= 3,
    );
  }

  return FeedAlertStatus(daysRemaining: 0.0, isLowStock: false);
});
