import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker_app/data/backend.dart';

void main() {
  group('switchConnection', () {
    late List<String> calls;
    Set<Backend> failing = {};

    Future<Backend> run({required Backend to, Backend? from}) =>
        switchConnection(
          to: to,
          from: from,
          close: () async => calls.add('close'),
          open: (backend) async {
            calls.add('open ${backend.name}');
            if (failing.contains(backend)) {
              throw StateError('cannot reach ${backend.name}');
            }
          },
        );

    setUp(() {
      calls = [];
      failing = {};
    });

    test('the first connection only opens', () async {
      expect(await run(to: Backend.live), Backend.live);
      expect(calls, ['open live']);
    });

    test('a switch closes the old connection, then opens the new one',
        () async {
      expect(await run(to: Backend.dev, from: Backend.live), Backend.dev);
      expect(calls, ['close', 'open dev']);
    });

    test('if the new one fails, the old one is opened again', () async {
      failing = {Backend.dev};
      await expectLater(
        run(to: Backend.dev, from: Backend.live),
        throwsA(isA<StateError>()
            .having((e) => e.message, 'message', 'cannot reach dev')),
      );
      expect(calls, ['close', 'open dev', 'open live']);
    });

    test('if both fail, the first error is passed on', () async {
      failing = {Backend.dev, Backend.live};
      await expectLater(
        run(to: Backend.dev, from: Backend.live),
        throwsA(isA<StateError>()
            .having((e) => e.message, 'message', 'cannot reach dev')),
      );
    });

    test('a failed first connection has nothing to go back to', () async {
      failing = {Backend.live};
      await expectLater(run(to: Backend.live), throwsStateError);
      expect(calls, ['open live']);
    });
  });
}
