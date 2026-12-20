import 'dart:developer';
import 'dart:io';

import 'package:flutter/foundation.dart';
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
/// Each project's saved session is stored under its own key, so one never
/// signs in to the other.
typedef BackendConnector = Future<void> Function(Backend backend);

/// The backend Supabase is connected to, or null before the first connect.
Backend? _connectedTo;

Future<void> connectSupabase(Backend backend) async {
  _connectedTo = await switchConnection(
    to: backend,
    from: _connectedTo,
    close: Supabase.instance.dispose,
    open: (backend) => Supabase.initialize(
      url: backend.url,
      publishableKey: backend.publishableKey,
    ),
  );
}

/// Closes the connection to [from], if any, and opens one to [to]. Returns
/// the backend connected afterwards.
///
/// If opening [to] fails, the connection to [from] is opened again before
/// the error is passed on, so the app is never left with no connection. If
/// that fails too, the original error is still the one passed on.
@visibleForTesting
Future<Backend> switchConnection({
  required Backend to,
  required Backend? from,
  required Future<void> Function() close,
  required Future<void> Function(Backend backend) open,
}) async {
  if (from != null) {
    await close();
  }
  try {
    await open(to);
    return to;
  } catch (error, stackTrace) {
    if (from != null) {
      try {
        await open(from);
      } catch (reopenError, reopenStackTrace) {
        log('Could not reconnect to the ${from.name} backend.',
            error: reopenError, stackTrace: reopenStackTrace);
      }
    }
    Error.throwWithStackTrace(error, stackTrace);
  }
}

@Riverpod(keepAlive: true)
BackendConnector backendConnector(Ref ref) => connectSupabase;
