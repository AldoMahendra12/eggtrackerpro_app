import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'auth_provider.dart';

// Provides a map of the current user's Firestore document
final userProfileProvider = StreamProvider<Map<String, dynamic>?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(null);

  final firestore = FirebaseFirestore.instance;
  return firestore
      .collection('users')
      .doc(user.uid)
      .snapshots()
      .map((snapshot) => snapshot.data());
});

final premiumBypassProvider = StateProvider<bool>((ref) => false);

final isPremiumProvider = Provider<bool>((ref) {
  if (ref.watch(premiumBypassProvider)) return true;

  final profile = ref.watch(userProfileProvider).value;
  if (profile == null) return false;

  final bool isPremium = profile['premium_status'] == true;

  // Also check if premium_until exists and hasn't expired
  if (isPremium && profile.containsKey('premium_until')) {
    final timestamp = profile['premium_until'] as Timestamp?;
    if (timestamp != null && timestamp.toDate().isBefore(DateTime.now())) {
      return false; // Expired
    }
  }

  return isPremium;
});
