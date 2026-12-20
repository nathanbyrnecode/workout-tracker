import 'dart:developer';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

part 'backend.g.dart';

/// The Supabase project the app talks to: sign-in, workouts, the exercise
/// library and the server functions all go to the same one.
///
/// Live is the default and the only project real users ever see. Dev is for
/// development and testing migrations; it is chosen from a hidden menu on
/// the welcome screen (tap the logo five times).
///
/// Publishable keys are meant to ship inside apps; row level security
/// protects the data.
enum Backend {
  live(
    label: 'Live',
    url: 'https://kxcxkducxaryjzzrtcpa.supabase.co',
    publishableKey: 'sb_publishable_bB5NM_o_iumfnA_AUzsBzA_9b28Je4m',
  ),
  dev(
    label: 'Dev',
    url: 'https://wulffycwbvyaywbtxiar.supabase.co',
    publishableKey: 'sb_publishable_YidJM6UuGLkjWUgNfDLKfQ_F0iyXnwW',
  );

  const Backend({
    required this.label,
    required this.url,
    required this.publishableKey,
  });

  final String label;
  final String url;
  final String publishableKey;

  static const fallback = Backend.live;

  /// The backend saved as [value], or [fallback] for anything else.
  static Backend parse(String? value) {
    for (final backend in values) {
      if (backend.name == value) {
        return backend;
      }
    }
    return fallback;
  }
}

/// Keeps the chosen backend on the device, so it survives restarts.
abstract interface class BackendStorage {
  /// The saved value, or null if none was ever chosen.
  Future<String?> read();

  Future<void> write(String value);
}

class FileBackendStorage implements BackendStorage {
  const FileBackendStorage();

  Future<File> _file() async {
    final directory = await getApplicationSupportDirectory();
    return File('${directory.path}/backend');
  }

  @override
  Future<String?> read() async {
    final file = await _file();
    if (!await file.exists()) {
      return null;
    }
    return (await file.readAsString()).trim();
  }

  @override
  Future<void> write(String value) async {
    final file = await _file();
    await file.writeAsString(value, flush: true);
  }
}

@Riverpod(keepAlive: true)
BackendStorage backendStorage(Ref ref) => const FileBackendStorage();

/// The saved backend, or live if none was saved or it cannot be read.
Future<Backend> readSavedBackend(BackendStorage storage) async {
  try {
    return Backend.parse(await storage.read());
  } catch (error, stackTrace) {
    log('Failed to read the saved backend.',
        error: error, stackTrace: stackTrace);
    return Backend.fallback;
  }
}

/// Connects Supabase to [backend], closing any earlier connection first.
/// Each project keeps its own saved session on the device, so switching
/// back finds the old sign-in again.
typedef BackendConnector = Future<void> Function(Backend backend);

bool _connected = false;

Future<void> connectSupabase(Backend backend) async {
  if (_connected) {
    await Supabase.instance.dispose();
    _connected = false;
  }
  await Supabase.initialize(
    url: backend.url,
    publishableKey: backend.publishableKey,
  );
  _connected = true;
}

@Riverpod(keepAlive: true)
BackendConnector backendConnector(Ref ref) => connectSupabase;
