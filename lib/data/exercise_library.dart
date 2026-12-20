import 'package:gym_tracker_app/models/cardio_timer.dart';
import 'package:gym_tracker_app/models/exercise.dart';
import 'package:gym_tracker_app/models/library_exercise.dart';
import 'package:gym_tracker_app/util/date_format.dart';
import 'package:gym_tracker_app/util/number_format.dart';

/// How many exercises the picker lists before anything is typed.
const recentExerciseLimit = 8;

final _spaces = RegExp(r'\s+');

/// [name] trimmed, with runs of spaces made into one.
String cleanExerciseName(String name) => name.trim().replaceAll(_spaces, ' ');

/// What makes a name unique within its type. `exercise_library.name_key`
/// works it out the same way on the server.
String exerciseNameKey(String name) => cleanExerciseName(name).toLowerCase();

/// Newest first; exercises last used at the same moment go by name.
int compareByRecency(LibraryExercise a, LibraryExercise b) {
  final byTime = b.lastUsedAt.compareTo(a.lastUsedAt);
  return byTime != 0 ? byTime : a.name.compareTo(b.name);
}

LibraryExercise? findByName(
  Iterable<LibraryExercise> library,
  String name,
  ExerciseType type,
) {
  final key = exerciseNameKey(name);
  for (final entry in library) {
    if (entry.type == type && exerciseNameKey(entry.name) == key) {
      return entry;
    }
  }
  return null;
}

/// The latest performance of each library exercise among [performed], by
/// library ID.
///
/// An ID the library does not have is looked up by name and type. That
/// happens to a workout still on the device when the server already had the
/// name under another ID. Exercises with no library ID are not linked to the
/// library and are skipped.
Map<String, LastTime> lastTimesOf(
  Iterable<LibraryExercise> library,
  Iterable<Exercise> performed,
) {
  final byId = {for (final entry in library) entry.id: entry};
  final latest = <String, LastTime>{};
  for (final exercise in performed) {
    final libraryId = exercise.libraryId;
    if (libraryId == null) {
      continue;
    }
    final entry =
        byId[libraryId] ?? findByName(library, exercise.name, exercise.type);
    final time = LastTime.of(exercise);
    if (entry == null || entry.type != exercise.type || time == null) {
      continue;
    }
    final known = latest[entry.id];
    if (known == null || time.at.isAfter(known.at)) {
      latest[entry.id] = time;
    }
  }
  return latest;
}

/// [library] with any newer last times from [performed] added.
List<LibraryExercise> withNewerLastTimes(
  List<LibraryExercise> library,
  Iterable<Exercise> performed,
) {
  final latest = lastTimesOf(library, performed);
  return [
    for (final entry in library)
      if (latest[entry.id] case final time?
          when entry.lastTime == null || time.at.isAfter(entry.lastTime!.at))
        entry.withLastTime(time)
      else
        entry,
  ];
}

typedef ExerciseSearch = ({
  /// What to list under the selected type.
  List<LibraryExercise> results,

  /// Matches of each type, or its total when nothing is typed.
  Map<ExerciseType, int> counts,

  /// Whether the typed name can be added under the selected type.
  bool canAdd,

  /// Whether the selected type has any exercises at all.
  bool hasHistory,
});

/// Searches [library], which must be sorted by [compareByRecency], for
/// [text] anywhere in the name, ignoring case. Names that start with it come
/// first. With no text the results are the most recent of [type].
ExerciseSearch searchExercises(
  List<LibraryExercise> library, {
  required String text,
  required ExerciseType type,
}) {
  final query = exerciseNameKey(text);
  bool matches(LibraryExercise entry) =>
      exerciseNameKey(entry.name).contains(query);
  final ofType = [
    for (final entry in library)
      if (entry.type == type && matches(entry)) entry,
  ];
  bool starts(LibraryExercise entry) =>
      exerciseNameKey(entry.name).startsWith(query);
  return (
    results: query.isEmpty
        ? ofType.take(recentExerciseLimit).toList()
        : [
            ...ofType.where(starts),
            ...ofType.where((entry) => !starts(entry)),
          ],
    counts: {
      for (final each in ExerciseType.values)
        each: library.where((e) => e.type == each && matches(e)).length,
    },
    canAdd: query.isNotEmpty && findByName(library, text, type) == null,
    hasHistory: library.any((entry) => entry.type == type),
  );
}

/// `3 sets · top 70 kg · Today`, or for cardio `19:12 · 4 Oct`.
String formatLastTime(
  LastTime time,
  ExerciseType type, {
  required DateTime today,
}) {
  final day = formatRecentDay(time.at, today: today);
  return switch (type) {
    ExerciseType.strength => '${formatCount(time.sets, 'set')} · '
        'top ${formatWeight(time.topKg)} kg · $day',
    ExerciseType.cardio => '${formatActiveTime(time.activeTime)} · $day',
  };
}
