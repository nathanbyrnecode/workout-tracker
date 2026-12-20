import 'dart:developer';

import 'package:gym_tracker_app/data/location_mapper.dart';
import 'package:gym_tracker_app/data/supabase_client_provider.dart';
import 'package:gym_tracker_app/models/cardio_timer.dart';
import 'package:gym_tracker_app/models/exercise.dart';
import 'package:gym_tracker_app/models/exercise_set.dart';
import 'package:gym_tracker_app/models/location_type.dart';
import 'package:gym_tracker_app/models/place.dart';
import 'package:gym_tracker_app/models/weight_unit.dart';
import 'package:gym_tracker_app/models/workout.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'past_workouts_state.g.dart';

typedef PastWorkoutsStateData = ({
  List<Workout> workouts,

  /// Whether [workouts] is the user's whole history from the server, rather
  /// than empty because it has not been fetched yet.
  bool loaded,
});

const PastWorkoutsStateData initialPastWorkoutsStateData = (
  workouts: [],
  loaded: false,
);

@Riverpod(keepAlive: true)
class PastWorkoutsNotifier extends _$PastWorkoutsNotifier {
  int _requestGeneration = 0;
  @override
  PastWorkoutsStateData build() => initialPastWorkoutsStateData;

  void _setState({
    List<Workout>? workouts,
    bool? loaded,
  }) {
    state = (
      workouts: workouts ?? state.workouts,
      loaded: loaded ?? state.loaded,
    );
  }

  void resetState() {
    _requestGeneration++;
    state = initialPastWorkoutsStateData;
  }

  /// Adds a workout that has just been uploaded, so it shows straight away
  /// even before the next load from the server.
  void addSavedWorkout(Workout workout) {
    if (state.workouts.any((existing) => existing.id == workout.id)) {
      return;
    }
    _setState(workouts: [workout, ...state.workouts]);
  }

  Future<void> getWorkoutsFromRemote() async {
    final client = ref.read(supabaseClientProvider);
    final user = client.auth.currentUser;
    if (user == null) {
      resetState();
      return;
    }

    final generation = ++_requestGeneration;
    try {
      final workoutRows = await client
          .from('workouts')
          .select('id, start_time, end_time, title, $locationColumns')
          .eq('user_id', user.id)
          .not('end_time', 'is', null)
          .order('start_time', ascending: false);
      if (!ref.mounted ||
          generation != _requestGeneration ||
          client.auth.currentUser?.id != user.id) {
        return;
      }
      if (workoutRows.isEmpty) {
        _setState(workouts: [], loaded: true);
        return;
      }
      final exerciseRows = await client
          .from('exercises')
          .select(
            'id, workout_id, name, start_time, end_time, type, lap_seconds, '
            'lap_ms, paused_ms, library_id',
          )
          .inFilter('workout_id', workoutRows.map((row) => row['id']).toList())
          .order('start_time', ascending: true);
      final setRows = exerciseRows.isEmpty
          ? <Map<String, dynamic>>[]
          : await client
              .from('exercise_sets')
              .select(
                'id, exercise_id, set_number, weight, reps, unit, created_at',
              )
              .inFilter(
                  'exercise_id', exerciseRows.map((row) => row['id']).toList())
              .order('id', ascending: true);

      if (!ref.mounted ||
          generation != _requestGeneration ||
          client.auth.currentUser?.id != user.id) {
        return;
      }

      _setState(
        workouts: mapWorkoutRows(
          workoutRows: workoutRows,
          exerciseRows: exerciseRows,
          setRows: setRows,
        ),
        loaded: true,
      );
    } catch (error, stackTrace) {
      log(
        'Failed to retrieve workouts from Supabase.',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  /// Changes a finished workout's title and location. Returns whether the
  /// change was saved.
  Future<bool> updateWorkout(
    String workoutId, {
    required String title,
    required LocationType locationType,
    Place? place,
  }) async {
    final client = ref.read(supabaseClientProvider);
    final user = client.auth.currentUser;
    if (user == null || title.trim().isEmpty) {
      return false;
    }

    try {
      final updatedRows = await client
          .from('workouts')
          .update({
            'title': title.trim(),
            ...locationToColumns(locationType, place),
          })
          .eq('id', workoutId)
          .eq('user_id', user.id)
          .select('id');
      if (updatedRows.isEmpty) {
        return false;
      }
      _setState(
        workouts: [
          for (final workout in state.workouts)
            if (workout.id == workoutId)
              Workout(
                workout.id,
                workout.startTime,
                workout.endTime,
                workout.exercises,
                title: title.trim(),
                locationType: locationType,
                place: place,
              )
            else
              workout,
        ],
      );
      return true;
    } catch (error, stackTrace) {
      log(
        'Failed to update the workout.',
        error: error,
        stackTrace: stackTrace,
      );
      return false;
    }
  }

  /// Deletes a finished workout with its exercises and sets. Returns whether
  /// it was deleted.
  Future<bool> deleteWorkout(String workoutId) async {
    final client = ref.read(supabaseClientProvider);
    final user = client.auth.currentUser;
    if (user == null) {
      return false;
    }

    try {
      final deletedRows = await client
          .from('workouts')
          .delete()
          .eq('id', workoutId)
          .eq('user_id', user.id)
          .select('id');
      if (deletedRows.isEmpty) {
        return false;
      }
      _setState(
        workouts:
            state.workouts.where((workout) => workout.id != workoutId).toList(),
      );
      return true;
    } catch (error, stackTrace) {
      log(
        'Failed to delete the workout.',
        error: error,
        stackTrace: stackTrace,
      );
      return false;
    }
  }
}

List<Workout> mapWorkoutRows({
  required List<Map<String, dynamic>> workoutRows,
  required List<Map<String, dynamic>> exerciseRows,
  required List<Map<String, dynamic>> setRows,
}) {
  final Map<String, Workout> workouts = {};

  for (final row in workoutRows) {
    if (row['end_time'] == null) {
      continue;
    }
    final workoutId = row['id'] as String;
    workouts[workoutId] = Workout(
      workoutId,
      _parseDateTime(row['start_time']),
      _parseDateTime(row['end_time']),
      {},
      title: row['title'] as String?,
      locationType: LocationType.fromLabel(row['location_type']),
      place: mapPlaceColumns(row),
    );
  }

  // Sort here rather than trust the query: postgrest's order() defaults to
  // descending in the pinned version, which numbered the last set as set 1.
  final sortedExerciseRows = List<Map<String, dynamic>>.from(exerciseRows)
    ..sort((a, b) {
      final aStart = _parseDateTime(a['start_time']);
      final bStart = _parseDateTime(b['start_time']);
      final timeOrder =
          aStart == null || bStart == null ? 0 : aStart.compareTo(bStart);
      return timeOrder != 0
          ? timeOrder
          : (a['id'] as num).compareTo(b['id'] as num);
    });
  final sortedSetRows = List<Map<String, dynamic>>.from(setRows)
    ..sort((a, b) {
      final order = ((a['set_number'] as num?) ?? 0)
          .compareTo((b['set_number'] as num?) ?? 0);
      return order != 0 ? order : (a['id'] as num).compareTo(b['id'] as num);
    });

  final Map<int, Exercise> exercises = {};
  for (final row in sortedExerciseRows) {
    final workoutId = row['workout_id'] as String;
    final workout = workouts[workoutId];
    final exerciseName = row['name'] as String?;
    final exerciseStart = _parseDateTime(row['start_time']);
    final exerciseEnd = _parseDateTime(row['end_time']);
    if (workout == null ||
        exerciseName == null ||
        exerciseStart == null ||
        exerciseEnd == null) {
      continue;
    }

    final exerciseId = (row['id'] as num).toInt();
    final exercise = Exercise(
      exerciseName,
      {},
      exerciseId,
      exerciseStart,
      type: ExerciseType.fromName(row['type']),
      cardio: _laps(row),
      breaks: _pausedBreak(exerciseStart, row['paused_ms']),
      libraryId: row['library_id'] as String?,
    )..setEndTime(exerciseEnd);
    exercises[exerciseId] = exercise;
    workout.addExercise(exercise);
  }

  for (final row in sortedSetRows) {
    final exerciseId = (row['exercise_id'] as num).toInt();
    final exercise = exercises[exerciseId];
    final weight = row['weight'];
    final reps = row['reps'];
    if (exercise == null || weight is! num || reps is! num) {
      continue;
    }

    final setId = (row['id'] as num).toInt();
    exercise.addSet(
      ExerciseSet(
        weight.toDouble(),
        reps.toInt(),
        setId,
        savedAt: _parseDateTime(row['created_at']),
        unit: WeightUnit.fromName(row['unit']),
      ),
    );
  }

  return workouts.values.toList();
}

DateTime? _parseDateTime(Object? value) {
  if (value is! String) {
    return null;
  }

  return DateTime.parse(value).toLocal();
}

/// The server keeps only the total time an exercise spent ended, not when.
/// It comes back as one break at the start, which is all durations need.
List<ExerciseBreak> _pausedBreak(DateTime start, Object? pausedMs) =>
    pausedMs is num && pausedMs > 0
        ? [
            ExerciseBreak(
              start,
              start.add(Duration(milliseconds: pausedMs.toInt())),
            ),
          ]
        : const [];

/// Laps to the millisecond, or in whole seconds for exercises saved before
/// lap_ms existed.
CardioTimer _laps(Map<String, dynamic> row) {
  final milliseconds = row['lap_ms'] as List<dynamic>? ?? const [];
  if (milliseconds.isNotEmpty) {
    return CardioTimer.fromLapMilliseconds(
      milliseconds.map((lap) => (lap as num).toInt()),
    );
  }
  return CardioTimer.fromLapSeconds(
    (row['lap_seconds'] as List<dynamic>? ?? const [])
        .map((lap) => (lap as num).toInt()),
  );
}
