import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker_app/state/backend_state.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The client for the backend in use. Rebuilt when the backend changes, so
/// every read after a switch gets the new connection.
final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  ref.watch(backendProvider);
  return Supabase.instance.client;
});
