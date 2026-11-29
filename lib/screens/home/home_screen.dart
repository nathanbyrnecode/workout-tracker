import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker_app/data/workout_stats.dart';
import 'package:gym_tracker_app/models/workout.dart';
import 'package:gym_tracker_app/screens/home/widgets/home_header.dart';
import 'package:gym_tracker_app/screens/home/widgets/home_screen/current_workout_area.dart';
import 'package:gym_tracker_app/screens/home/widgets/home_screen/previous_workouts_area.dart';
import 'package:gym_tracker_app/screens/home/widgets/home_toggle.dart';
import 'package:gym_tracker_app/screens/home/widgets/workout_block.dart';
import 'package:gym_tracker_app/state/clock_provider.dart';
import 'package:gym_tracker_app/state/current_tab_state.dart';
import 'package:gym_tracker_app/state/current_workout_state.dart';
import 'package:gym_tracker_app/state/user_authentication_state.dart';
import 'package:gym_tracker_app/theme/app_tokens.dart';
import 'package:gym_tracker_app/screens/home/widgets/sync_status_row.dart';

/// Home: header, workout block, the Current / Previous toggle and the tab it
/// selects, all in one scrolling page. The floating actions belong to the
/// shell; see `MainBottomNavigation`.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({
    super.key,
    required this.onOpenNotifications,
    required this.onOpenWorkout,
    this.hasUnread = false,
  });

  final VoidCallback onOpenNotifications;
  final ValueChanged<Workout> onOpenWorkout;
  final bool hasUnread;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _scroll = ScrollController();
  final _topKey = GlobalKey();

  /// How far the current horizontal drag has moved, to tell a swipe from a
  /// nudge.
  double _swipeDistance = 0;

  /// The view a swipe in progress would switch to, shown on the toggle while
  /// the finger is still down so the swipe has visible feedback. Null when
  /// the swipe has not gone far enough, or has come back.
  TabItem? _swipeTarget;

  /// A horizontal drag at least this long, or this fast, switches between
  /// Current and Previous.
  static const _swipeMinDistance = 60.0;
  static const _swipeMinVelocity = 400.0;

  /// True once the history list has scrolled up to the status bar, which is
  /// when the status bar gets the same blurred fill as the headers under it.
  bool _headersStuck = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_updateStuck);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _updateStuck() {
    final top = _topKey.currentContext?.findRenderObject() as RenderBox?;
    if (top == null || !_scroll.hasClients) {
      return;
    }
    final stuck =
        _scroll.offset >= top.size.height + PreviousWorkoutsArea.topPadding;
    if (stuck != _headersStuck) {
      setState(() => _headersStuck = stuck);
    }
  }

  /// The view a horizontal drag points at: left for Previous, right for
  /// Current, as the toggle lays them out. Null if it points at the view
  /// already shown.
  TabItem? _targetFor(TabItem? towards) =>
      towards == ref.read(currentTabProvider).currentTab ? null : towards;

  void _startSwipe(DragStartDetails details) {
    _swipeDistance = 0;
    _setSwipeTarget(null);
  }

  /// Moves the toggle's bubble across once the drag is long enough, and back
  /// if it returns, before anything below it changes.
  void _updateSwipe(DragUpdateDetails details) {
    _swipeDistance += details.primaryDelta ?? 0;
    _setSwipeTarget(_targetFor(switch (_swipeDistance) {
      < -_swipeMinDistance => TabItem.previousWorkouts,
      > _swipeMinDistance => TabItem.currentWorkout,
      _ => null,
    }));
  }

  void _setSwipeTarget(TabItem? target) {
    if (target == _swipeTarget) return;
    if (target != null) HapticFeedback.selectionClick();
    setState(() => _swipeTarget = target);
  }

  /// Switches on release. A fast flick decides by its direction, however
  /// short; otherwise the distance does, as the toggle already shows.
  void _endSwipe(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final shown = _swipeTarget;
    final target = velocity.abs() > _swipeMinVelocity
        ? _targetFor(
            velocity < 0 ? TabItem.previousWorkouts : TabItem.currentWorkout,
          )
        : shown;
    _swipeDistance = 0;
    setState(() => _swipeTarget = null);
    if (target == null) return;
    // A flick that never moved the bubble still gets its click.
    if (target != shown) HapticFeedback.selectionClick();
    ref.read(currentTabProvider.notifier).setCurrentTab(target);
  }

  void _cancelSwipe() {
    _swipeDistance = 0;
    if (_swipeTarget != null) setState(() => _swipeTarget = null);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final tab = ref.watch(currentTabProvider).currentTab;
    final workout = ref.watch(currentWorkoutProvider);
    final user = ref.watch(userAuthenticationProvider);
    final activeExercise = workout.currentExercise;
    final filled = _headersStuck && tab == TabItem.previousWorkouts;
    final statusBar = MediaQuery.paddingOf(context).top;

    // Going back to Current starts from the top again.
    ref.listen(currentTabProvider, (previous, next) {
      if (previous?.currentTab != next.currentTab && _scroll.hasClients) {
        _scroll.jumpTo(0);
      }
    });

    return Stack(
      children: [
        GestureDetector(
          // Controls with their own horizontal drag, such as the toggle,
          // sit deeper and win it.
          onHorizontalDragStart: _startSwipe,
          onHorizontalDragUpdate: _updateSwipe,
          onHorizontalDragEnd: _endSwipe,
          onHorizontalDragCancel: _cancelSwipe,
          child: Padding(
            padding: EdgeInsets.only(top: statusBar),
            child: CustomScrollView(
              controller: _scroll,
              slivers: [
                // The Current tab shares a sliver with the header. A scroll view
                // paints earlier slivers over later ones, which would put the
                // toggle's shadow on top of the first card.
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Column(
                        key: _topKey,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          HomeHeader(
                            firstName: user.firstName,
                            now: ref.watch(clockProvider)(),
                            onOpenNotifications: widget.onOpenNotifications,
                            hasUnread: widget.hasUnread,
                          ),
                          const SyncStatusRow(),
                          WorkoutBlock(
                            startTime: workout.isInProgress
                                ? workout.workoutStartDateTime
                                : null,
                            totals: workoutTotals([
                              ...workout.exercises,
                              if (activeExercise != null) activeExercise,
                            ]),
                          ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              t.spacing.screen,
                              t.spacing.gap22,
                              t.spacing.screen,
                              0,
                            ),
                            child: HomeToggle(
                              selected: _swipeTarget ?? tab,
                              onSelected: ref
                                  .read(currentTabProvider.notifier)
                                  .setCurrentTab,
                            ),
                          ),
                        ],
                      ),
                      if (tab == TabItem.currentWorkout)
                        const CurrentWorkoutArea(),
                    ],
                  ),
                ),
                if (tab == TabItem.previousWorkouts)
                  PreviousWorkoutsArea(
                    onOpenWorkout: widget.onOpenWorkout,
                  ),
                // Room to scroll the last item clear of the floating actions
                // and the tab bar.
                SliverToBoxAdapter(
                  child: SizedBox(height: t.spacing.contentBottom),
                ),
              ],
            ),
          ),
        ),
        // The status bar takes the same fill as the headers stuck under it.
        if (statusBar > 0)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: statusBar,
            child: IgnorePointer(child: StickyHeaderFill(filled: filled)),
          ),
      ],
    );
  }
}
