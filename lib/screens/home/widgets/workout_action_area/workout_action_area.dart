import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker_app/data/workout_history.dart';
import 'package:gym_tracker_app/data/workout_stats.dart';
import 'package:gym_tracker_app/models/cardio_timer.dart';
import 'package:gym_tracker_app/models/exercise.dart';
import 'package:gym_tracker_app/screens/home/widgets/sheets/end_workout_sheet.dart';
import 'package:gym_tracker_app/screens/home/widgets/sheets/add_exercise_flow.dart';
import 'package:gym_tracker_app/screens/home/widgets/sheets/set_sheet.dart';
import 'package:gym_tracker_app/screens/workout_summary/workout_summary_screen.dart';
import 'package:gym_tracker_app/state/current_workout_state.dart';
import 'package:gym_tracker_app/state/exercise_library_state.dart';
import 'package:gym_tracker_app/theme/app_tokens.dart';
import 'package:gym_tracker_app/widgets/action_button.dart';
import 'package:gym_tracker_app/widgets/app_messenger.dart';
import 'package:gym_tracker_app/widgets/floating_action_row.dart';
import 'package:gym_tracker_app/widgets/media_glyph.dart';
import 'package:gym_tracker_app/state/workout_sync_state.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// The floating actions for Home. What it shows depends on the workout:
/// start, add exercise / end workout, add set / end exercise, or for cardio
/// start, pause or resume / end exercise.
class WorkoutActionArea extends ConsumerWidget {
  const WorkoutActionArea({super.key});

  Future<void> _addExercise(BuildContext context, WidgetRef ref) async {
    final choice = await showAddExerciseFlow(context);
    if (choice == null || !context.mounted) {
      return;
    }
    final exercise = ref
        .read(exerciseLibraryProvider.notifier)
        .recordUse(choice.name, choice.type);
    await ref.read(currentWorkoutProvider.notifier).startExercise(
          exercise.name,
          type: exercise.type,
          libraryId: exercise.id,
        );
  }

  Future<void> _addSet(BuildContext context, WidgetRef ref) async {
    final workout = ref.read(currentWorkoutProvider);
    final sets = workout.currentExercise?.sets.values;
    if (sets == null) {
      return;
    }
    final values = await showSetSheet(
      context: context,
      number: sets.length + 1,
      initial: newSetValues(
        sets,
        unit: defaultWeightUnit(
          current: workout.exercises,
          history: ref.read(allWorkoutsProvider),
        ),
      ),
    );
    if (values == null) {
      return;
    }
    await ref
        .read(currentWorkoutProvider.notifier)
        .addSet(weight: values.weight, reps: values.reps, unit: values.unit);
  }

  Future<void> _endWorkout(BuildContext context, WidgetRef ref) async {
    final workout = ref.read(currentWorkoutProvider);
    final startedAt = workout.workoutStartDateTime;
    if (startedAt == null) {
      return;
    }
    final navigator = Navigator.of(context);
    final messenger = ref.read(appMessengerProvider);
    EndWorkoutResult? ended;
    await showEndWorkoutSheet(
      context: context,
      totals: workoutTotals(workout.exercises),
      startedAt: startedAt,
      // Most people train in the same kind of place as last time.
      initialType: defaultLocationType(ref.read(allWorkoutsProvider)),
      onDiscard: ref.read(currentWorkoutProvider.notifier).discardWorkout,
      onEnd: (details) async {
        final result =
            await ref.read(currentWorkoutProvider.notifier).endWorkout(
                  title: details.title,
                  locationType: details.type,
                  place: details.place,
                );
        ended = result;
        return result.outcome != EndWorkoutOutcome.failed;
      },
    );
    final result = ended;
    final workoutToShow = result?.workout;
    if (result != null && workoutToShow != null) {
      messenger.reportUpload(
        saved: result.outcome == EndWorkoutOutcome.saved,
        stillUploading: result.stillUploading,
      );
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (context) => WorkoutSummaryScreen(workout: workoutToShow),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workout = ref.watch(currentWorkoutProvider);
    final notifier = ref.read(currentWorkoutProvider.notifier);

    if (workout.recoveryStatus != WorkoutRecoveryStatus.ready) {
      return const SizedBox.shrink();
    }
    if (!workout.isInProgress) {
      return ActionButton.primary(
        onPressed: notifier.startWorkout,
        icon: LucideIcons.dumbbell,
        label: 'Start workout',
      );
    }

    final current = workout.currentExercise;
    if (current != null && current.isCardio) {
      return _cardioActions(context, current, notifier);
    }

    final exerciseInProgress = current != null;
    return FloatingActionRow(
      children: [
        Expanded(
          flex: 7,
          child: ActionButton.primary(
            onPressed: () => exerciseInProgress
                ? _addSet(context, ref)
                : _addExercise(context, ref),
            icon: LucideIcons.plus,
            label: exerciseInProgress ? 'Add set' : 'Add exercise',
          ),
        ),
        Expanded(
          flex: 5,
          child: ActionButton.stop(
            onPressed: exerciseInProgress
                ? notifier.endExercise
                : () => _endWorkout(context, ref),
            label: exerciseInProgress ? 'End exercise' : 'End workout',
          ),
        ),
      ],
    );
  }

  Widget _cardioActions(
    BuildContext context,
    Exercise exercise,
    CurrentWorkoutNotifier notifier,
  ) {
    final (label, shape, action) = switch (exercise.cardio.status) {
      CardioStatus.notStarted => (
          'Start',
          MediaGlyphShape.play,
          notifier.startCardio,
        ),
      CardioStatus.running => (
          'Pause',
          MediaGlyphShape.pause,
          notifier.pauseCardio,
        ),
      CardioStatus.paused => (
          'Resume',
          MediaGlyphShape.play,
          notifier.resumeCardio,
        ),
    };
    return FloatingActionRow(
      children: [
        Expanded(
          flex: 7,
          child: ActionButton.primary(
            onPressed: action,
            leading: MediaGlyph(
              shape: shape,
              size: 20,
              color: context.tokens.accentInk,
            ),
            label: label,
          ),
        ),
        Expanded(
          flex: 5,
          child: ActionButton.stop(
            onPressed: notifier.endExercise,
            label: 'End exercise',
          ),
        ),
      ],
    );
  }
}
