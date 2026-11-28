import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker_app/models/cardio_timer.dart';
import 'package:gym_tracker_app/models/exercise.dart';
import 'package:gym_tracker_app/models/exercise_set.dart';
import 'package:gym_tracker_app/models/weight_unit.dart';
import 'package:gym_tracker_app/models/workout.dart';
import 'package:gym_tracker_app/screens/home/home_screen.dart';
import 'package:gym_tracker_app/screens/home/widgets/workout_action_area/workout_action_area.dart';
import 'package:gym_tracker_app/screens/workout_detail/workout_detail_screen.dart';
import 'package:gym_tracker_app/screens/workout_summary/workout_summary_screen.dart';
import 'package:gym_tracker_app/state/clock_provider.dart';
import 'package:gym_tracker_app/state/current_workout_state.dart';
import 'package:gym_tracker_app/state/past_workouts_state.dart';
import 'package:gym_tracker_app/state/user_authentication_state.dart';
import 'package:gym_tracker_app/widgets/app_shell.dart';
import 'package:gym_tracker_app/widgets/app_tab_bar.dart';

import '../../helpers/fakes.dart';
import '../../helpers/golden.dart';

// The states in the frames table of design/handoff-units-cardio/SPEC.md. The
// seed workout behind each: Bench press and Incline DB press done, then
// Treadmill run.

final _now = DateTime(2026, 10, 7, 9, 41);
final _workoutStart = _now.subtract(const Duration(minutes: 22, seconds: 20));

DateTime _ago(int seconds) => _now.subtract(Duration(seconds: seconds));
DateTime _agoMs(int ms) => _now.subtract(Duration(milliseconds: ms));

/// The lap times of design/handoff-resume-hundredths/ frames H1–H4.
const _lap1 = Duration(milliseconds: 612480);
const _lap2Live = Duration(milliseconds: 95310);
const _lap2 = Duration(milliseconds: 540070);

List<Exercise> _doneExercises() => [
      Exercise(
        'Bench press',
        {
          1: ExerciseSet(60, 8, 1),
          2: ExerciseSet(65, 6, 2),
          3: ExerciseSet(70, 6, 3),
        },
        1,
        _workoutStart,
      )..setEndTime(_workoutStart.add(const Duration(minutes: 1, seconds: 18))),
      Exercise(
        'Incline DB press',
        {
          4: ExerciseSet(22, 10, 4),
          5: ExerciseSet(24, 8, 5),
        },
        2,
        _workoutStart.add(const Duration(minutes: 2)),
      )..setEndTime(_workoutStart.add(const Duration(minutes: 2, seconds: 55))),
    ];

Exercise _treadmill(CardioTimer timer) => Exercise(
      'Treadmill run',
      {},
      6,
      _ago(1200),
      type: ExerciseType.cardio,
      cardio: timer,
    );

void _cardioGolden(
  String description, {
  required String name,
  required FakeWorkoutNotifier Function() workout,
  Future<void> Function(WidgetTester tester)? setUp,
  bool running = false,
}) {
  goldenTest(
    description,
    name: name,
    overrides: [
      currentWorkoutProvider.overrideWith(workout),
      userAuthenticationProvider.overrideWith(FakeAuthNotifier.new),
      pastWorkoutsProvider.overrideWith(FakePastWorkoutsNotifier.new),
      clockProvider.overrideWithValue(() => _now),
    ],
    setUp: (tester) async {
      await setUp?.call(tester);
      if (!running) {
        await tester.pumpAndSettle();
        return;
      }
      // A running cardio time ticks every frame, so the screen never settles.
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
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

/// A strength exercise with one set in kg and two in lb.
Exercise _mixedUnits({bool done = true}) {
  final exercise = Exercise(
    'Incline DB press',
    {
      4: ExerciseSet(22, 10, 4, savedAt: _ago(50)),
      5: ExerciseSet(53, 8, 5, savedAt: _ago(38), unit: WeightUnit.lb),
      7: ExerciseSet(57.5, 6, 7, savedAt: _ago(20), unit: WeightUnit.lb),
    },
    2,
    _ago(55),
  );
  return done ? (exercise..setEndTime(_now)) : exercise;
}

Exercise _finishedRun() =>
    _treadmill(const CardioTimer(laps: [_lap1, _lap2]))..setEndTime(_now);

Workout _mixedWorkout() {
  final strength = _mixedUnits();
  final run = _finishedRun();
  return Workout(
    testId(1),
    _workoutStart,
    _now,
    {strength.id: strength, run.id: run},
    title: 'Push and run',
  );
}

Workout _cardioOnlyWorkout() {
  final run = _finishedRun();
  return Workout(
    testId(2),
    _workoutStart,
    _now,
    {run.id: run},
    title: 'Morning run',
  );
}

FakeWorkoutNotifier _active(CardioTimer timer) => FakeWorkoutNotifier(
      startedAt: _workoutStart,
      exercises: _doneExercises(),
      currentExercise: _treadmill(timer),
    );

void main() {
  _cardioGolden(
    'new exercise sheet, Strength selected',
    name: 'cardio_1_new_exercise',
    workout: () => FakeWorkoutNotifier(
      startedAt: _workoutStart,
      exercises: _doneExercises(),
    ),
    setUp: (tester) => tester.tap(find.text('Add exercise')),
  );

  _cardioGolden(
    'new exercise sheet, Cardio selected and named',
    name: 'cardio_1b_new_exercise_cardio',
    workout: () => FakeWorkoutNotifier(
      startedAt: _workoutStart,
      exercises: _doneExercises(),
    ),
    setUp: (tester) async {
      await tester.tap(find.text('Add exercise'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cardio'));
      await tester.enterText(find.byType(TextField), 'Treadmill run');
    },
  );

  _cardioGolden(
    'cardio added, not started',
    name: 'cardio_2_not_started',
    workout: () => _active(const CardioTimer()),
  );

  // cardio_3 to cardio_6 are frames H1 to H4.
  _cardioGolden(
    'cardio running with one lap',
    name: 'cardio_3_running_timer_only',
    running: true,
    workout: () => _active(
      CardioTimer(
        laps: const [Duration.zero],
        runningSince: _agoMs(_lap1.inMilliseconds),
      ),
    ),
  );

  _cardioGolden(
    'cardio running with two laps',
    name: 'cardio_4_running_with_laps',
    running: true,
    workout: () => _active(
      CardioTimer(
        laps: const [_lap1, Duration.zero],
        runningSince: _agoMs(_lap2Live.inMilliseconds),
      ),
    ),
  );

  _cardioGolden(
    'cardio paused with two laps',
    name: 'cardio_5_paused',
    workout: () => _active(
      CardioTimer(
        laps: const [_lap1, _lap2],
        pausedAt: _ago(42),
      ),
    ),
  );

  _cardioGolden(
    'cardio finished and opened in the workout',
    name: 'cardio_6_finished',
    workout: () => FakeWorkoutNotifier(
      startedAt: _workoutStart,
      exercises: [
        ..._doneExercises(),
        _treadmill(const CardioTimer(laps: [_lap1, _lap2]))..setEndTime(_now),
      ],
    ),
    setUp: (tester) => tester.tap(find.text('Treadmill run')),
  );

  // Sets in lb everywhere a set is listed.
  _cardioGolden(
    'active exercise with sets in kg and lb',
    name: 'units_active_exercise',
    workout: () => FakeWorkoutNotifier(
      startedAt: _workoutStart,
      currentExercise: _mixedUnits(done: false),
    ),
  );

  _cardioGolden(
    'set menu for a set in lb',
    name: 'units_set_menu',
    workout: () => FakeWorkoutNotifier(
      startedAt: _workoutStart,
      currentExercise: _mixedUnits(done: false),
    ),
    setUp: (tester) =>
        tester.tap(find.bySemanticsLabel(RegExp('Set 2 options'))),
  );

  _cardioGolden(
    'finished exercise opened, with sets in kg and lb',
    name: 'units_completed_expanded',
    workout: () => FakeWorkoutNotifier(
      startedAt: _workoutStart,
      exercises: [_mixedUnits()],
    ),
    setUp: (tester) => tester.tap(find.text('Incline DB press')),
  );

  goldenTest(
    'workout detail with lb sets and cardio laps',
    name: 'detail_units_cardio',
    overrides: [
      clockProvider.overrideWithValue(() => _now),
      pastWorkoutsProvider.overrideWith(
        () => FakePastWorkoutsNotifier([_mixedWorkout()]),
      ),
    ],
    setUp: (tester) async {
      await tester.ensureVisible(find.text('Lap 2'));
      await tester.pumpAndSettle();
    },
    builder: (context) => AppShell(
      selected: AppTab.home,
      onSelected: (_) {},
      hasUnread: true,
      child: WorkoutDetailScreen(workoutId: testId(1), onClose: () {}),
    ),
  );

  goldenTest(
    'summary leaves cardio out of the volume bars',
    name: 'summary_units_cardio',
    builder: (context) => WorkoutSummaryScreen(workout: _mixedWorkout()),
  );

  goldenTest(
    'summary of a cardio-only workout has no volume card',
    name: 'summary_cardio_only',
    builder: (context) => WorkoutSummaryScreen(workout: _cardioOnlyWorkout()),
  );
}
