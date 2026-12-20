import 'package:gym_tracker_app/models/cardio_timer.dart';
import 'package:gym_tracker_app/models/library_exercise.dart';
import 'package:gym_tracker_app/state/exercise_library_state.dart';

/// A synced library exercise. Its ID is its name unless given.
LibraryExercise entry(
  String name, {
  String? id,
  ExerciseType type = ExerciseType.strength,
  DateTime? used,
  LastTime? lastTime,
}) =>
    LibraryExercise(
      id: id ?? name,
      name: name,
      type: type,
      createdAt: DateTime(2026),
      lastUsedAt: used ?? lastTime?.at ?? DateTime(2026),
      lastTime: lastTime,
    );

/// The library in design/handoff-add-exercise-flow/: 16 strength exercises,
/// eight of them with "press" in the name, and 5 cardio. "Today" is
/// 6 October 2026.
List<LibraryExercise> demoLibrary() {
  LibraryExercise lift(String name, int sets, double kg, DateTime at) =>
      entry(name, lastTime: LastTime(at: at, sets: sets, topKg: kg));
  LibraryExercise run(String name, int seconds, DateTime at) => entry(
        name,
        type: ExerciseType.cardio,
        lastTime: LastTime(at: at, activeTime: Duration(seconds: seconds)),
      );
  return [
    lift('Incline DB press', 2, 24, DateTime(2026, 10, 6, 9, 30)),
    lift('Bench press', 3, 70, DateTime(2026, 10, 6, 9, 20)),
    lift('Back squat', 3, 120, DateTime(2026, 10, 5, 18)),
    run('Treadmill run', 1152, DateTime(2026, 10, 4, 9)),
    lift('Goblet squat', 4, 16, DateTime(2026, 10, 3, 11)),
    lift('DB row', 3, 22, DateTime(2026, 10, 3, 10)),
    lift('Deadlift', 3, 140, DateTime(2026, 9, 29, 11)),
    lift('Lat pulldown', 3, 55, DateTime(2026, 9, 29, 10)),
    lift('Seated row', 2, 50, DateTime(2026, 9, 29, 9)),
    run('Cool-down jog', 900, DateTime(2026, 9, 27, 9)),
    run('Rowing machine', 750, DateTime(2026, 9, 25, 9)),
    lift('Overhead press', 3, 40, DateTime(2026, 9, 24, 9)),
    lift('Leg press', 3, 160, DateTime(2026, 9, 22, 9)),
    run('Exercise bike', 1500, DateTime(2026, 9, 21, 9)),
    lift('Machine chest press', 3, 60, DateTime(2026, 9, 20, 9)),
    run('Stair climber', 600, DateTime(2026, 9, 17, 9)),
    lift('Floor press', 3, 60, DateTime(2026, 9, 15, 9)),
    lift('Landmine press', 3, 30, DateTime(2026, 9, 12, 9)),
    lift('Close-grip bench press', 3, 55, DateTime(2026, 9, 10, 9)),
    lift('Bicep curl', 3, 14, DateTime(2026, 9, 8, 9)),
    lift('Lateral raise', 3, 8, DateTime(2026, 9, 5, 9)),
  ];
}

/// A library that is already loaded and never syncs. Uses are kept in
/// [uses]; a new name gets the ID `new-<name>`.
class FakeExerciseLibraryNotifier extends ExerciseLibraryNotifier {
  FakeExerciseLibraryNotifier([this.exercises = const []]);

  final List<LibraryExercise> exercises;
  final uses = <(String, ExerciseType)>[];

  @override
  ExerciseLibraryStateData build() => (exercises: exercises);

  @override
  LibraryExercise recordUse(String name, ExerciseType type) {
    uses.add((name, type));
    return state.exercises
            .where((e) => e.name == name && e.type == type)
            .firstOrNull ??
        entry(name, id: 'new-$name', type: type);
  }

  @override
  Future<void> load() async {}

  @override
  Future<void> sync() async {}
}
