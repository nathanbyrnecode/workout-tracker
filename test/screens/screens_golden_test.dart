import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker_app/data/place_search/place_search_service.dart';
import 'package:gym_tracker_app/data/tracker_stats.dart';
import 'package:gym_tracker_app/models/app_notification.dart';
import 'package:gym_tracker_app/models/exercise.dart';
import 'package:gym_tracker_app/models/exercise_set.dart';
import 'package:gym_tracker_app/screens/home/home_screen.dart';
import 'package:gym_tracker_app/screens/home/widgets/sheets/hold_to_discard_button.dart';
import 'package:gym_tracker_app/screens/home/widgets/workout_action_area/workout_action_area.dart';
import 'package:gym_tracker_app/screens/notifications/notifications_screen.dart';
import 'package:gym_tracker_app/screens/profile/profile_screen.dart';
import 'package:gym_tracker_app/screens/tracker/tracker_screen.dart';
import 'package:gym_tracker_app/screens/tracker/widgets/tracker_grid.dart';
import 'package:gym_tracker_app/screens/welcome/welcome_screen.dart';
import 'package:gym_tracker_app/data/backend.dart';
import 'package:gym_tracker_app/state/backend_state.dart';
import 'package:gym_tracker_app/screens/welcome/widgets/email_auth_sheet.dart';
import 'package:gym_tracker_app/screens/workout_detail/manual_workout_detail_screen.dart';
import 'package:gym_tracker_app/screens/workout_detail/workout_detail_screen.dart';
import 'package:gym_tracker_app/screens/workout_summary/workout_summary_screen.dart';
import 'package:gym_tracker_app/state/clock_provider.dart';
import 'package:gym_tracker_app/state/current_tab_state.dart';
import 'package:gym_tracker_app/state/current_workout_state.dart';
import 'package:gym_tracker_app/state/manual_workouts_state.dart';
import 'package:gym_tracker_app/state/notifications_state.dart'
    show notificationsProvider;
import 'package:gym_tracker_app/state/notifications_state.dart'
    as notifications_state;
import 'package:gym_tracker_app/state/past_workouts_state.dart';
import 'package:gym_tracker_app/state/user_authentication_state.dart';
import 'package:gym_tracker_app/widgets/app_button.dart';
import 'package:gym_tracker_app/widgets/app_shell.dart';
import 'package:gym_tracker_app/widgets/app_tab_bar.dart';
import 'package:gym_tracker_app/state/workout_sync_state.dart';
import 'package:gym_tracker_app/widgets/app_messenger.dart';

import '../helpers/demo.dart';
import '../helpers/fakes.dart';
import '../helpers/golden.dart';

class _PreviousTab extends CurrentTabNotifier {
  @override
  CurrentTabStateData build() => (currentTab: TabItem.previousWorkouts);
}

final _notifications = [
  AppNotification(
    id: 'a',
    title: 'Time to train',
    body: "You haven't logged a workout in 3 days.",
    time: DateTime(2026, 10, 6, 9),
  ),
  AppNotification(
    id: 'b',
    title: 'Workout saved',
    body: '03/10/26 · 1 exercise · 2 sets · 20 reps',
    time: DateTime(2026, 10, 2, 18),
    read: true,
  ),
  AppNotification(
    id: 'c',
    title: 'Welcome aboard',
    body: 'Start your first workout from the Home tab.',
    time: DateTime(2026, 8, 24, 12),
    read: true,
  ),
];

// The design's workout in progress: Bench press done, Incline DB press active.
final _workoutStart = demoNow.subtract(const Duration(minutes: 2, seconds: 27));

FakeWorkoutNotifier _liveWorkout({bool activeExercise = true}) =>
    FakeWorkoutNotifier(
      startedAt: _workoutStart,
      exercises: [
        Exercise(
          'Bench press',
          {
            1: ExerciseSet(60, 8, 1),
            2: ExerciseSet(65, 6, 2),
            3: ExerciseSet(70, 6, 3),
          },
          1,
          _workoutStart,
        )..setEndTime(
            _workoutStart.add(const Duration(minutes: 1, seconds: 18))),
      ],
      currentExercise: activeExercise
          ? Exercise(
              'Incline DB press',
              {
                4: ExerciseSet(22, 10, 4,
                    savedAt: demoNow.subtract(const Duration(seconds: 50))),
                5: ExerciseSet(24, 8, 5,
                    savedAt: demoNow.subtract(const Duration(seconds: 38))),
              },
              2,
              demoNow.subtract(const Duration(seconds: 55)),
            )
          : null,
    );

/// A screen inside the shell, with every provider it could read faked.
void screenGolden(
  String description, {
  required String name,
  required AppTab tab,
  required Widget Function() screen,
  FakeWorkoutNotifier Function()? workout,
  List<AppNotification> notifications = const [],
  bool emptyHistory = false,

  /// Moves the most recent demo workout from the server to the device, so
  /// it shows as not synced.
  bool firstNotSynced = false,
  bool previousTab = false,
  bool? hasUnread,
  bool placeSearch = false,
  bool settle = true,
  Future<void> Function(WidgetTester tester)? setUp,
}) {
  goldenTest(
    description,
    name: name,
    overrides: [
      clockProvider.overrideWithValue(() => demoNow),
      currentWorkoutProvider.overrideWith(workout ?? FakeWorkoutNotifier.new),
      userAuthenticationProvider.overrideWith(FakeAuthNotifier.new),
      pastWorkoutsProvider.overrideWith(
        () => FakePastWorkoutsNotifier(
          emptyHistory
              ? []
              : firstNotSynced
                  ? demoHistory().skip(1).toList()
                  : demoHistory(),
        ),
      ),
      if (firstNotSynced)
        workoutSyncProvider.overrideWith(
          () => FakeWorkoutSyncNotifier(
            workouts: [notSynced(demoHistory().first)],
          ),
        ),
      manualWorkoutsProvider.overrideWith(
        () => FakeManualWorkoutsNotifier(
          emptyHistory ? [] : demoManualWorkouts(),
        ),
      ),
      notificationsProvider
          .overrideWith(() => FakeNotificationsNotifier(notifications)),
      if (previousTab) currentTabProvider.overrideWith(_PreviousTab.new),
      // Goldens never reach a real place service. With the fake, the
      // credit line shows as it does in the app.
      placeSearchServiceProvider.overrideWithValue(
        placeSearch
            ? FakePlaceSearchService(
                attribution: '© OpenStreetMap contributors',
              )
            : const UnavailablePlaceSearchService(),
      ),
    ],
    setUp: (tester) async {
      await setUp?.call(tester);
      if (settle) {
        await tester.pumpAndSettle();
      }
    },
    builder: (context) => Consumer(
      builder: (context, ref, child) => AppShell(
        selected: tab,
        onSelected: (_) {},
        // The design's screenshots show the bell's dot, so most goldens do
        // too. The Notifications goldens take it from the provider, as the
        // app does, to show that opening the tab clears it.
        hasUnread: hasUnread ??
            notifications_state.hasUnread(ref.watch(notificationsProvider)),
        floatingActions: tab == AppTab.home ? const WorkoutActionArea() : null,
        child: screen(),
      ),
    ),
  );
}

/// A detail screen inside the shell, as it is shown over the tab that
/// opened it, with the demo data behind it.
void detailGolden(
  String description, {
  required String name,
  required AppTab tab,
  required Widget Function() screen,
  bool firstNotSynced = false,
  bool firstManualNotSynced = false,
  Future<void> Function(WidgetTester tester)? setUp,
}) {
  goldenTest(
    description,
    name: name,
    overrides: [
      clockProvider.overrideWithValue(() => demoNow),
      if (firstManualNotSynced) ...[
        manualWorkoutsProvider.overrideWith(
          () => FakeManualWorkoutsNotifier(
            demoManualWorkouts().skip(1).toList(),
          ),
        ),
        workoutSyncProvider.overrideWith(
          () => FakeWorkoutSyncNotifier(
            manualWorkouts: [notSyncedManual(demoManualWorkouts().first)],
          ),
        ),
      ],
      pastWorkoutsProvider.overrideWith(
        () => FakePastWorkoutsNotifier(
          firstNotSynced ? demoHistory().skip(1).toList() : demoHistory(),
        ),
      ),
      if (firstNotSynced)
        workoutSyncProvider.overrideWith(
          () => FakeWorkoutSyncNotifier(
            workouts: [notSynced(demoHistory().first)],
          ),
        ),
      if (!firstManualNotSynced)
        manualWorkoutsProvider.overrideWith(
          () => FakeManualWorkoutsNotifier(demoManualWorkouts()),
        ),
      placeSearchServiceProvider.overrideWithValue(FakePlaceSearchService()),
    ],
    setUp: (tester) async {
      await setUp?.call(tester);
      await tester.pumpAndSettle();
    },
    builder: (context) => AppShell(
      selected: tab,
      onSelected: (_) {},
      hasUnread: true,
      child: screen(),
    ),
  );
}

Widget _home() => HomeScreen(
      onOpenNotifications: () {},
      onOpenWorkout: (_) {},
      hasUnread: true,
    );

Widget _tracker() => TrackerScreen(
      onOpenWorkout: (_) {},
      onOpenManualWorkout: (_) {},
      onOpenLiveWorkout: () {},
    );

Future<void> _tapDay(WidgetTester tester, DateTime day) async {
  for (var week = 0; week < trackerWeeks; week++) {
    for (var weekday = 0; weekday < 7; weekday++) {
      if (trackerGridDay(demoNow, week, weekday) == day) {
        await tester.tapAt(
          tester.getTopLeft(find.byType(TrackerGrid)) +
              TrackerGrid.cellRect(week, weekday).center,
        );
        return;
      }
    }
  }
}

void main() {
  // ── Sheets (fit-epic.6) ────────────────────────────────────────────────
  screenGolden(
    'set sheet when adding',
    name: 'sheet_set_add',
    hasUnread: true,
    tab: AppTab.home,
    screen: _home,
    workout: _liveWorkout,
    setUp: (tester) => tester.tap(find.text('Add set')),
  );

  screenGolden(
    'set sheet switched to lb',
    name: 'sheet_set_add_lb',
    hasUnread: true,
    tab: AppTab.home,
    screen: _home,
    workout: _liveWorkout,
    setUp: (tester) async {
      await tester.tap(find.text('Add set'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Weight in kg. Switch to lb'));
    },
  );

  screenGolden(
    'set sheet when editing',
    name: 'sheet_set_edit',
    hasUnread: true,
    tab: AppTab.home,
    screen: _home,
    workout: _liveWorkout,
    setUp: (tester) async {
      await tester.tap(find.bySemanticsLabel(RegExp('Set 2 options')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit set'));
    },
  );

  screenGolden(
    'set menu sheet',
    name: 'sheet_set_menu',
    hasUnread: true,
    tab: AppTab.home,
    screen: _home,
    workout: _liveWorkout,
    setUp: (tester) =>
        tester.tap(find.bySemanticsLabel(RegExp('Set 2 options'))),
  );

  // ── End workout (fit-epic.7) ───────────────────────────────────────────
  // The Place part needs a place search, which the fake stands in for.
  screenGolden(
    'end workout sheet, empty',
    name: 'sheet_end_workout',
    hasUnread: true,
    tab: AppTab.home,
    screen: _home,
    placeSearch: true,
    workout: () => _liveWorkout(activeExercise: false),
    setUp: (tester) => tester.tap(find.text('End workout')),
  );

  screenGolden(
    'end workout sheet with the place search open',
    name: 'sheet_end_workout_search',
    hasUnread: true,
    tab: AppTab.home,
    screen: _home,
    placeSearch: true,
    workout: () => _liveWorkout(activeExercise: false),
    setUp: (tester) async {
      await tester.tap(find.text('End workout'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search for a location'));
    },
  );

  screenGolden(
    'end workout sheet, filled in',
    name: 'sheet_end_workout_filled',
    hasUnread: true,
    tab: AppTab.home,
    screen: _home,
    placeSearch: true,
    workout: () => _liveWorkout(activeExercise: false),
    setUp: (tester) async {
      await tester.tap(find.text('End workout'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Push day');
      await tester.tap(find.text('Search for a location'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('PureGym Manchester Piccadilly'));
    },
  );

  // Half-way through a hold: the band has filled part of the button and the
  // label is counting down. There is no reference screenshot for this state.
  screenGolden(
    'end workout sheet while holding to discard',
    name: 'sheet_end_workout_holding',
    hasUnread: true,
    tab: AppTab.home,
    screen: _home,
    placeSearch: true,
    settle: false,
    workout: () => _liveWorkout(activeExercise: false),
    setUp: (tester) async {
      await tester.tap(find.text('End workout'));
      await tester.pumpAndSettle();
      await tester.startGesture(
        tester.getCenter(find.byType(HoldToDiscardButton)),
      );
      await tester.pump();
      // Let the button fade to full opacity before the frame is taken.
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 1300));
    },
  );

  // ── Summary (fit-epic.9) ───────────────────────────────────────────────
  goldenTest(
    'workout summary',
    name: 'summary',
    builder: (context) => WorkoutSummaryScreen(workout: demoHistory().first),
  );

  // ── SnackBar ───────────────────────────────────────────────────────────
  Future<void> showSnackBar(WidgetTester tester) async {
    ScaffoldMessenger.of(tester.element(find.byType(Scaffold).last))
        .showSnackBar(const SnackBar(content: Text(workoutNotSavedMessage)));
  }

  screenGolden(
    'a message on Home, above the floating actions',
    name: 'snackbar_home',
    hasUnread: true,
    tab: AppTab.home,
    screen: _home,
    setUp: showSnackBar,
  );

  screenGolden(
    'a message on the Tracker, above the tab bar',
    name: 'snackbar_tracker',
    hasUnread: true,
    tab: AppTab.tracker,
    screen: _tracker,
    setUp: showSnackBar,
  );

  // ── Not synced (fit-35g.5) ─────────────────────────────────────────────
  goldenTest(
    'workout summary for a workout not synced yet',
    name: 'summary_not_synced',
    builder: (context) =>
        WorkoutSummaryScreen(workout: notSynced(demoHistory().first)),
  );

  screenGolden(
    'home with a workout waiting to sync',
    name: 'home_not_synced',
    hasUnread: true,
    tab: AppTab.home,
    screen: _home,
    firstNotSynced: true,
  );

  screenGolden(
    'previous tab with a workout not synced yet',
    name: 'home_previous_not_synced',
    hasUnread: true,
    tab: AppTab.home,
    screen: _home,
    previousTab: true,
    firstNotSynced: true,
  );

  screenGolden(
    'tracker with a workout not synced yet',
    name: 'tracker_not_synced',
    hasUnread: true,
    tab: AppTab.tracker,
    screen: _tracker,
    firstNotSynced: true,
  );

  detailGolden(
    'manual workout detail for one not synced yet',
    name: 'manual_detail_not_synced',
    tab: AppTab.tracker,
    firstManualNotSynced: true,
    screen: () => ManualWorkoutDetailScreen(
      workoutId: demoManualWorkouts().first.id,
      onClose: () {},
    ),
  );

  detailGolden(
    'workout detail for a workout not synced yet',
    name: 'detail_not_synced',
    tab: AppTab.home,
    firstNotSynced: true,
    screen: () =>
        WorkoutDetailScreen(workoutId: demoHistory().first.id, onClose: () {}),
  );

  // ── Log workout (fit-epic.12) ──────────────────────────────────────────
  screenGolden(
    'log workout sheet',
    name: 'sheet_log_workout',
    hasUnread: true,
    tab: AppTab.tracker,
    screen: _tracker,
    placeSearch: true,
    setUp: (tester) => tester.tap(find.text('Log workout')),
  );

  // ── Workout detail (fit-epic.13) ───────────────────────────────────────
  detailGolden(
    'recorded workout detail',
    name: 'detail',
    tab: AppTab.home,
    screen: () => WorkoutDetailScreen(workoutId: testId(1), onClose: () {}),
  );

  detailGolden(
    'manual workout detail',
    name: 'manual_detail',
    tab: AppTab.tracker,
    screen: () =>
        ManualWorkoutDetailScreen(workoutId: testId(1), onClose: () {}),
  );

  detailGolden(
    'edit workout sheet',
    name: 'sheet_edit_workout',
    tab: AppTab.home,
    screen: () => WorkoutDetailScreen(workoutId: testId(1), onClose: () {}),
    setUp: (tester) => tester.tap(find.text('Edit')),
  );

  detailGolden(
    'delete workout sheet',
    name: 'sheet_delete_workout',
    tab: AppTab.home,
    screen: () => WorkoutDetailScreen(workoutId: testId(1), onClose: () {}),
    setUp: (tester) async {
      await tester.scrollUntilVisible(find.text('Delete workout'), 200);
      await tester.tap(find.text('Delete workout'));
    },
  );

  // ── Home, Previous tab (fit-epic.10) ───────────────────────────────────
  screenGolden(
    'previous tab at rest',
    name: 'home_previous',
    hasUnread: true,
    tab: AppTab.home,
    screen: _home,
    previousTab: true,
    workout: () => FakeWorkoutNotifier(startedAt: demoNow),
  );

  screenGolden(
    'previous tab scrolled, with the headers stuck and filled',
    name: 'home_previous_scrolled',
    hasUnread: true,
    tab: AppTab.home,
    screen: _home,
    previousTab: true,
    workout: () => FakeWorkoutNotifier(startedAt: demoNow),
    setUp: (tester) =>
        tester.drag(find.byType(CustomScrollView), const Offset(0, -900)),
  );

  screenGolden(
    'previous tab with no history',
    name: 'home_previous_empty',
    hasUnread: true,
    tab: AppTab.home,
    screen: _home,
    previousTab: true,
    emptyHistory: true,
  );

  // ── Tracker (fit-epic.11) ──────────────────────────────────────────────
  screenGolden(
    'tracker on today, with a recorded workout',
    name: 'tracker',
    hasUnread: true,
    tab: AppTab.tracker,
    screen: _tracker,
  );

  screenGolden(
    'tracker on a day with manual entries',
    name: 'tracker_manual_day',
    hasUnread: true,
    tab: AppTab.tracker,
    screen: _tracker,
    setUp: (tester) => _tapDay(tester, DateTime(2026, 10, 4)),
  );

  screenGolden(
    'tracker on a day with nothing logged',
    name: 'tracker_empty_day',
    hasUnread: true,
    tab: AppTab.tracker,
    screen: _tracker,
    setUp: (tester) => _tapDay(tester, DateTime(2026, 10, 1)),
  );

  screenGolden(
    'tracker with a workout in progress today',
    name: 'tracker_live',
    hasUnread: true,
    tab: AppTab.tracker,
    screen: _tracker,
    workout: _liveWorkout,
  );

  // ── Notifications (fit-epic.14) ────────────────────────────────────────
  screenGolden(
    'notifications with one unread',
    name: 'notifications_unread',
    tab: AppTab.notifications,
    screen: () => const NotificationsScreen(),
    notifications: _notifications,
  );

  screenGolden(
    'notifications all read',
    name: 'notifications_read',
    tab: AppTab.notifications,
    screen: () => const NotificationsScreen(),
    notifications: [for (final n in _notifications) n.asRead()],
  );

  screenGolden(
    'notifications empty, as the app ships',
    name: 'notifications_empty',
    tab: AppTab.notifications,
    screen: () => const NotificationsScreen(),
  );

  // ── Profile (fit-epic.15) ──────────────────────────────────────────────
  screenGolden(
    'profile',
    name: 'profile',
    hasUnread: true,
    tab: AppTab.profile,
    screen: () => const ProfileScreen(),
  );

  screenGolden(
    'delete account sheet',
    name: 'sheet_delete_account',
    hasUnread: true,
    tab: AppTab.profile,
    screen: () => const ProfileScreen(),
    setUp: (tester) => tester.tap(find.text('Delete account')),
  );

  // ── Welcome (fit-epic.16) ──────────────────────────────────────────────
  // Rendered as on iOS, where both sign-in buttons show.
  goldenTest(
    'welcome',
    name: 'welcome',
    overrides: [
      userAuthenticationProvider.overrideWith(
        () => FakeAuthNotifier(null, AuthStatus.signedOut),
      ),
    ],
    builder: (context) => Theme(
      data: Theme.of(context).copyWith(platform: TargetPlatform.iOS),
      child: const WelcomeScreen(),
    ),
  );

  // The hidden database menu, opened with five taps on the logo.
  goldenTest(
    'database menu',
    name: 'sheet_database',
    overrides: [
      userAuthenticationProvider.overrideWith(
        () => FakeAuthNotifier(null, AuthStatus.signedOut),
      ),
    ],
    builder: (context) => Theme(
      data: Theme.of(context).copyWith(platform: TargetPlatform.iOS),
      child: const WelcomeScreen(),
    ),
    setUp: (tester) async {
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.image(const AssetImage('assets/icon/icon.png')));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await _settle(tester);
    },
  );

  // Welcome while the dev database is in use.
  goldenTest(
    'welcome on dev',
    name: 'welcome_dev',
    overrides: [
      userAuthenticationProvider.overrideWith(
        () => FakeAuthNotifier(null, AuthStatus.signedOut),
      ),
      startupBackendProvider.overrideWithValue(Backend.dev),
    ],
    builder: (context) => Theme(
      data: Theme.of(context).copyWith(platform: TargetPlatform.iOS),
      child: const WelcomeScreen(),
    ),
  );

  emailSheetGolden(
    'email sign-in sheet',
    name: 'sheet_email_sign_in',
    setUp: (tester) async {
      await _enter(tester, 'EMAIL', 'lee@example.com');
      await _enter(tester, 'PASSWORD', 'correct horse');
    },
  );

  emailSheetGolden(
    'email sign-in sheet with wrong details',
    name: 'sheet_email_sign_in_error',
    results: {'signInWithEmail': EmailAuthResult.invalidCredentials},
    setUp: (tester) async {
      await _enter(tester, 'EMAIL', 'lee@example.com');
      await _enter(tester, 'PASSWORD', 'wrong password');
      await _tap(tester, find.widgetWithText(AppButton, 'Sign in'));
    },
  );

  emailSheetGolden(
    'create account sheet',
    name: 'sheet_email_create_account',
    setUp: (tester) async {
      await _tap(tester, find.text('Create an account'));
      await _enter(tester, 'FIRST NAME', 'Lee');
      await _enter(tester, 'EMAIL', 'lee@example.com');
      await _enter(tester, 'PASSWORD', 'correct horse');
    },
  );

  emailSheetGolden(
    'email code sheet',
    name: 'sheet_email_code',
    setUp: (tester) async {
      await _tap(tester, find.text('Create an account'));
      await _enter(tester, 'EMAIL', 'lee@example.com');
      await _enter(tester, 'PASSWORD', 'correct horse');
      await _tap(tester, find.widgetWithText(AppButton, 'Create account'));
      await _enter(tester, 'CODE', '1234');
    },
  );

  emailSheetGolden(
    'forgotten password sheet',
    name: 'sheet_email_reset_request',
    allowPasswordReset: true,
    setUp: (tester) async {
      await _enter(tester, 'EMAIL', 'lee@example.com');
      await _tap(tester, find.text('Forgot password?'));
    },
  );

  emailSheetGolden(
    'new password sheet',
    name: 'sheet_email_reset_password',
    allowPasswordReset: true,
    setUp: (tester) async {
      await _enter(tester, 'EMAIL', 'lee@example.com');
      await _tap(tester, find.text('Forgot password?'));
      await _tap(tester, find.widgetWithText(AppButton, 'Send code'));
      await _enter(tester, 'CODE', '123456');
      await _enter(tester, 'NEW PASSWORD', 'correct horse');
    },
  );
}

/// The email sheet open over Welcome, as on iOS. [results] sets what the
/// fake notifier reports; [setUp] fills it in after it opens. With
/// [allowPasswordReset] the sheet offers "Forgot password?", which the app
/// does not yet.
void emailSheetGolden(
  String description, {
  required String name,
  Map<String, EmailAuthResult> results = const {},
  bool allowPasswordReset = false,
  required Future<void> Function(WidgetTester tester) setUp,
}) {
  goldenTest(
    description,
    name: name,
    overrides: [
      userAuthenticationProvider.overrideWith(
        () => FakeAuthNotifier(null, AuthStatus.signedOut)
          ..emailResults.addAll(results),
      ),
    ],
    builder: (context) => Theme(
      data: Theme.of(context).copyWith(platform: TargetPlatform.iOS),
      child: const WelcomeScreen(),
    ),
    setUp: (tester) async {
      if (allowPasswordReset) {
        unawaited(showEmailAuthSheet(
          context: tester.element(find.byType(WelcomeScreen)),
          onOpenPrivacyPolicy: () {},
          allowPasswordReset: true,
        ));
        await _settle(tester);
      } else {
        await _tap(tester, find.text('Sign in with email'));
      }
      await setUp(tester);
      // Hides the cursor, so the image does not depend on its blink.
      FocusManager.instance.primaryFocus?.unfocus();
      await _settle(tester);
    },
  );
}

/// Lets the sheet animate without running down the resend countdown.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await _settle(tester);
}

Future<void> _enter(WidgetTester tester, String label, String text) async {
  final field = find.descendant(
    of: find
        .ancestor(of: find.text(label), matching: find.byType(Column))
        .first,
    matching: find.byType(TextField),
  );
  await tester.enterText(field, text);
  await tester.pump();
}
