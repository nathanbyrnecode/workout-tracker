import 'package:gym_tracker_app/models/cardio_timer.dart';
import 'package:gym_tracker_app/models/exercise.dart';
import 'package:gym_tracker_app/models/weight_unit.dart';

/// What was done the last time an exercise was performed.
class LastTime {
  const LastTime({
    required this.at,
    this.sets = 0,
    this.topKg = 0,
    this.activeTime = Duration.zero,
  });

  /// The last time of a finished [exercise], or null if it recorded nothing:
  /// no sets, or no time on a cardio timer.
  static LastTime? of(Exercise exercise) {
    if (exercise.isCardio) {
      return exercise.hasCardioTime
          ? LastTime(at: exercise.startTime, activeTime: exercise.activeTime)
          : null;
    }
    if (exercise.sets.isEmpty) {
      return null;
    }
    final top =
        exercise.sets.values.reduce((a, b) => b.weightKg > a.weightKg ? b : a);
    return LastTime(
      at: exercise.startTime,
      sets: exercise.sets.length,
      topKg: top.unit.convert(top.weight, WeightUnit.kg),
    );
  }

  final DateTime at;

  /// Strength only.
  final int sets;

  /// The heaviest set. One logged in lb is converted to the nearest 0.5 kg.
  final double topKg;

  /// Cardio only, leaving out pauses.
  final Duration activeTime;

  @override
  bool operator ==(Object other) =>
      other is LastTime &&
      other.at == at &&
      other.sets == sets &&
      other.topKg == topKg &&
      other.activeTime == activeTime;

  @override
  int get hashCode => Object.hash(at, sets, topKg, activeTime);
}

/// An exercise the user can add to a workout. Its name is unique within its
/// [type] (`dev/decisions.md` 24). Each time it is performed is an [Exercise]
/// whose `libraryId` is this [id].
class LibraryExercise {
  const LibraryExercise({
    required this.id,
    required this.name,
    required this.type,
    required this.createdAt,
    required this.lastUsedAt,
    this.synced = true,
    this.lastTime,
  });

  /// A UUID the app creates.
  final String id;
  final String name;
  final ExerciseType type;
  final DateTime createdAt;
  final DateTime lastUsedAt;

  /// False while the server does not have the entry, or its latest use.
  final bool synced;

  /// Null until it has been performed. Worked out from workouts and never
  /// sent to the server.
  final LastTime? lastTime;

  LibraryExercise withLastTime(LastTime? lastTime) => LibraryExercise(
        id: id,
        name: name,
        type: type,
        createdAt: createdAt,
        lastUsedAt: lastUsedAt,
        synced: synced,
        lastTime: lastTime,
      );

  LibraryExercise used(DateTime at) => LibraryExercise(
        id: id,
        name: name,
        type: type,
        createdAt: createdAt,
        lastUsedAt: at.isAfter(lastUsedAt) ? at : lastUsedAt,
        synced: false,
        lastTime: lastTime,
      );
}
