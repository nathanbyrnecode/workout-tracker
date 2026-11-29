import 'package:flutter/material.dart';
import 'package:gym_tracker_app/theme/app_tokens.dart';
import 'package:gym_tracker_app/widgets/app_background.dart';

/// The iOS back swipe for a screen shown in place of another rather than
/// pushed with `Navigator`, such as the workout detail screens.
///
/// A drag that starts at the left edge slides [child] to the right. Let go
/// past halfway, or with a flick, and it slides off and [onBack] runs;
/// otherwise it springs back. [onDragging] reports when the screen starts and
/// stops moving, so the caller can show the screen underneath.
///
/// Only on iOS. Android's own back gesture already closes these screens
/// through `PopScope`, and it owns the screen edges.
class EdgeSwipeBack extends StatefulWidget {
  const EdgeSwipeBack({
    super.key,
    required this.onBack,
    required this.child,
    this.onDragging,
  });

  final VoidCallback onBack;
  final ValueChanged<bool>? onDragging;
  final Widget child;

  /// Width of the strip along the left edge where the swipe can start, as on
  /// a pushed Cupertino page.
  static const edgeWidth = 20.0;

  @override
  State<EdgeSwipeBack> createState() => _EdgeSwipeBackState();
}

class _EdgeSwipeBackState extends State<EdgeSwipeBack>
    with SingleTickerProviderStateMixin {
  /// 0 with the screen in place, 1 with it off the right edge.
  late final _progress = AnimationController(
    vsync: this,
    duration: _settleDuration,
  );

  /// How long the screen takes to slide off, or back, after the finger lifts.
  static const _settleDuration = Duration(milliseconds: 300);

  /// A flick faster than this, in screen widths a second, finishes the swipe
  /// whatever the distance. The same figure as a pushed Cupertino page.
  static const _flingVelocity = 1.0;

  bool _dragging = false;

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  void _setDragging(bool dragging) {
    if (_dragging == dragging) return;
    setState(() => _dragging = dragging);
    widget.onDragging?.call(dragging);
  }

  void _start(DragStartDetails details) {
    _progress.stop();
    _setDragging(true);
  }

  void _update(DragUpdateDetails details, double width) {
    _progress.value += (details.primaryDelta ?? 0) / width;
  }

  Future<void> _end(DragEndDetails details, double width) async {
    final velocity = (details.primaryVelocity ?? 0) / width;
    final close =
        velocity.abs() >= _flingVelocity ? velocity > 0 : _progress.value > 0.5;
    if (close) {
      await _progress.animateTo(1, curve: Curves.easeOut);
      if (mounted) widget.onBack();
    } else {
      await _progress.animateBack(0, curve: Curves.easeOut);
      if (mounted) _setDragging(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (Theme.of(context).platform != TargetPlatform.iOS) {
      return widget.child;
    }
    final t = context.tokens;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return Stack(
          fit: StackFit.expand,
          children: [
            AnimatedBuilder(
              animation: _progress,
              child: widget.child,
              builder: (context, child) {
                final value = _progress.value;
                // At rest the shell's background shows through, so the
                // screen looks exactly as it does without the swipe. Once it
                // moves it needs its own background and an edge shadow, or
                // the screen underneath would show through it.
                final moving = value > 0 || _dragging;
                // The same widgets whether moving or not, so [child] keeps
                // its state, such as the scroll position, through the swipe.
                return Transform.translate(
                  offset: Offset(value * width, 0),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      boxShadow: moving ? t.edgeSwipeShadow : null,
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Visibility(
                          visible: moving,
                          child: const AppBackground(),
                        ),
                        child!,
                      ],
                    ),
                  ),
                );
              },
            ),
            PositionedDirectional(
              start: 0,
              width:
                  EdgeSwipeBack.edgeWidth + MediaQuery.paddingOf(context).left,
              top: 0,
              bottom: 0,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragStart: _start,
                onHorizontalDragUpdate: (details) => _update(details, width),
                onHorizontalDragEnd: (details) => _end(details, width),
                onHorizontalDragCancel: () => _end(
                  DragEndDetails(primaryVelocity: 0),
                  width,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
