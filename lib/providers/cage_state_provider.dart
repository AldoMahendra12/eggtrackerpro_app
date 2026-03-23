import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../repositories/cage_repository.dart';
import '../models/cage.dart';
import 'farm_state_provider.dart';

// Repository Instance
final cageRepositoryProvider = Provider<CageRepository>((ref) {
  return CageRepository();
});

// This provider automatically listens to the selectedFarmIdProvider.
// When the user taps a different farm, this provider immediately refetches only those specific cages.
final currentFarmCagesProvider = FutureProvider<List<Cage>>((ref) async {
  final farmsAsync = ref.watch(farmsProvider);
  final farms = farmsAsync.value ?? [];
  if (farms.isEmpty) return [];

  final selectedFarmId = ref.watch(selectedFarmIdProvider) ?? farms.first.id;
  if (selectedFarmId == null) return [];

  final repo = ref.watch(cageRepositoryProvider);
  return await repo.getCagesByFarm(selectedFarmId);
});

// Holds the currently selected cage ID for the Dashboard's Today Summary
final dashboardSelectedCageIdProvider = StateProvider<int?>((ref) => null);

// Holds the currently selected cage ID for the Analytics FCR Card
final analyticsSelectedCageIdProvider = StateProvider<int?>((ref) => null);
