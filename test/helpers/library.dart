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
