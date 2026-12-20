import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker_app/data/backend.dart';
import 'package:gym_tracker_app/screens/welcome/welcome_screen.dart';
import 'package:gym_tracker_app/state/backend_state.dart';
import 'package:gym_tracker_app/state/clock_provider.dart';
import 'package:gym_tracker_app/state/user_authentication_state.dart';

import '../../helpers/backend.dart';
import '../../helpers/fakes.dart';
import '../../helpers/pump.dart';

Future<FakeAuthNotifier> pumpWelcome(
  WidgetTester tester, {
  Backend startup = Backend.live,
  BackendStorage? storage,
  FakeBackendConnector? connector,
  DateTime Function()? clock,
}) async {
  final auth = FakeAuthNotifier(null, AuthStatus.signedOut);
  await pumpApp(
    tester,
    const WelcomeScreen(),
    overrides: [
      userAuthenticationProvider.overrideWith(() => auth),
      startupBackendProvider.overrideWithValue(startup),
      backendStorageProvider
          .overrideWithValue(storage ?? MemoryBackendStorage()),
      backendConnectorProvider
          .overrideWithValue((connector ?? FakeBackendConnector()).call),
      if (clock != null) clockProvider.overrideWithValue(clock),
    ],
  );
  return auth;
}

final _logo = find.image(const AssetImage('assets/icon/icon.png'));

Future<void> tapLogo(WidgetTester tester, int times) async {
  for (var i = 0; i < times; i++) {
    await tester.tap(_logo);
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('on iOS both sign-in buttons call the existing sign-in methods',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final auth = await pumpWelcome(tester);

    expect(find.text('WELCOME'), findsOneWidget);
    expect(find.text('Track your workouts. Crush your goals.'), findsOneWidget);
    expect(find.text('Privacy Policy'), findsOneWidget);

    await tester.tap(find.text('Sign in with Apple'));
    await tester.pumpAndSettle();
    expect(auth.spy.appleSignIns, 1);
    expect(auth.spy.googleSignIns, 0);

    await tester.tap(find.text('Sign in with Google'));
    await tester.pumpAndSettle();
    expect(auth.spy.googleSignIns, 1);
    expect(auth.spy.appleSignIns, 1);

    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('on Android only Google sign-in is offered', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final auth = await pumpWelcome(tester);

    expect(find.text('Sign in with Apple'), findsNothing);
    await tester.tap(find.text('Sign in with Google'));
    await tester.pumpAndSettle();
    expect(auth.spy.googleSignIns, 1);

    debugDefaultTargetPlatformOverride = null;
  });

  group('database menu', () {
    testWidgets('opens after five quick taps on the logo, not four',
        (tester) async {
      await pumpWelcome(tester);

      await tapLogo(tester, 4);
      expect(find.text('Database'), findsNothing);

      await tapLogo(tester, 1);
      expect(find.text('Database'), findsOneWidget);
      expect(find.text('Live'), findsOneWidget);
      expect(find.text('Dev'), findsOneWidget);
    });

    testWidgets('taps spread over more than three seconds do not open it',
        (tester) async {
      var now = DateTime(2026, 12, 20, 9);
      await pumpWelcome(tester, clock: () => now);

      // Five taps 0.8 s apart span 3.2 s, so the first falls out of the
      // window before the fifth.
      for (var i = 0; i < 5; i++) {
        await tester.tap(_logo);
        await tester.pump();
        now = now.add(const Duration(milliseconds: 800));
      }
      await tester.pumpAndSettle();
      expect(find.text('Database'), findsNothing);

      // Later, five quick taps still open it.
      now = now.add(const Duration(seconds: 10));
      await tapLogo(tester, 5);
      expect(find.text('Database'), findsOneWidget);
    });

    testWidgets('live is ticked by default and shows no label', (tester) async {
      await pumpWelcome(tester);
      expect(find.textContaining('DATABASE'), findsNothing);

      await tapLogo(tester, 5);
      final liveRow = find.ancestor(
        of: find.text('Live'),
        matching: find.byType(InkWell),
      );
      expect(
        find.descendant(of: liveRow, matching: find.byType(Icon)),
        findsOneWidget,
      );
      final devRow = find.ancestor(
        of: find.text('Dev'),
        matching: find.byType(InkWell),
      );
      expect(
        find.descendant(of: devRow, matching: find.byType(Icon)),
        findsNothing,
      );
    });

    testWidgets('choosing dev switches, saves and labels the screen',
        (tester) async {
      final storage = MemoryBackendStorage();
      final connector = FakeBackendConnector();
      await pumpWelcome(tester, storage: storage, connector: connector);

      await tapLogo(tester, 5);
      await tester.tap(find.text('Dev'));
      await tester.pumpAndSettle();

      expect(connector.connected, [Backend.dev]);
      expect(storage.value, 'dev');
      expect(find.text('Database'), findsNothing);
      expect(find.text('DEV DATABASE'), findsOneWidget);
      expect(find.text('Now using the dev database.'), findsOneWidget);
    });

    testWidgets('choosing live again switches back', (tester) async {
      final connector = FakeBackendConnector();
      await pumpWelcome(
        tester,
        startup: Backend.dev,
        connector: connector,
      );
      expect(find.text('DEV DATABASE'), findsOneWidget);

      await tapLogo(tester, 5);
      await tester.tap(find.text('Live'));
      await tester.pumpAndSettle();

      expect(connector.connected, [Backend.live]);
      expect(find.textContaining('DATABASE'), findsNothing);
    });

    testWidgets('choosing the one in use, or dismissing, changes nothing',
        (tester) async {
      final connector = FakeBackendConnector();
      await pumpWelcome(tester, connector: connector);

      await tapLogo(tester, 5);
      await tester.tap(find.text('Live'));
      await tester.pumpAndSettle();
      await tapLogo(tester, 5);
      await tester.tapAt(const Offset(195, 40));
      await tester.pumpAndSettle();

      expect(find.text('Database'), findsNothing);
      expect(connector.connected, isEmpty);
    });

    testWidgets('a failed switch stays on live and says so', (tester) async {
      final storage = MemoryBackendStorage();
      final connector = FakeBackendConnector()..fail = true;
      await pumpWelcome(tester, storage: storage, connector: connector);

      await tapLogo(tester, 5);
      await tester.tap(find.text('Dev'));
      await tester.pumpAndSettle();

      expect(
          find.text('Could not switch to the dev database.'), findsOneWidget);
      expect(find.textContaining('DEV DATABASE'), findsNothing);
      expect(storage.writes, 0);
      expect(find.text('Sign in with Google'), findsOneWidget);
    });
  });
}
