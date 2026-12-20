import 'dart:developer';

import 'package:gym_tracker_app/data/backend.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'backend_state.g.dart';

/// The backend Supabase was connected to before the app started. `main`
/// overrides it with the saved choice.
@Riverpod(keepAlive: true)
Backend startupBackend(Ref ref) => Backend.fallback;

/// The backend in use. Changed only from the welcome screen, while signed
/// out, so no workouts or session are loaded when it switches.
@Riverpod(keepAlive: true)
class BackendNotifier extends _$BackendNotifier {
  bool _switching = false;

  @override
  Backend build() => ref.read(startupBackendProvider);

  /// Reconnects Supabase to [backend] and saves the choice. Does nothing if
  /// it is already in use or another switch is under way. If connecting
  /// fails, the error is passed on and nothing is saved.
  Future<void> select(Backend backend) async {
    if (backend == state || _switching) {
      return;
    }
    _switching = true;
    try {
      await ref.read(backendConnectorProvider)(backend);
      state = backend;
      try {
        await ref.read(backendStorageProvider).write(backend.name);
      } catch (error, stackTrace) {
        log('Failed to save the backend.',
            error: error, stackTrace: stackTrace);
      }
    } finally {
      _switching = false;
    }
  }
}
