import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker_app/models/exercise.dart';
import 'package:gym_tracker_app/models/exercise_set.dart';
import 'package:gym_tracker_app/models/library_exercise.dart';
import 'package:gym_tracker_app/screens/home/home_screen.dart';
import 'package:gym_tracker_app/screens/home/widgets/workout_action_area/workout_action_area.dart';
import 'package:gym_tracker_app/state/clock_provider.dart';
import 'package:gym_tracker_app/state/current_workout_state.dart';
import 'package:gym_tracker_app/state/exercise_library_state.dart';
import 'package:gym_tracker_app/state/past_workouts_state.dart';
import 'package:gym_tracker_app/state/user_authentication_state.dart';
import 'package:gym_tracker_app/widgets/app_shell.dart';
import 'package:gym_tracker_app/widgets/app_tab_bar.dart';

import '../../helpers/fakes.dart';
import '../../helpers/golden.dart';
import '../../helpers/library.dart';

// The frames of design/handoff-add-exercise-flow/. Where a frame draws a
// keyboard, the golden leaves its space empty.

final _now = DateTime(2026, 10, 6, 9, 41);
final _start = _now.subtract(const Duration(minutes: 2, seconds: 27));

Exercise _done(int id, String name, int seconds, List<(double, int)> sets) =>
    Exercise(
      name,
      {
        for (final (i, set) in sets.indexed)
          id * 10 + i: ExerciseSet(set.$1, set.$2, id * 10 + i),
      },
      id,
      _start,
    )..setEndTime(_start.add(Duration(seconds: seconds)));

void _flowGolden(
  String description, {
  required String name,
  required Future<void> Function(WidgetTester tester) steps,
  List<LibraryExercise>? library,
}) {
  goldenTest(
    description,
    name: name,
    overrides: [
      currentWorkoutProvider.overrideWith(
        () => FakeWorkoutNotifier(
          startedAt: _start,
          exercises: [
            _done(1, 'Incline DB press', 55, [(22, 10), (24, 8)]),
            _done(2, 'Bench press', 78, [(60, 8), (65, 6), (70, 6)]),
          ],
        ),
      ),
      exerciseLibraryProvider.overrideWith(
        () => FakeExerciseLibraryNotifier(library ?? demoLibrary()),
      ),
      userAuthenticationProvider.overrideWith(FakeAuthNotifier.new),
      pastWorkoutsProvider.overrideWith(FakePastWorkoutsNotifier.new),
      clockProvider.overrideWithValue(() => _now),
    ],
    setUp: (tester) async {
      addTearDown(tester.view.resetViewInsets);
      await _tap(tester, find.text('Add exercise'));
      await steps(tester);
    },
    builder: (context) => AppShell(
      selected: AppTab.home,
      onSelected: (_) {},
      hasUnread: true,
      floatingActions: const WorkoutActionArea(),
      child: HomeScreen(
        onOpenWorkout: (_) {},
        onOpenNotifications: () {},
        hasUnread: true,
      ),
    ),
  );
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _row(String name) => find.text(name, findRichText: true).last;

Future<void> _type(WidgetTester tester, String text) async {
  tester.view.viewInsets = const FakeViewPadding(bottom: 291);
  await tester.enterText(find.byType(TextField), text);
  await tester.pumpAndSettle();
}

void main() {
  _flowGolden(
    'P1 picker, recent strength',
    name: 'add_exercise_p1_strength_recent',
    steps: (tester) async {},
  );

  _flowGolden(
    'P2 picker, recent cardio',
    name: 'add_exercise_p2_cardio_recent',
    steps: (tester) => _tap(tester, find.text('Cardio')),
  );

  _flowGolden(
    'P3 picker, one match',
    name: 'add_exercise_p3_one_match',
    steps: (tester) => _type(tester, 'dea'),
  );

  _flowGolden(
    'P4 picker, many matches',
    name: 'add_exercise_p4_many_matches',
    steps: (tester) => _type(tester, 'press'),
  );

  _flowGolden(
    'P5 picker, no past exercises',
    name: 'add_exercise_p5_no_past_exercises',
    library: const [],
    steps: (tester) async {},
  );

  _flowGolden(
    'P6 picker, creating a new exercise',
    name: 'add_exercise_p6_create_new',
    steps: (tester) => _type(tester, 'Sled push'),
  );

  _flowGolden(
    'C1 confirm, past strength exercise',
    name: 'add_exercise_c1_past_strength',
    steps: (tester) => _tap(tester, _row('Bench press')),
  );

  _flowGolden(
    'C2 confirm, past cardio exercise',
    name: 'add_exercise_c2_past_cardio',
    steps: (tester) async {
      await _tap(tester, find.text('Cardio'));
      await _tap(tester, _row('Treadmill run'));
    },
  );

  _flowGolden(
    'C3 confirm, new exercise',
    name: 'add_exercise_c3_new_exercise',
    steps: (tester) async {
      await _type(tester, 'Sled push');
      tester.view.resetViewInsets();
      await _tap(
        tester,
        find.text('Add “Sled push” as a new strength exercise'),
      );
    },
  );

  _flowGolden(
    'X1 change, with the current choice ticked',
    name: 'add_exercise_x1_change',
    steps: (tester) async {
      await _tap(tester, _row('Bench press'));
      await _tap(tester, find.text('Change'));
    },
  );
}
