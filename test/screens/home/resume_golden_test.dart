import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker_app/models/cardio_timer.dart';
import 'package:gym_tracker_app/models/exercise.dart';
import 'package:gym_tracker_app/models/exercise_set.dart';
import 'package:gym_tracker_app/screens/home/home_screen.dart';
import 'package:gym_tracker_app/screens/home/widgets/workout_action_area/workout_action_area.dart';
import 'package:gym_tracker_app/state/clock_provider.dart';
import 'package:gym_tracker_app/state/current_workout_state.dart';
import 'package:gym_tracker_app/state/past_workouts_state.dart';
import 'package:gym_tracker_app/state/user_authentication_state.dart';
import 'package:gym_tracker_app/widgets/app_shell.dart';
import 'package:gym_tracker_app/widgets/app_tab_bar.dart';

import '../../helpers/fakes.dart';
import '../../helpers/golden.dart';

// Frames R1–R5 of design/handoff-resume-hundredths/. Bench press then
// Incline DB press, which ended at 00:55 of exercise time with 00:38 of rest;
// in the cardio frames a Treadmill run follows.

final _now = DateTime(2026, 10, 7, 9, 41);

DateTime _ago(int seconds) => _now.subtract(Duration(seconds: seconds));

Exercise _bench(DateTime start) => Exercise(
      'Bench press',
      {
        1: ExerciseSet(60, 8, 1),
        2: ExerciseSet(65, 6, 2),
        3: ExerciseSet(70, 6, 3),
      },
      1,
      start,
    )..setEndTime(start.add(const Duration(minutes: 1, seconds: 18)));

/// Started 140 s ago and ended 85 s ago, as in R1. With [resumed] it was
/// resumed just now, as in R3.
Exercise _incline({bool resumed = false}) {
  final ended = _ago(85);
  final exercise = Exercise(
    'Incline DB press',
    {
      4: ExerciseSet(22, 10, 4,
          savedAt: ended.subtract(const Duration(seconds: 50))),
      5: ExerciseSet(24, 8, 5,
          savedAt: ended.subtract(const Duration(seconds: 38))),
    },
    2,
    _ago(140),
    breaks: [if (resumed) ExerciseBreak(ended, _now)],
  );
  return resumed ? exercise : (exercise..setEndTime(ended));
}

/// A run that ended two minutes ago. With [resumed] it is active again,
/// paused since now.
Exercise _run(List<int> laps, {bool resumed = false}) {
  final ended = _ago(120);
  final timer = CardioTimer.fromLapMilliseconds(laps);
  final exercise = Exercise(
    'Treadmill run',
    {},
    6,
    _ago(1320),
    type: ExerciseType.cardio,
    cardio: resumed ? CardioTimer(laps: timer.laps, pausedAt: _now) : timer,
    breaks: [if (resumed) ExerciseBreak(ended, _now)],
  );
  return resumed ? exercise : (exercise..setEndTime(ended));
}

void _resumeGolden(
  String description, {
  required String name,
  required FakeWorkoutNotifier Function() workout,
  String? open,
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
      if (open != null) {
        await tester.tap(find.text(open).first);
      }
      await tester.pumpAndSettle();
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

void main() {
  // Workout clock 04:20 in the strength frames, 25:00 in the cardio ones.
  final strengthStart = _ago(260);
  final cardioStart = _ago(1500);

  _resumeGolden(
    'R1: the latest strength exercise open shows Resume exercise',
    name: 'resume_r1_strength_expanded',
    open: 'Incline DB press',
    workout: () => FakeWorkoutNotifier(
      startedAt: strengthStart,
      exercises: [_bench(strengthStart), _incline()],
    ),
  );

  _resumeGolden(
    'R2: the latest cardio exercise open shows Resume exercise',
    name: 'resume_r2_cardio_expanded',
    open: 'Treadmill run',
    workout: () => FakeWorkoutNotifier(
      startedAt: cardioStart,
      exercises: [
        _bench(cardioStart),
        _incline(),
        _run(const [612480, 540070])
      ],
    ),
  );

  _resumeGolden(
    'R3: resumed strength carries its timers on',
    name: 'resume_r3_after_resume_strength',
    workout: () => FakeWorkoutNotifier(
      startedAt: strengthStart,
      exercises: [_bench(strengthStart)],
      currentExercise: _incline(resumed: true),
    ),
  );

  _resumeGolden(
    'R4: resumed cardio with two laps is paused on lap 2',
    name: 'resume_r4_after_resume_cardio_2_laps',
    workout: () => FakeWorkoutNotifier(
      startedAt: cardioStart,
      exercises: [_bench(cardioStart), _incline()],
      currentExercise: _run(const [612480, 540070], resumed: true),
    ),
  );

  _resumeGolden(
    'R5: resumed cardio with one lap is paused with no lap list',
    name: 'resume_r5_after_resume_cardio_1_lap',
    workout: () => FakeWorkoutNotifier(
      startedAt: cardioStart,
      exercises: [_bench(cardioStart), _incline()],
      currentExercise: _run(const [1152550], resumed: true),
    ),
  );
}
