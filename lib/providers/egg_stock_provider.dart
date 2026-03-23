import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/egg_stock.dart';
import '../models/egg_stock_log.dart';
import '../repositories/egg_stock_repository.dart';

final eggStockRepositoryProvider = Provider<EggStockRepository>((ref) {
  return EggStockRepository();
});

final eggStockProvider = StreamProvider<EggStock>((ref) {
  return ref.watch(eggStockRepositoryProvider).watchStock();
});

final eggStockLogsProvider = StreamProvider<List<EggStockLog>>((ref) {
  return ref.watch(eggStockRepositoryProvider).watchLogs();
});

final eggStockAlertProvider = Provider<bool>((ref) {
  final stock = ref.watch(eggStockProvider).value;
  if (stock == null) return false;
  return stock.totalEggs <= stock.lowStockThreshold;
});
