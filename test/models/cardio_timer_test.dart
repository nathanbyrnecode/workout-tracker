import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker_app/models/cardio_timer.dart';
import 'package:gym_tracker_app/util/number_format.dart';

void main() {
  final t0 = DateTime(2026, 11, 21, 9);
  DateTime at(int seconds) => t0.add(Duration(seconds: seconds));

  test('a new timer has not started and shows no time', () {
    const timer = CardioTimer();
    expect(timer.status, CardioStatus.notStarted);
    expect(timer.activeTime(at(100)), Duration.zero);
    expect(
        timer.lapTimes(at(100)).map((lap) => lap.inSeconds).toList(), isEmpty);
  });

  test('start opens lap 1 and times it from the clock', () {
    final timer = const CardioTimer().start(at(0));
    expect(timer.status, CardioStatus.running);
    expect(timer.lapTimes(at(612)).map((lap) => lap.inSeconds).toList(), [612]);
    expect(timer.activeTime(at(612)), const Duration(minutes: 10, seconds: 12));
  });

  test('pause stops timing and measures the pause', () {
    final timer = const CardioTimer().start(at(0)).pause(at(60));
    expect(timer.status, CardioStatus.paused);
    expect(timer.activeTime(at(500)), const Duration(seconds: 60));
    expect(timer.pausedFor(at(102)), const Duration(seconds: 42));
  });

  test('resume carries on the same lap, leaving the pause out', () {
    final timer =
        const CardioTimer().start(at(0)).pause(at(60)).resume(at(100));
    expect(timer.status, CardioStatus.running);
    expect(timer.lapTimes(at(130)).map((lap) => lap.inSeconds).toList(), [90]);
    expect(timer.pausedFor(at(130)), Duration.zero);
  });

  test('new lap while running closes the lap and keeps timing', () {
    final timer = const CardioTimer().start(at(0)).newLap(at(612));
    expect(timer.status, CardioStatus.running);
    expect(timer.lapTimes(at(707)).map((lap) => lap.inSeconds).toList(),
        [612, 95]);
    expect(timer.activeTime(at(707)), const Duration(seconds: 707));
  });

  test('new lap while paused closes the lap and resumes', () {
    final timer =
        const CardioTimer().start(at(0)).pause(at(612)).newLap(at(700));
    expect(timer.status, CardioStatus.running);
    expect(timer.lapTimes(at(730)).map((lap) => lap.inSeconds).toList(),
        [612, 30]);
  });

  test('a double tap on new lap does not leave an empty lap', () {
    final first = const CardioTimer().start(at(0)).newLap(at(60));
    final second = first.newLap(at(60).add(const Duration(milliseconds: 200)));
    expect(second.laps, hasLength(2));
    expect(identical(first, second), isTrue);
  });

  test('new lap on a paused lap with no time just resumes', () {
    final timer = const CardioTimer()
        .start(at(0))
        .pause(at(0).add(const Duration(milliseconds: 300)))
        .newLap(at(5));
    expect(timer.status, CardioStatus.running);
    expect(timer.laps, hasLength(1));
  });

  test('sub-second time carries across a pause', () {
    final timer = const CardioTimer()
        .start(at(0))
        .pause(at(0).add(const Duration(milliseconds: 600)))
        .resume(at(10));
    expect(
      timer
          .lapTimes(at(10).add(const Duration(milliseconds: 500)))
          .map((lap) => lap.inSeconds)
          .toList(),
      [1],
    );
  });

  test('the total is the sum of the precise laps', () {
    final timer = const CardioTimer()
        .start(at(0))
        .newLap(at(1).add(const Duration(milliseconds: 700)));
    final now = at(3).add(const Duration(milliseconds: 400));
    expect(timer.lapTimes(now), const [
      Duration(milliseconds: 1700),
      Duration(milliseconds: 1700),
    ]);
    expect(timer.activeTime(now), const Duration(milliseconds: 3400));
  });

  test('laps and the total keep the H frames to the hundredth', () {
    // 612.48 s, then 95.31 s into lap 2: the total is their exact sum.
    final timer = const CardioTimer()
        .start(at(0))
        .newLap(at(0).add(const Duration(milliseconds: 612480)));
    final now = at(0).add(const Duration(milliseconds: 707790));
    expect(timer.lapTimes(now), const [
      Duration(milliseconds: 612480),
      Duration(milliseconds: 95310),
    ]);
    expect(timer.activeTime(now), const Duration(milliseconds: 707790));
    expect(formatLapTime(timer.activeTime(now)), '11:47.79');

    final done = timer.finish(at(0).add(const Duration(milliseconds: 1152550)));
    expect(done.lapTimes(at(9999)), const [
      Duration(milliseconds: 612480),
      Duration(milliseconds: 540070),
    ]);
    expect(formatLapTime(done.activeTime(at(9999))), '19:12.55');
  });

  test('a total of truncated laps may be a hundredth over their shown sum', () {
    const timer = CardioTimer(laps: [
      Duration(milliseconds: 1005),
      Duration(milliseconds: 1005),
    ]);
    // Shown: 00:01.00 + 00:01.00, total 00:02.01.
    expect(formatLapTime(timer.laps.first), '00:01.00');
    expect(formatLapTime(timer.activeTime(at(0))), '00:02.01');
  });

  test('a clock moved backwards never gives negative time', () {
    final timer = const CardioTimer().start(at(100));
    expect(timer.activeTime(at(50)), Duration.zero);
    expect(const CardioTimer().start(at(0)).pause(at(10)).pausedFor(at(5)),
        Duration.zero);
  });

  test('actions that do not apply change nothing', () {
    const fresh = CardioTimer();
    expect(identical(fresh.pause(at(1)), fresh), isTrue);
    expect(identical(fresh.resume(at(1)), fresh), isTrue);
    expect(identical(fresh.newLap(at(1)), fresh), isTrue);

    final running = fresh.start(at(0));
    expect(identical(running.start(at(1)), running), isTrue);
    expect(identical(running.resume(at(1)), running), isTrue);

    final paused = running.pause(at(5));
    expect(identical(paused.pause(at(6)), paused), isTrue);
    expect(identical(paused.start(at(6)), paused), isTrue);
  });

  group('finishing', () {
    test('keeps each lap to the millisecond and stops the clock', () {
      final timer = const CardioTimer()
          .start(at(0))
          .newLap(at(612))
          .finish(at(1152).add(const Duration(milliseconds: 900)));
      expect(timer.runningSince, isNull);
      expect(timer.lapTimes(at(9999)), const [
        Duration(seconds: 612),
        Duration(seconds: 540, milliseconds: 900),
      ]);
      expect(
        timer.activeTime(at(9999)),
        const Duration(seconds: 1152, milliseconds: 900),
      );
    });

    test('with no time leaves no laps', () {
      expect(const CardioTimer().finish(at(5)).laps, isEmpty);
      expect(
        const CardioTimer()
            .start(at(0))
            .finish(at(0).add(const Duration(milliseconds: 500)))
            .laps,
        isEmpty,
      );
    });

    test('drops a last lap with no time', () {
      final timer = const CardioTimer()
          .start(at(0))
          .newLap(at(60))
          .finish(at(60).add(const Duration(milliseconds: 300)));
      expect(
          timer.lapTimes(at(100)).map((lap) => lap.inSeconds).toList(), [60]);
    });

    test('an abandoned timer does not count the open stretch', () {
      final timer =
          const CardioTimer().start(at(0)).newLap(at(600)).newLap(at(900));
      expect(
          timer.abandoned
              .lapTimes(at(99999))
              .map((lap) => lap.inSeconds)
              .toList(),
          [600, 300]);
    });

    test('an abandoned timer on its first stretch has no time', () {
      expect(const CardioTimer().start(at(0)).abandoned.laps, isEmpty);
    });

    test('an abandoned paused timer keeps what it had', () {
      final timer = const CardioTimer().start(at(0)).pause(at(600));
      expect(
          timer.abandoned
              .lapTimes(at(99999))
              .map((lap) => lap.inSeconds)
              .toList(),
          [600]);
    });
  });
}
