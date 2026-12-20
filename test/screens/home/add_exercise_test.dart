import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker_app/models/cardio_timer.dart';
import 'package:gym_tracker_app/models/library_exercise.dart';
import 'package:gym_tracker_app/screens/home/widgets/workout_action_area/workout_action_area.dart';
import 'package:gym_tracker_app/state/clock_provider.dart';
import 'package:gym_tracker_app/state/current_workout_state.dart';
import 'package:gym_tracker_app/state/exercise_library_state.dart';
import 'package:gym_tracker_app/widgets/app_button.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../helpers/fakes.dart';
import '../../helpers/library.dart';
import '../../helpers/pump.dart';

final _now = DateTime(2026, 10, 6, 9, 41);

void main() {
  late FakeWorkoutNotifier workout;
  late FakeExerciseLibraryNotifier library;

  /// Opens the picker from the floating button.
  Future<void> open(
    WidgetTester tester, {
    List<LibraryExercise>? exercises,
  }) async {
    workout = FakeWorkoutNotifier(startedAt: _now);
    library = FakeExerciseLibraryNotifier(exercises ?? demoLibrary());
    await pumpApp(
      tester,
      const Align(
        alignment: Alignment.bottomCenter,
        child: WorkoutActionArea(),
      ),
      overrides: [
        currentWorkoutProvider.overrideWith(() => workout),
        exerciseLibraryProvider.overrideWith(() => library),
        clockProvider.overrideWithValue(() => _now),
      ],
    );
    await tester.tap(find.text('Add exercise'));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pumpAndSettle();
  }

  Finder row(String name) => find.text(name, findRichText: true);
  final confirm = find.widgetWithText(AppButton, 'Add exercise');
  final picker = find.text('Choose exercise');

  /// The name on the add-new row, not the same text in the search field.
  Finder addNewName(String name) =>
      find.byWidgetPredicate((w) => w is Text && w.data == name);

  void expectNothingAdded() {
    expect(workout.startedExercises, isEmpty);
    expect(library.uses, isEmpty);
  }

  testWidgets('opens on Strength with the recent ones and no keyboard',
      (tester) async {
    await open(tester);
    expect(picker, findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(find.text('RECENT'), findsOneWidget);
    expect(find.text('16'), findsOneWidget);
    expect(find.text('2 sets · top 24 kg · Today'), findsOneWidget);
    expect(row('Seated row'), findsOneWidget);
    // The ninth most recent.
    expect(row('Overhead press'), findsNothing);

    await tap(tester, find.text('Cardio'));
    expect(row('Bench press'), findsNothing);
    expect(find.text('Cardio · 19:12 · 4 Oct'), findsOneWidget);
  });

  testWidgets('a past strength exercise is confirmed, then added',
      (tester) async {
    await open(tester);
    await tap(tester, row('Bench press'));
    expect(picker, findsNothing);
    expect(find.text('Last time: 3 sets · top 70 kg · Today'), findsOneWidget);
    expectNothingAdded();

    await tap(tester, confirm);
    expect(workout.startedExercises, ['Bench press']);
    expect(workout.startedTypes, [ExerciseType.strength]);
    expect(workout.startedLibraryIds, ['Bench press']);
    expect(library.uses, [('Bench press', ExerciseType.strength)]);
    expect(confirm, findsNothing);
  });

  testWidgets('a cardio exercise is added without starting its timer',
      (tester) async {
    await open(tester);
    await tap(tester, find.text('Cardio'));
    await tap(tester, row('Treadmill run'));
    expect(find.text('Last time: 19:12 · 4 Oct'), findsOneWidget);
    await tap(tester, confirm);
    expect(workout.startedTypes, [ExerciseType.cardio]);
    expect(workout.cardioActions, isEmpty);
  });

  testWidgets('a new name is only saved once it is added', (tester) async {
    await open(tester);
    await type(tester, '  Sled   push ');
    expect(
      find.text('No past strength exercises match “Sled push”. '
          'It’ll be added as a new exercise.'),
      findsOneWidget,
    );
    final addNew = find.text('Add as a new strength exercise');
    expect(addNewName('Sled push'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Sled push\nAdd as a new strength exercise'),
      findsOneWidget,
      reason: 'a screen reader reads the row as one button',
    );
    await tap(tester, addNew);
    expect(find.text('Sled push'), findsOneWidget);
    // The sheet's title and the card's third line.
    expect(find.text('New exercise'), findsNWidgets(2));

    await tester.tapAt(const Offset(195, 40));
    await tester.pumpAndSettle();
    expectNothingAdded();

    await tap(tester, find.text('Add exercise'));
    await type(tester, 'Sled push');
    await tap(tester, addNew);
    await tap(tester, confirm);
    expect(library.uses, [('Sled push', ExerciseType.strength)]);
    expect(workout.startedExercises, ['Sled push']);
    expect(workout.startedLibraryIds, ['new-Sled push']);
  });

  testWidgets(
      'on the add-new row a long name is cut to one line and the message '
      'wraps', (tester) async {
    // Large text, so the message cannot fit on one line.
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester);
    const long = 'Single-arm landmine press with a pause at the top';
    await type(tester, long);

    final name = tester.renderObject<RenderParagraph>(addNewName(long));
    expect(name.didExceedMaxLines, isTrue, reason: 'the name is cut short');
    final lineHeight = name.size.height;

    final message =
        tester.renderObject<RenderParagraph>(find.text('Add as a new strength '
            'exercise'));
    expect(message.didExceedMaxLines, isFalse);
    expect(message.size.height, greaterThan(lineHeight),
        reason: 'the message wraps onto more lines');
  });

  testWidgets('search counts both tabs and clears', (tester) async {
    await open(tester);
    await type(tester, 'press');
    expect(find.text('8 MATCHES'), findsOneWidget);
    expect(find.text('8'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    await type(tester, 'dea');
    expect(find.text('1 MATCH'), findsOneWidget);
    await tap(tester, find.byIcon(LucideIcons.circleX));
    expect(find.text('RECENT'), findsOneWidget);
    expect(find.byIcon(LucideIcons.circleX), findsNothing);
  });

  testWidgets('an existing name can be added under the other type only',
      (tester) async {
    await open(tester);
    await type(tester, 'treadmill run');
    expect(addNewName('treadmill run'), findsOneWidget);
    expect(find.text('Add as a new strength exercise'), findsOneWidget);
    await tap(tester, find.text('Cardio'));
    expect(find.textContaining('as a new cardio exercise'), findsNothing);
    expect(find.text('1 MATCH'), findsOneWidget);
  });

  testWidgets('with no history it says so, and a name can still be added',
      (tester) async {
    await open(tester, exercises: []);
    expect(find.text('No past strength exercises yet'), findsOneWidget);
    expect(find.text('RECENT'), findsNothing);
    await tap(tester, find.text('Cardio'));
    expect(find.text('No past cardio exercises yet'), findsOneWidget);
    await type(tester, 'Swim');
    expect(addNewName('Swim'), findsOneWidget);
    expect(find.text('Add as a new cardio exercise'), findsOneWidget);
    expect(find.text('No past cardio exercises yet'), findsOneWidget);
  });

  testWidgets('with no last time, nothing is shown in its place',
      (tester) async {
    await open(tester, exercises: [entry('Hip thrust')]);
    expect(find.textContaining('·'), findsNothing);
    await tap(tester, row('Hip thrust'));
    expect(find.text('Strength'), findsOneWidget);
    expect(find.textContaining('Last time'), findsNothing);
    expect(find.text('New exercise'), findsOneWidget);
  });

  group('cancel', () {
    testWidgets('from a fresh picker leaves the flow', (tester) async {
      await open(tester);
      await tap(tester, find.text('Cancel'));
      expect(picker, findsNothing);
      expect(confirm, findsNothing);
      expectNothingAdded();
    });

    testWidgets('from Change keeps the previous choice', (tester) async {
      await open(tester);
      await tap(tester, find.text('Cardio'));
      await tap(tester, row('Treadmill run'));
      await tap(tester, find.text('Change'));
      expect(picker, findsOneWidget);
      expect(tester.testTextInput.isVisible, isFalse);
      // On the choice's tab, with it ticked.
      expect(find.byIcon(LucideIcons.check), findsOneWidget);
      expect(row('Cool-down jog'), findsOneWidget);

      await tap(tester, find.text('Cancel'));
      expect(picker, findsNothing);
      expect(row('Treadmill run'), findsOneWidget);
      await tap(tester, confirm);
      expect(workout.startedExercises, ['Treadmill run']);
    });

    testWidgets('dismissing the picker does the same', (tester) async {
      await open(tester);
      await tap(tester, row('Bench press'));
      await tap(tester, find.text('Change'));
      await tester.tapAt(const Offset(195, 20));
      await tester.pumpAndSettle();
      expect(picker, findsNothing);
      expect(row('Bench press'), findsOneWidget);
      expect(confirm, findsOneWidget);
    });
  });

  testWidgets('Change can pick another exercise', (tester) async {
    await open(tester);
    await tap(tester, row('Bench press'));
    await tap(tester, find.text('Change'));
    await tap(tester, row('Deadlift'));
    await tap(tester, confirm);
    expect(workout.startedExercises, ['Deadlift']);
  });

  testWidgets('the sheet stays below a tall status bar', (tester) async {
    tester.view.padding = const FakeViewPadding(top: 62 * 3);
    tester.view.viewPadding = const FakeViewPadding(top: 62 * 3);
    addTearDown(tester.view.reset);
    await open(tester);
    expect(tester.getTopLeft(picker).dy, greaterThan(62 + 30));
  });

  testWidgets('large text and a keyboard do not overflow', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300 * 3);
    addTearDown(tester.view.reset);
    await type(tester, 'press');
    expect(tester.takeException(), isNull);
    await tap(tester, row('Bench press'));
    expect(tester.takeException(), isNull);
  });
}
