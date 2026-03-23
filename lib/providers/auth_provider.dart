import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/auth_service.dart';

// Provides a single instance of AuthService
final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService();
});

// Provides a Stream of the User's authentication state
final authStateProvider = StreamProvider<User?>((ref) {
  final authService = ref.watch(authServiceProvider);
  return authService.authStateChanges;
});

// A quick provider to get the current UID synchronously (throws exception if null)
final currentUserIdProvider = Provider<String>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) {
    throw Exception('User is not authenticated');
  }
  return user.uid;
});
