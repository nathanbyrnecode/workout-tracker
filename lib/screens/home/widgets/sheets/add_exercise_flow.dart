import 'package:flutter/widgets.dart';
import 'package:gym_tracker_app/screens/home/widgets/sheets/confirm_exercise_sheet.dart';
import 'package:gym_tracker_app/screens/home/widgets/sheets/exercise_picker_sheet.dart';

/// Picks an exercise, then confirms it. Change on the confirm sheet goes back
/// to the picker, where cancelling keeps the choice there was. Completes with
/// the exercise to add, or null if the flow was left. Nothing is saved here,
/// so leaving at any point leaves nothing behind.
Future<ExerciseChoice?> showAddExerciseFlow(BuildContext context) async {
  ExerciseChoice? choice;
  while (true) {
    if (!context.mounted) {
      return null;
    }
    choice = await showExercisePickerSheet(context: context, current: choice) ??
        choice;
    if (choice == null || !context.mounted) {
      return null;
    }
    switch (await showConfirmExerciseSheet(context: context, choice: choice)) {
      case ConfirmExerciseResult.add:
        return choice;
      case ConfirmExerciseResult.change:
        continue;
      case null:
        return null;
    }
  }
}
