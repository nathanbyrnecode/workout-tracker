import 'package:gym_tracker_app/models/cardio_timer.dart';
import 'package:gym_tracker_app/models/exercise_set.dart';

/// A stretch when an exercise was ended and later resumed. Its time does not
/// count towards the exercise or its rest timer.
class ExerciseBreak {
  const ExerciseBreak(this.endedAt, this.resumedAt);

  final DateTime endedAt;
  final DateTime resumedAt;

  /// Never negative, even if the clock moved backwards.
  Duration get length {
    final length = resumedAt.difference(endedAt);
    return length.isNegative ? Duration.zero : length;
  }

  /// The part of the break that falls at or after [since].
  Duration lengthAfter(DateTime since) {
    if (!resumedAt.isAfter(since)) {
      return Duration.zero;
    }
    final from = endedAt.isAfter(since) ? endedAt : since;
    final length = resumedAt.difference(from);
    return length.isNegative ? Duration.zero : length;
  }
}

class Exercise {
  final String _name;
  final Map<int, ExerciseSet> _sets;
  final int _id;
  final DateTime _startTime;
  final ExerciseType _type;
  final CardioTimer _cardio;
  final List<ExerciseBreak> _breaks;
  final String? _libraryId;
  DateTime? _endTime;

  Exercise(
    String name,
    Map<int, ExerciseSet> sets,
    int id,
    DateTime startTime, {
    ExerciseType type = ExerciseType.strength,
    CardioTimer cardio = const CardioTimer(),
    List<ExerciseBreak> breaks = const [],
    String? libraryId,
  })  : _name = name,
        _sets = sets,
        _id = id,
        _startTime = startTime,
        _type = type,
        _cardio = cardio,
        _breaks = breaks,
        _libraryId = libraryId;

  String get name => _name;
  Map<int, ExerciseSet> get sets => _sets;
  int get id => _id;
  DateTime get startTime => _startTime;
  DateTime? get endTime => _endTime;
  ExerciseType get type => _type;
  bool get isCardio => _type == ExerciseType.cardio;

  /// The `LibraryExercise` this is a performance of. Null for exercises that
  /// were saved by a version of the app from before the library.
  String? get libraryId => _libraryId;

  /// The timer and laps of a cardio exercise. Empty for strength.
  CardioTimer get cardio => _cardio;

  /// The times this exercise was ended and then resumed, oldest first.
  List<ExerciseBreak> get breaks => _breaks;

  /// The total time the exercise spent ended before it was resumed.
  Duration get pausedTime =>
      _breaks.fold(Duration.zero, (total, gap) => total + gap.length);

  /// Break time at or after [since]. Used to carry timers on from where they
  /// stopped when an exercise is resumed.
  Duration pausedTimeAfter(DateTime since) => _breaks.fold(
      Duration.zero, (total, gap) => total + gap.lengthAfter(since));

  /// How long a finished strength exercise took, leaving out any breaks.
  Duration get duration {
    final elapsed =
        (_endTime ?? _startTime).difference(_startTime) - pausedTime;
    return elapsed.isNegative ? Duration.zero : elapsed;
  }

  /// Whether this is a cardio exercise whose timer has been started.
  bool get hasCardioTime => isCardio && _cardio.laps.isNotEmpty;

  /// A finished cardio exercise's time, which leaves out any pauses.
  Duration get activeTime => _cardio.activeTime(_endTime ?? _startTime);

  Exercise addSet(ExerciseSet set) {
    _sets[set.id] = set;
    return this;
  }

  Exercise setEndTime(DateTime endTime) {
    _endTime = endTime;
    return this;
  }
}
