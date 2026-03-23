import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../repositories/farm_repository.dart';
import '../models/farm.dart';

// Repository Instance
final farmRepositoryProvider = Provider<FarmRepository>((ref) {
  return FarmRepository();
});

// A FutureProvider to automatically fetch the user's farms
final farmsProvider = FutureProvider<List<Farm>>((ref) async {
  final repo = ref.watch(farmRepositoryProvider);
  return await repo.getFarms();
});

// A StateProvider to hold the currently selected farm ID (useful for filtering/navigation)
final selectedFarmIdProvider = StateProvider<int?>((ref) => null);
