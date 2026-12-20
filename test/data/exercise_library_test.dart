import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker_app/data/exercise_library.dart';
import 'package:gym_tracker_app/data/exercise_library_json.dart';
import 'package:gym_tracker_app/models/cardio_timer.dart';
import 'package:gym_tracker_app/models/exercise.dart';
import 'package:gym_tracker_app/models/exercise_set.dart';
import 'package:gym_tracker_app/models/library_exercise.dart';
import 'package:gym_tracker_app/models/weight_unit.dart';

import '../helpers/library.dart';

const strength = ExerciseType.strength;
const cardio = ExerciseType.cardio;

final today = DateTime(2026, 10, 6, 9, 41);

Exercise lifted(
  List<ExerciseSet> sets, {
  DateTime? at,
  String? libraryId,
  String name = 'Bench press',
}) =>
    Exercise(
      name,
      {for (final set in sets) set.id: set},
      1,
      at ?? today,
      libraryId: libraryId,
    )..setEndTime((at ?? today).add(const Duration(minutes: 5)));

Exercise ran(Duration time, {DateTime? at, String? libraryId}) => Exercise(
      'Run',
      {},
      1,
      at ?? today,
      type: cardio,
      cardio: CardioTimer(laps: [time]),
      libraryId: libraryId,
    )..setEndTime((at ?? today).add(const Duration(hours: 2)));

void main() {
  group('names', () {
    test('are compared ignoring case and extra spaces', () {
      final bench = entry('Bench press');
      expect(findByName([bench], '  BENCH   Press ', strength), bench);
      expect(findByName([bench], 'Bench', strength), isNull);
    });

    test('are unique within a type, not across types', () {
      final lift = entry('Rowing');
      final row = entry('Rowing', type: cardio);
      expect(findByName([lift, row], 'rowing', strength), lift);
      expect(findByName([lift, row], 'rowing', cardio), row);
      expect(findByName([lift], 'rowing', cardio), isNull);
    });
  });

  group('last time', () {
    String? format(Exercise exercise) {
      final time = LastTime.of(exercise);
      return time == null
          ? null
          : formatLastTime(time, exercise.type, today: today);
    }

    test('strength gives the sets and the heaviest one', () {
      expect(
        format(lifted([
          ExerciseSet(60, 8, 1),
          ExerciseSet(72.5, 6, 2),
          ExerciseSet(70, 6, 3),
        ])),
        '3 sets · top 72.5 kg · Today',
      );
      expect(
          format(lifted([ExerciseSet(60, 8, 1)])), '1 set · top 60 kg · Today');
    });

    test('lb sets are compared and shown in kg, to the nearest half', () {
      // 100 lb is 45.4 kg, so the 50 kg set is heavier.
      expect(
        format(lifted([
          ExerciseSet(100, 8, 1, unit: WeightUnit.lb),
          ExerciseSet(50, 8, 2),
        ])),
        '2 sets · top 50 kg · Today',
      );
      expect(
        format(lifted([ExerciseSet(100, 8, 1, unit: WeightUnit.lb)])),
        '1 set · top 45.5 kg · Today',
      );
    });

    test('cardio gives the active time with no hundredths', () {
      expect(format(ran(const Duration(minutes: 19, milliseconds: 12990))),
          '19:12 · Today');
      expect(format(ran(const Duration(hours: 1, minutes: 2, seconds: 9))),
          '1:02:09 · Today');
    });

    test('there is none for an exercise that recorded nothing', () {
      expect(format(lifted([])), isNull);
      expect(format(Exercise('Run', {}, 1, today, type: cardio)), isNull);
    });

    test('is the newest performance linked to the entry', () {
      final bench = entry('Bench press', id: 'bench');
      final times = lastTimesOf([
        bench,
        entry('Squat', id: 'squat'),
      ], [
        lifted([ExerciseSet(80, 5, 1)],
            at: DateTime(2026, 10, 4), libraryId: 'bench'),
        lifted([ExerciseSet(70, 5, 1)],
            at: DateTime(2026, 10, 1), libraryId: 'bench'),
        // Same name, but saved with no link.
        lifted([ExerciseSet(90, 5, 1)], at: DateTime(2026, 10, 5)),
      ]);
      expect(times.keys, ['bench']);
      expect(times['bench']!.topKg, 80);
    });

    test('an ID the library does not have falls back to the name', () {
      final times = lastTimesOf(
        [entry('Bench press', id: 'kept')],
        [
          lifted([ExerciseSet(80, 5, 1)], libraryId: 'replaced')
        ],
      );
      expect(times.keys, ['kept']);
    });
  });

  group('search', () {
    final library = [
      entry('Incline DB press', used: DateTime(2026, 10, 6, 8)),
      entry('Bench press', used: DateTime(2026, 10, 6, 7)),
      entry('Treadmill run', type: cardio, used: DateTime(2026, 10, 4)),
      entry('Press-up', used: DateTime(2026, 9, 1)),
      entry('Squat', used: DateTime(2026, 8, 1)),
    ];
    List<String> names(ExerciseSearch search) =>
        [for (final result in search.results) result.name];

    test('with no text gives up to 8 of the type, most recent first', () {
      final many = [
        for (var i = 0; i < 10; i++)
          entry('Lift $i', used: DateTime(2026, 10, 1 + i)),
      ]..sort(compareByRecency);
      final search = searchExercises(many, text: ' ', type: strength);
      expect(names(search), [for (var i = 9; i > 1; i--) 'Lift $i']);
      expect(search.counts, {strength: 10, cardio: 0});
      expect(search.canAdd, isFalse);
    });

    test('matches anywhere, with names that start with the text first', () {
      final search = searchExercises(library, text: 'PRESS', type: strength);
      expect(names(search), ['Press-up', 'Incline DB press', 'Bench press']);
      expect(search.counts, {strength: 3, cardio: 0});
      expect(search.canAdd, isTrue);
    });

    test('typing lists every match, not only 8', () {
      final many = [for (var i = 0; i < 12; i++) entry('Lift $i')];
      expect(
        searchExercises(many, text: 'lift', type: strength).results,
        hasLength(12),
      );
    });

    test('a name can be added unless the selected type has it', () {
      bool canAdd(String text, ExerciseType type) =>
          searchExercises(library, text: text, type: type).canAdd;
      expect(canAdd(' bench  PRESS ', strength), isFalse);
      expect(canAdd('Treadmill run', cardio), isFalse);
      expect(canAdd('Treadmill run', strength), isTrue);
      expect(canAdd('Bench press', cardio), isTrue);
    });
  });

  group('merging with the server', () {
    LibraryExercise pending(LibraryExercise entry, DateTime used) =>
        entry.used(used);

    test('keeps the server ID for a name both created', () {
      final local = pending(entry('Hip thrust', id: 'mine'), today)
          .withLastTime(LastTime(at: today, sets: 3, topKg: 80));
      final merged = mergeLibrary(local: [
        local
      ], server: [
        entry('Hip Thrust', id: 'theirs', used: DateTime(2026, 10, 1)),
      ]).single;
      expect(merged.id, 'theirs');
      expect(merged.lastUsedAt, today);
      expect(merged.synced, isFalse);
      expect(merged.lastTime?.sets, 3);
    });

    test('the same name with another type stays a separate entry', () {
      final merged = mergeLibrary(
        local: [pending(entry('Rowing', id: 'mine'), today)],
        server: [entry('Rowing', id: 'theirs', type: cardio)],
      );
      expect({for (final e in merged) e.id}, {'mine', 'theirs'});
    });

    test('keeps what has not synced and drops what the server removed', () {
      final merged = mergeLibrary(
        local: [entry('Old'), pending(entry('New'), today)],
        server: [],
      );
      expect(merged.single.name, 'New');
    });
  });

  test('the device copy comes back as it was written', () {
    final original = entry('Run', type: cardio).used(today).withLastTime(
          LastTime(at: today, activeTime: const Duration(seconds: 90)),
        );
    final read =
        decodeLibrary(encodeLibrary([original], userId: 'user-a')).single;
    expect(read.id, original.id);
    expect(read.type, cardio);
    expect(read.lastUsedAt, today);
    expect(read.synced, isFalse);
    expect(read.lastTime, original.lastTime);
  });
}
