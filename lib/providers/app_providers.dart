import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/supabase_config.dart';
import '../l10n/locale_controller.dart';
import '../models/user_profile.dart';
import '../services/connectivity_service.dart';
import '../services/location_service.dart';

bool _hasActiveConnection(List<ConnectivityResult> results) {
  if (results.isEmpty) return false;
  return results.any((result) => result != ConnectivityResult.none);
}

final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return SupabaseConfig.client;
});

final connectivityServiceProvider = Provider<ConnectivityService>((ref) {
  final service = ConnectivityService();
  ref.onDispose(service.dispose);
  return service;
});

final isOnlineProvider = StreamProvider<bool>((ref) async* {
  final connectivity = Connectivity();
  final initialResults = await connectivity.checkConnectivity();
  yield _hasActiveConnection(initialResults);

  await for (final results in connectivity.onConnectivityChanged) {
    yield _hasActiveConnection(results);
  }
});

final locationServiceProvider = Provider<LocationService>((ref) {
  return LocationService();
});

final selectedLocationProvider = StateProvider<UserCoordinates>((ref) {
  return const UserCoordinates(
    latitude: 7.9975,
    longitude: 124.2602,
    label: 'MSU Main Campus, Marawi City',
    isFallback: true,
  );
});

final prototypeSessionProfileProvider =
    StateProvider<UserProfile?>((ref) => null);

final authStateProvider = StreamProvider<AuthState>((ref) {
  return ref.watch(supabaseClientProvider).auth.onAuthStateChange;
});

final currentProfileProvider = FutureProvider<UserProfile?>((ref) async {
  final protoProfile = ref.watch(prototypeSessionProfileProvider);
  if (protoProfile != null) {
    return protoProfile;
  }

  final client = ref.watch(supabaseClientProvider);
  final authState = await ref.watch(authStateProvider.future);
  final user = authState.session?.user ?? client.auth.currentUser;

  if (user == null) return null;

  final data =
      await client.from('profiles').select().eq('id', user.id).maybeSingle();

  if (data == null) return null;
  return UserProfile.fromJson(data);
});

final isCompletingRegistrationProvider = StateProvider<bool>((ref) => false);

final savedProductIdsProvider = StateProvider<Set<String>>((ref) => <String>{});

final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.light);

/// Active UI language code ('en', 'fil', 'ceb', 'mrw').
final appLanguageProvider = Provider<String>((ref) {
  return ref.watch(localeControllerProvider).languageCode;
});
