import 'dart:async';
import 'dart:developer';

import 'package:gym_tracker_app/data/exercise_library.dart';
import 'package:gym_tracker_app/data/exercise_library_json.dart';
import 'package:gym_tracker_app/data/local_workout_store.dart';
import 'package:gym_tracker_app/data/supabase_client_provider.dart';
import 'package:gym_tracker_app/models/cardio_timer.dart';
import 'package:gym_tracker_app/models/exercise.dart';
import 'package:gym_tracker_app/models/library_exercise.dart';
import 'package:gym_tracker_app/state/clock_provider.dart';
import 'package:gym_tracker_app/state/current_workout_state.dart';
import 'package:gym_tracker_app/state/past_workouts_state.dart';
import 'package:gym_tracker_app/state/workout_sync_state.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

part 'exercise_library_state.g.dart';

typedef ExerciseLibraryStateData = ({
  /// Most recently used first.
  List<LibraryExercise> exercises,
});

const ExerciseLibraryStateData initialExerciseLibraryStateData =
    (exercises: [],);

/// The exercises the user has added before (`dev/decisions.md` 24).
///
/// The device's copy is what the app reads, so adding an exercise never needs
/// the network. [sync] sends the server what it does not have and fetches the
/// rest. A failed sync is only logged: the entries stay marked as not synced
/// and the next sync tries again.
@Riverpod(keepAlive: true)
class ExerciseLibraryNotifier extends _$ExerciseLibraryNotifier {
  int _generation = 0;

  /// Whose library is in [state]. Null until [load] has finished, so a write
  /// can never replace a file that has not been read.
  String? _loadedFor;
  Future<void>? _running;
  bool _syncAgain = false;

  @override
  ExerciseLibraryStateData build() {
    ref.onDispose(() => _generation++);
    ref.listen(allWorkoutsProvider, (_, __) {
      if (_loadedFor != null) {
        _setExercises(state.exercises);
        unawaited(_persist());
      }
    });
    return initialExerciseLibraryStateData;
  }

  LocalWorkoutStore get _store => ref.read(localWorkoutStoreProvider);

  String? get _userId => ref.read(supabaseClientProvider).auth.currentUser?.id;

  bool _isCurrent(int generation, String userId) =>
      ref.mounted && generation == _generation && _userId == userId;

  /// Sorts [exercises] and brings their last times up to date. Once history
  /// has loaded it is the whole truth, so a last time whose workout was
  /// deleted goes. Until then, such as offline, the kept ones stand.
  void _setExercises(List<LibraryExercise> exercises) {
    final performed = <Exercise>[
      for (final workout in ref.read(allWorkoutsProvider))
        ...workout.exercises.values,
    ];
    final List<LibraryExercise> updated;
    if (ref.read(pastWorkoutsProvider).loaded) {
      final latest = lastTimesOf(exercises, performed);
      updated = [
        for (final entry in exercises) entry.withLastTime(latest[entry.id]),
      ];
    } else {
      updated = withNewerLastTimes(exercises, performed);
    }
    state = (exercises: updated..sort(compareByRecency),);
  }

  /// Forgets the library in memory, for sign-out. The file stays, so entries
  /// that have not synced do so after the same user signs in again.
  void resetState() {
    _generation++;
    _loadedFor = null;
    _running = null;
    _syncAgain = false;
    state = initialExerciseLibraryStateData;
  }

  /// Reads the signed-in user's library from the device.
  Future<void> load() async {
    final userId = _userId;
    if (userId == null) {
      resetState();
      return;
    }
    final generation = ++_generation;
    _running = null;
    var exercises = const <LibraryExercise>[];
    try {
      final json = await _store.readLibrary(userId);
      if (json != null && json['user_id'] == userId) {
        exercises = decodeLibrary(json);
      }
    } catch (error, stackTrace) {
      log('Could not read the exercise library on the device.',
          error: error, stackTrace: stackTrace);
    }
    if (_isCurrent(generation, userId)) {
      _loadedFor = userId;
      _setExercises(exercises);
    }
  }

  Future<void> _persist() async {
    final userId = _loadedFor;
    if (userId == null || userId != _userId) {
      return;
    }
    try {
      await _store.writeLibrary(
        userId,
        encodeLibrary(state.exercises, userId: userId),
      );
    } catch (error, stackTrace) {
      log('Failed to keep the exercise library on the device.',
          error: error, stackTrace: stackTrace);
    }
  }

  /// Records that an exercise is being added to a workout now and returns its
  /// entry, which is created if the library does not have that name under
  /// [type]. Keeping and syncing it carry on in the background.
  LibraryExercise recordUse(String name, ExerciseType type) {
    final now = ref.read(clockProvider)();
    final known = findByName(state.exercises, name, type);
    final entry = known?.used(now) ??
        LibraryExercise(
          id: const Uuid().v4(),
          name: cleanExerciseName(name),
          type: type,
          createdAt: now,
          lastUsedAt: now,
          synced: false,
        );
    _setExercises([
      entry,
      for (final other in state.exercises)
        if (other.id != entry.id) other,
    ]);
    unawaited(_persist());
    unawaited(sync());
    return entry;
  }

  /// Sends entries the server does not have, then fetches the library. Calls
  /// made while one is running share it, and it goes round once more for
  /// anything they added. Never throws.
  Future<void> sync() {
    final running = _running;
    if (running != null) {
      _syncAgain = true;
      return running;
    }
    final run = _syncUntilDone();
    _running = run;
    run.whenComplete(() {
      if (identical(_running, run)) {
        _running = null;
      }
    }).ignore();
    return run;
  }

  Future<void> _syncUntilDone() async {
    final generation = _generation;
    var succeeded = false;
    do {
      _syncAgain = false;
      succeeded = await _syncOnce();
    } while (succeeded && _syncAgain && generation == _generation);
  }

  Future<bool> _syncOnce() async {
    final userId = _loadedFor;
    if (userId == null || userId != _userId) {
      return false;
    }
    final generation = _generation;
    final client = ref.read(supabaseClientProvider);
    try {
      final session = client.auth.currentSession;
      if (session != null && session.isExpired) {
        await client.auth.refreshSession().timeout(uploadTimeout);
      }
      final waiting = [
        for (final entry in state.exercises)
          if (!entry.synced) libraryRow(entry),
      ];
      if (waiting.isNotEmpty) {
        await client.rpc<void>(
          'save_library_exercises',
          params: {'entries': waiting},
        ).timeout(uploadTimeout);
      }
      final rows = await client
          .from('exercise_library')
          .select('id, name, type, created_at, last_used_at')
          .eq('user_id', userId)
          .timeout(uploadTimeout);
      if (!_isCurrent(generation, userId)) {
        return false;
      }
      _setExercises(mergeLibrary(
        local: state.exercises,
        server: [for (final row in rows) mapLibraryRow(row)],
      ));
      await _persist();
      return true;
    } catch (error, stackTrace) {
      log('Could not sync the exercise library; it stays on the device.',
          error: error, stackTrace: stackTrace);
      return false;
    }
  }
}

/// The library as the picker shows it: last times also count the exercises
/// already finished in the workout in progress.
@Riverpod(keepAlive: true)
List<LibraryExercise> pickerExercises(Ref ref) => withNewerLastTimes(
      ref.watch(exerciseLibraryProvider).exercises,
      ref.watch(currentWorkoutProvider).exercises,
    );
