import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker_app/data/local_workout_store.dart';
import 'package:gym_tracker_app/data/supabase_client_provider.dart';
import 'package:gym_tracker_app/models/cardio_timer.dart';
import 'package:gym_tracker_app/models/library_exercise.dart';
import 'package:gym_tracker_app/state/clock_provider.dart';
import 'package:gym_tracker_app/state/current_workout_state.dart';
import 'package:gym_tracker_app/state/exercise_library_state.dart';
import 'package:gym_tracker_app/state/past_workouts_state.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../helpers/fakes.dart';

const strength = ExerciseType.strength;
const cardio = ExerciseType.cardio;

Future<void> signIn(SupabaseClient client, String userId) =>
    client.auth.recoverSession(jsonEncode({
      'access_token': 'test-token',
      'token_type': 'bearer',
      'user': {
        'id': userId,
        'app_metadata': {},
        'user_metadata': {},
        'aud': 'authenticated',
        'created_at': '2026-01-01T00:00:00Z',
      },
    }));

http.Response jsonResponse(Object? data) => http.Response(
      jsonEncode(data),
      200,
      headers: {'content-type': 'application/json'},
    );

void main() {
  late SupabaseClient client;
  late ProviderContainer container;
  late MemoryWorkoutStore store;
  late Future<http.Response> Function(http.Request) respond;
  late DateTime now;

  /// Rows of the fake server's `exercise_library`, and each batch sent to it.
  late List<Map<String, dynamic>> rows;
  late List<List<dynamic>> sent;

  Future<http.Response> offline(http.Request _) async =>
      throw const SocketException('No route to host');

  Future<http.Response> online(http.Request request) async {
    if (request.url.path.endsWith('/save_library_exercises')) {
      final entries = (jsonDecode(request.body) as Map)['entries'] as List;
      sent.add(entries);
      for (final entry in entries.cast<Map<String, dynamic>>()) {
        final known = rows.where((row) =>
            row['type'] == entry['type'] &&
            (row['name'] as String).toLowerCase() ==
                (entry['name'] as String).toLowerCase());
        if (known.isEmpty) {
          rows.add(entry);
        } else {
          known.first['last_used_at'] = entry['last_used_at'];
        }
      }
      return http.Response('', 204);
    }
    return jsonResponse(
      request.url.path.endsWith('/exercise_library') ? rows : [],
    );
  }

  ProviderContainer newContainer() => ProviderContainer(overrides: [
        supabaseClientProvider.overrideWithValue(client),
        localWorkoutStoreProvider.overrideWithValue(store),
        clockProvider.overrideWithValue(() => now),
      ]);

  setUp(() async {
    rows = [];
    sent = [];
    respond = offline;
    now = DateTime(2026, 11, 15, 9);
    store = MemoryWorkoutStore();
    client = SupabaseClient(
      'https://example.supabase.co',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        final response = await respond(request);
        return http.Response.bytes(response.bodyBytes, response.statusCode,
            headers: response.headers, request: request);
      }),
    );
    await signIn(client, 'user-a');
    container = newContainer();
  });

  tearDown(() async {
    container.dispose();
    await client.dispose();
  });

  ExerciseLibraryNotifier library() =>
      container.read(exerciseLibraryProvider.notifier);
  List<LibraryExercise> exercises() =>
      container.read(exerciseLibraryProvider).exercises;

  test('a new exercise is kept on the device with its own ID while offline',
      () async {
    await library().load();
    final added = library().recordUse('  Hip   thrust ', strength);
    await library().sync();
    expect(Uuid.isValidUUID(fromString: added.id), isTrue);
    expect(added.name, 'Hip thrust');
    expect(added.synced, isFalse);

    container.dispose();
    container = newContainer();
    await library().load();
    expect(exercises().single.id, added.id);
    expect(exercises().single.synced, isFalse);
  });

  test('using a known name reuses its entry and moves it to the top', () async {
    await library().load();
    final squat = library().recordUse('Squat', strength);
    now = now.add(const Duration(minutes: 1));
    library().recordUse('Deadlift', strength);
    now = now.add(const Duration(minutes: 1));
    final again = library().recordUse('SQUAT', strength);
    expect(again.id, squat.id);
    expect(again.name, 'Squat');
    expect([for (final e in exercises()) e.name], ['Squat', 'Deadlift']);
    expect(exercises().first.lastUsedAt, now);
  });

  test('the same name under each type is two exercises', () async {
    await library().load();
    final lift = library().recordUse('Rowing', strength);
    final row = library().recordUse('Rowing', cardio);
    expect(lift.id, isNot(row.id));
    expect(exercises(), hasLength(2));
  });

  test('entries added offline are sent by the next sync', () async {
    await library().load();
    final added = library().recordUse('Squat', strength);
    await library().sync();
    expect(exercises().single.synced, isFalse);

    respond = online;
    await library().sync();
    expect(sent.single.single, {
      'id': added.id,
      'name': 'Squat',
      'type': 'strength',
      'created_at': now.toUtc().toIso8601String(),
      'last_used_at': now.toUtc().toIso8601String(),
    });
    expect(exercises().single.synced, isTrue);

    // Nothing is waiting, so this only fetches.
    await library().sync();
    expect(sent, hasLength(1));
  });

  test('takes the server ID when another phone created the name first',
      () async {
    rows = [
      {
        'id': testId(7),
        'name': 'Squat',
        'type': 'strength',
        'created_at': '2026-11-01T09:00:00Z',
        'last_used_at': '2026-11-01T09:00:00Z',
      },
    ];
    await library().load();
    library().recordUse('squat', strength);
    await library().sync();
    respond = online;
    await library().sync();
    expect(exercises().single.id, testId(7));
    expect(exercises().single.lastUsedAt, now);
  });

  test('an exercise added during a sync is sent straight after it', () async {
    await library().load();
    final gate = Completer<void>();
    respond = (request) async {
      await gate.future;
      return online(request);
    };
    library().recordUse('Squat', strength);
    final sync = library().sync();
    now = now.add(const Duration(minutes: 1));
    library().recordUse('Deadlift', strength);
    gate.complete();
    await sync;
    expect({for (final row in rows) row['name']}, {'Squat', 'Deadlift'});
    expect(exercises().every((e) => e.synced), isTrue);
  });

  test("another user never sees the first one's library", () async {
    await library().load();
    library().recordUse('Squat', strength);
    await library().sync();
    library().resetState();
    await signIn(client, 'user-b');
    await library().load();
    expect(exercises(), isEmpty);

    library().resetState();
    await signIn(client, 'user-a');
    await library().load();
    expect(exercises().single.name, 'Squat');
  });

  test('the last time is kept for offline and goes with its workout', () async {
    await library().load();
    final workout = container.read(currentWorkoutProvider.notifier);
    await workout.restoreActiveWorkout();
    await workout.startWorkout();
    final squat = library().recordUse('Squat', strength);
    await workout.startExercise('Squat', libraryId: squat.id);
    await workout.addSet(weight: 100, reps: 5);
    await workout.endExercise();

    // Finished, but the workout is still in progress.
    expect(exercises().single.lastTime, isNull);
    expect(container.read(pickerExercisesProvider).single.lastTime?.topKg, 100);

    // Being killed and resumed must not lose the link.
    expect(
      ((await store.readActive('user-a'))!['exercises'] as List)
          .single['library_id'],
      squat.id,
    );

    store.active.clear();
    container.dispose();
    container = newContainer();
    await library().load();
    expect(exercises().single.lastTime, isNull);
  });

  test('a deleted workout takes its last time with it', () async {
    store.libraries['user-a'] = jsonEncode({
      'version': 1,
      'user_id': 'user-a',
      'exercises': [
        {
          'id': testId(1),
          'name': 'Squat',
          'type': 'strength',
          'created_at': '2026-11-01T09:00:00Z',
          'last_used_at': '2026-11-01T09:00:00Z',
          'synced': true,
          'last_time': {
            'at': '2026-11-01T09:00:00Z',
            'sets': 3,
            'top_kg': 100,
            'active_ms': 0,
          },
        },
      ],
    });
    await library().load();
    expect(exercises().single.lastTime?.sets, 3);

    // History loads, and the workout is no longer in it.
    respond = online;
    await container.read(pastWorkoutsProvider.notifier).getWorkoutsFromRemote();
    container.read(exerciseLibraryProvider);
    await Future<void>.delayed(Duration.zero);
    expect(exercises().single.lastTime, isNull);
  });
}
