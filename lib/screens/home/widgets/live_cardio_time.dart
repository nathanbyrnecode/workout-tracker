import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker_app/models/cardio_timer.dart';
import 'package:gym_tracker_app/state/clock_provider.dart';
import 'package:gym_tracker_app/util/number_format.dart';

/// A cardio time to the hundredth (`10:12.48`), read from [timer] with
/// [measure]. While the timer runs, a [Ticker] redraws this text, and only
/// this text, on every frame in which the shown value changes. Paused or not
/// started, the value is frozen and nothing ticks.
///
/// The value is always worked out from the clock, never counted, so it is
/// right after the app has been in the background.
class LiveCardioTime extends ConsumerStatefulWidget {
  const LiveCardioTime({
    super.key,
    required this.timer,
    required this.measure,
    required this.style,
  });

  final CardioTimer timer;
  final Duration Function(CardioTimer timer, DateTime now) measure;
  final TextStyle style;

  @override
  ConsumerState<LiveCardioTime> createState() => _LiveCardioTimeState();
}

class _LiveCardioTimeState extends ConsumerState<LiveCardioTime>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((_) => _update());
  late String _text = _format();

  @override
  void initState() {
    super.initState();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant LiveCardioTime oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTicker();
    _update();
  }

  void _syncTicker() {
    final running = widget.timer.status == CardioStatus.running;
    if (running && !_ticker.isActive) {
      _ticker.start();
    } else if (!running && _ticker.isActive) {
      _ticker.stop();
    }
  }

  String _format() =>
      formatLapTime(widget.measure(widget.timer, ref.read(clockProvider)()));

  void _update() {
    final text = _format();
    if (text != _text) {
      setState(() => _text = text);
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(
        _text,
        maxLines: 1,
        softWrap: false,
        style: widget.style,
      );
}
