import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker_app/screens/home/home_screen.dart';
import 'package:gym_tracker_app/state/clock_provider.dart';
import 'package:gym_tracker_app/state/current_tab_state.dart';
import 'package:gym_tracker_app/state/current_workout_state.dart';
import 'package:gym_tracker_app/state/past_workouts_state.dart';
import 'package:gym_tracker_app/state/user_authentication_state.dart';

import '../../helpers/demo.dart';
import '../../helpers/fakes.dart';
import '../../helpers/pump.dart';

Future<void> pumpHome(WidgetTester tester) => pumpApp(
      tester,
      HomeScreen(onOpenNotifications: () {}, onOpenWorkout: (_) {}),
      overrides: [
        currentWorkoutProvider.overrideWith(FakeWorkoutNotifier.new),
        userAuthenticationProvider.overrideWith(FakeAuthNotifier.new),
        pastWorkoutsProvider
            .overrideWith(() => FakePastWorkoutsNotifier(demoHistory())),
        clockProvider.overrideWithValue(() => demoNow),
      ],
    );

TabItem tab(WidgetTester tester) => ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    ).read(currentTabProvider).currentTab;

/// A point in the page below the toggle, clear of other controls.
Offset page(WidgetTester tester) =>
    tester.getCenter(find.byType(HomeScreen)) + const Offset(0, 200);

void main() {
  testWidgets('swiping left shows Previous and swiping right shows Current',
      (tester) async {
    await pumpHome(tester);
    expect(tab(tester), TabItem.currentWorkout);

    await tester.flingFrom(page(tester), const Offset(-200, 0), 1000);
    await tester.pumpAndSettle();
    expect(tab(tester), TabItem.previousWorkouts);
    expect(find.text('OCTOBER'), findsOneWidget);

    await tester.flingFrom(page(tester), const Offset(200, 0), 1000);
    await tester.pumpAndSettle();
    expect(tab(tester), TabItem.currentWorkout);
  });

  testWidgets('a slow, short sideways nudge changes nothing', (tester) async {
    await pumpHome(tester);

    await tester.timedDragFrom(
      page(tester),
      const Offset(-30, 0),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(tab(tester), TabItem.currentWorkout);
  });

  testWidgets('a slow but long swipe still switches', (tester) async {
    await pumpHome(tester);

    await tester.timedDragFrom(
      page(tester),
      const Offset(-120, 0),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(tab(tester), TabItem.previousWorkouts);
  });

  testWidgets('swiping towards the tab already shown does nothing',
      (tester) async {
    await pumpHome(tester);

    await tester.flingFrom(page(tester), const Offset(200, 0), 1000);
    await tester.pumpAndSettle();
    expect(tab(tester), TabItem.currentWorkout);
  });

  testWidgets('a vertical drag scrolls without switching', (tester) async {
    await pumpHome(tester);
    await tester.flingFrom(page(tester), const Offset(-200, 0), 1000);
    await tester.pumpAndSettle();

    await tester.flingFrom(page(tester), const Offset(-20, -300), 1000);
    await tester.pumpAndSettle();
    expect(tab(tester), TabItem.previousWorkouts);
  });
}
