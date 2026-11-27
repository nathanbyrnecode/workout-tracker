import 'package:flutter/material.dart';
import 'package:gym_tracker_app/data/workout_stats.dart';
import 'package:gym_tracker_app/models/exercise.dart';
import 'package:gym_tracker_app/models/weight_unit.dart';
import 'package:gym_tracker_app/screens/home/widgets/set_number_tile.dart';
import 'package:gym_tracker_app/theme/app_tokens.dart';
import 'package:gym_tracker_app/theme/app_typography.dart';
import 'package:gym_tracker_app/util/number_format.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// A finished exercise. Collapsed it shows the name and totals; tapping it
/// opens its sets in place with the top set and average weight underneath.
/// A cardio exercise shows its active time instead, and opens its laps when
/// it has two or more. Open, the exercise that can be resumed shows a
/// Resume exercise button at the bottom.
class CompletedExerciseCard extends StatelessWidget {
  const CompletedExerciseCard({
    super.key,
    required this.exercise,
    required this.open,
    required this.onTap,
    this.onResume,
  });

  final Exercise exercise;
  final bool open;
  final VoidCallback onTap;

  /// Set only on the exercise that can be resumed.
  final VoidCallback? onResume;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final radius = BorderRadius.circular(t.radii.card);
    final sets = exercise.sets.values.toList();
    final totals = workoutTotals([exercise]);
    final duration = exercise.duration;
    final laps = exercise.cardio.laps;
    final subtitle = exercise.isCardio
        ? laps.length >= 2
            ? 'Cardio · ${laps.length} laps'
            : 'Cardio'
        : '${formatCount(totals.sets, 'set')} · '
            '${formatCount(totals.reps, 'rep')} · '
            '${formatElapsed(duration)}';

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: radius,
        border: Border.all(color: open ? t.accentBorder : t.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: AnimatedSize(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        alignment: Alignment.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              expanded: open,
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  child: Row(
                    spacing: t.spacing.gap14,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: t.card2,
                          borderRadius: BorderRadius.circular(t.radii.tile),
                        ),
                        child: Icon(
                          LucideIcons.check,
                          size: 18,
                          color: t.accentText,
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 3,
                          children: [
                            Text(
                              exercise.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.cardTitle,
                            ),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.bodySmall
                                  .copyWith(color: t.muted),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (exercise.isCardio)
                            Text(
                              formatActiveTime(exercise.activeTime),
                              style: AppTypography.stat.copyWith(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            )
                          else
                            Text(
                              formatVolume(totals.volume),
                              style: AppTypography.stat.copyWith(fontSize: 17),
                            ),
                          Text(
                            exercise.isCardio ? 'time' : 'kg vol',
                            style: AppTypography.bodySmall.copyWith(
                              fontSize: 11,
                              color: t.muted,
                            ),
                          ),
                        ],
                      ),
                      AnimatedRotation(
                        turns: open ? 0.25 : 0,
                        duration: const Duration(milliseconds: 250),
                        child: Icon(
                          LucideIcons.chevronRight,
                          size: 16,
                          color: t.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (open && exercise.isCardio && laps.length >= 2)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  t.spacing.cardPadding,
                  0,
                  t.spacing.cardPadding,
                  t.spacing.cardPadding,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: t.spacing.gap8,
                  children: [
                    for (final (index, lap) in laps.indexed)
                      CompactLapRow(number: index + 1, time: lap),
                  ],
                ),
              ),
            if (open && !exercise.isCardio)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: t.spacing.gap6,
                  children: [
                    for (final (index, set) in sets.indexed)
                      CompactSetRow(
                        number: index + 1,
                        weight: set.weight,
                        reps: set.reps,
                        unit: set.unit,
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(2, 6, 2, 0),
                      child: DefaultTextStyle.merge(
                        style: AppTypography.footnote.copyWith(color: t.muted),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('TOP SET ${_topSetLabel(exercise)}'),
                            Text(
                              'AVG ${formatWeight(averageWeight(sets))} KG',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (open && onResume != null)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  t.spacing.cardPadding,
                  0,
                  t.spacing.cardPadding,
                  t.spacing.cardPadding,
                ),
                child: ResumeExerciseButton(onPressed: onResume!),
              ),
          ],
        ),
      ),
    );
  }

  String _topSetLabel(Exercise exercise) {
    final top = topSet(exercise.sets.values);
    return top == null
        ? '—'
        : '${formatWeight(top.weight)} ${top.unit.name.toUpperCase()} '
            '× ${top.reps}';
  }
}

/// The full-width button that makes a finished exercise active again.
class ResumeExerciseButton extends StatelessWidget {
  const ResumeExerciseButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final radius = BorderRadius.circular(t.radii.rowSmall);
    return Semantics(
      button: true,
      label: 'Resume exercise',
      excludeSemantics: true,
      child: Material(
        color: t.card2,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onPressed,
          child: SizedBox(
            height: 48,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: t.spacing.gap8,
              children: [
                Icon(LucideIcons.rotateCcw, size: 16, color: t.fg),
                Text(
                  'Resume exercise',
                  style: AppTypography.buttonSecondary.copyWith(color: t.fg),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A 44-tall lap row: number, "Lap N" and the lap's time. Used in the open
/// completed exercise and on the workout detail screen.
class CompactLapRow extends StatelessWidget {
  const CompactLapRow({super.key, required this.number, required this.time});

  final int number;
  final Duration time;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      height: 44,
      padding: EdgeInsets.only(left: t.spacing.gap8, right: 26),
      decoration: BoxDecoration(
        color: t.card2,
        borderRadius: BorderRadius.circular(t.radii.rowSmall),
      ),
      child: Row(
        spacing: t.spacing.gap12,
        children: [
          SetNumberTile(
            number: number,
            size: 28,
            radius: t.radii.tileSmall,
            fontSize: 12,
          ),
          Expanded(
            child: Text(
              'Lap $number',
              style: AppTypography.bodySmall.copyWith(
                fontSize: 12,
                color: t.muted,
              ),
            ),
          ),
          Text(
            formatActiveTime(time),
            style: AppTypography.stat.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// A 44-tall set row: number, weight, reps and the set's volume. Used in the
/// open completed exercise and on the workout detail screen.
class CompactSetRow extends StatelessWidget {
  const CompactSetRow({
    super.key,
    required this.number,
    required this.weight,
    required this.reps,
    required this.unit,
    this.mutedUnits = true,
  });

  final int number;
  final double weight;
  final int reps;
  final WeightUnit unit;

  /// Small grey "kg" and "reps", as in the open completed exercise. The
  /// detail screen writes them in the same style as the numbers.
  final bool mutedUnits;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final unitStyle = mutedUnits
        ? AppTypography.caption.copyWith(fontWeight: FontWeight.w500)
        : AppTypography.setValueSmall;
    return Container(
      height: 44,
      padding: const EdgeInsets.only(left: 6, right: 12),
      decoration: BoxDecoration(
        color: t.card2,
        borderRadius: BorderRadius.circular(t.radii.rowSmall),
      ),
      child: Row(
        spacing: t.spacing.gap12,
        children: [
          SetNumberTile(
            number: number,
            size: 30,
            radius: t.radii.tileSmall,
            fontSize: 12,
          ),
          Expanded(
            child: ValueWithUnit(
              value: formatWeight(weight),
              unit: unit.name,
              valueStyle: AppTypography.setValueSmall,
              unitStyle: unitStyle,
              mutedUnit: mutedUnits,
            ),
          ),
          Expanded(
            child: ValueWithUnit(
              value: '$reps',
              unit: 'reps',
              valueStyle: AppTypography.setValueSmall,
              unitStyle: unitStyle,
              mutedUnit: mutedUnits,
            ),
          ),
          Text(
            // Volume is always in kg, whatever unit the set is in.
            formatVolume(unit.toKg(weight) * reps),
            style: AppTypography.monoSmall.copyWith(color: t.muted),
          ),
        ],
      ),
    );
  }
}
