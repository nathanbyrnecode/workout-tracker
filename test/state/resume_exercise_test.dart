import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker_app/data/local_workout_store.dart';
import 'package:gym_tracker_app/data/supabase_client_provider.dart';
import 'package:gym_tracker_app/models/cardio_timer.dart';
import 'package:gym_tracker_app/data/workout_stats.dart';
import 'package:gym_tracker_app/models/location_type.dart';
import 'package:gym_tracker_app/state/clock_provider.dart';
import 'package:gym_tracker_app/state/current_workout_state.dart';
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../helpers/fakes.dart';

void main() {
  late SupabaseClient client;
  late ProviderContainer container;
  late MemoryWorkoutStore store;
  late DateTime now;

  ProviderContainer newContainer() => ProviderContainer(overrides: [
        supabaseClientProvider.overrideWithValue(client),
        localWorkoutStoreProvider.overrideWithValue(store),
        clockProvider.overrideWithValue(() => now),
      ]);

  setUp(() async {
    now = DateTime(2026, 11, 21, 9);
    store = MemoryWorkoutStore();
    client = SupabaseClient(
      'https://example.supabase.co',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      // No signal: uploads fail and workouts stay on the device.
      httpClient: MockClient(
        (_) async => throw const SocketException('No route to host'),
      ),
    );
    await client.auth.recoverSession(jsonEncode({
      'access_token': 'test-token',
      'token_type': 'bearer',
      'user': {
        'id': 'user-a',
        'app_metadata': {},
        'user_metadata': {},
        'aud': 'authenticated',
        'created_at': '2026-01-01T00:00:00Z',
      },
    }));
    container = newContainer();
  });

  tearDown(() async {
    container.dispose();
    await client.dispose();
  });

  CurrentWorkoutNotifier notifier() =>
      container.read(currentWorkoutProvider.notifier);
  CurrentWorkoutStateData state() => container.read(currentWorkoutProvider);
  void wait(int seconds) => now = now.add(Duration(seconds: seconds));

  Future<void> startWorkout() async {
    await notifier().restoreActiveWorkout();
    await notifier().startWorkout();
  }

  /// R1: two sets, ended at 00:55 of exercise time with 00:38 of rest.
  Future<void> finishStrength() async {
    await notifier().startExercise('Incline DB press');
    wait(5);
    await notifier().addSet(weight: 22, reps: 10);
    wait(12);
    await notifier().addSet(weight: 24, reps: 8);
    wait(38);
    await notifier().endExercise();
  }

  Future<void> finishCardio({required List<int> laps}) async {
    await notifier().startExercise('Treadmill run', type: ExerciseType.cardio);
    await notifier().startCardio();
    for (final (index, seconds) in laps.indexed) {
      if (index > 0) {
        await notifier().startNewLap();
      }
      wait(seconds);
    }
    await notifier().endExercise();
  }

  group('which exercise can be resumed', () {
    test('only the most recently ended one', () async {
      await startWorkout();
      await finishStrength();
      final first = state().exercises.single.id;
      await finishCardio(laps: [60]);
      final last = state().exercises.last.id;

      expect(resumableExerciseId(state()), last);
      expect(resumableExerciseId(state()), isNot(first));
    });

    test('none while an exercise is in progress', () async {
      await startWorkout();
      await finishStrength();
      await notifier().startExercise('Squat');

      expect(resumableExerciseId(state()), isNull);
      final before = state().exercises.length;
      await notifier().resumeLastExercise();
      expect(state().exercises.length, before);
      expect(state().currentExercise!.name, 'Squat');
    });

    test('none with nothing finished', () async {
      await startWorkout();
      expect(resumableExerciseId(state()), isNull);
    });
  });

  group('resuming strength', () {
    test('carries both timers on from where they stopped', () async {
      await startWorkout();
      await finishStrength();
      wait(200); // Time spent ended does not count.
      await notifier().resumeLastExercise();

      final exercise = state().currentExercise!;
      expect(state().exercises, isEmpty);
      expect(exercise.endTime, isNull);
      expect(exercise.sets.length, 2);
      final exerciseTime = now.difference(exercise.startTime) -
          exercise.pausedTimeAfter(exercise.startTime);
      expect(exerciseTime, const Duration(seconds: 55));
      final lastSet = lastSetSavedAt(exercise.sets.values.toList())!;
      final rest = now.difference(lastSet) - exercise.pausedTimeAfter(lastSet);
      expect(rest, const Duration(seconds: 38));

      wait(10);
      expect(
        now.difference(exercise.startTime) -
            exercise.pausedTimeAfter(exercise.startTime),
        const Duration(seconds: 65),
      );
    });

    test('a set added after resuming rests from that set only', () async {
      await startWorkout();
      await finishStrength();
      wait(200);
      await notifier().resumeLastExercise();
      wait(20);
      await notifier().addSet(weight: 24, reps: 6);
      wait(15);
      final exercise = state().currentExercise!;
      final lastSet = lastSetSavedAt(exercise.sets.values.toList())!;
      expect(
        now.difference(lastSet) - exercise.pausedTimeAfter(lastSet),
        const Duration(seconds: 15),
      );
    });

    test('ending again saves the duration without the break', () async {
      await startWorkout();
      await finishStrength();
      wait(200);
      await notifier().resumeLastExercise();
      wait(30);
      await notifier().endExercise();

      final done = state().exercises.single;
      expect(done.duration, const Duration(seconds: 85));
      expect(done.pausedTime, const Duration(seconds: 200));

      final result = await notifier()
          .endWorkout(title: 'Push', locationType: LocationType.gym);
      final saved = result.workout!.exercises.values.single;
      expect(saved.duration, const Duration(seconds: 85));
      final pending = store.pendingFor('user-a').values.single;
      final exercise = (pending['exercises'] as List).single as Map;
      expect(exercise['paused_ms'], 200000);
    });

    test('leaves the workout totals unchanged', () async {
      await startWorkout();
      await finishStrength();
      final before = workoutTotals(state().exercises);
      await notifier().resumeLastExercise();
      final after = workoutTotals([
        ...state().exercises,
        state().currentExercise!,
      ]);
      expect(after, before);
    });

    test('survives the app being restarted', () async {
      await startWorkout();
      await finishStrength();
      wait(200);
      await notifier().resumeLastExercise();

      container.dispose();
      container = newContainer();
      await notifier().restoreActiveWorkout();

      final exercise = state().currentExercise!;
      expect(exercise.endTime, isNull);
      expect(exercise.pausedTime, const Duration(seconds: 200));
      expect(
        now.difference(exercise.startTime) -
            exercise.pausedTimeAfter(exercise.startTime),
        const Duration(seconds: 55),
      );
    });
  });

  group('resuming cardio', () {
    for (final laps in [
      [1152],
      [612, 540],
      [300, 300, 300],
    ]) {
      test(
          'with ${laps.length} laps reopens paused and Resume carries on '
          'the last lap', () async {
        await startWorkout();
        await finishCardio(laps: laps);
        wait(300);
        await notifier().resumeLastExercise();

        var timer = state().currentExercise!.cardio;
        expect(timer.status, CardioStatus.paused);
        expect(timer.lapTimes(now).map((lap) => lap.inSeconds).toList(), laps);
        expect(timer.pausedFor(now), Duration.zero);
        wait(5);
        expect(timer.pausedFor(now), const Duration(seconds: 5));

        await notifier().resumeCardio();
        wait(30);
        timer = state().currentExercise!.cardio;
        expect(timer.status, CardioStatus.running);
        expect(timer.laps.length, laps.length);
        expect(
          timer.lapTimes(now).map((lap) => lap.inSeconds).toList(),
          [...laps.take(laps.length - 1), laps.last + 30],
        );
      });
    }

    test('Start new lap still adds a lap', () async {
      await startWorkout();
      await finishCardio(laps: [612, 540]);
      await notifier().resumeLastExercise();
      await notifier().startNewLap();
      wait(10);
      expect(
          state()
              .currentExercise!
              .cardio
              .lapTimes(now)
              .map((lap) => lap.inSeconds)
              .toList(),
          [612, 540, 10]);
    });

    test('ending again keeps the new time', () async {
      await startWorkout();
      await finishCardio(laps: [612, 540]);
      wait(300);
      await notifier().resumeLastExercise();
      await notifier().resumeCardio();
      wait(60);
      await notifier().endExercise();
      final done = state().exercises.single;
      expect(done.cardio.lapTimes(now).map((lap) => lap.inSeconds).toList(),
          [612, 600]);
      expect(done.activeTime, const Duration(seconds: 1212));
    });
  });
}
