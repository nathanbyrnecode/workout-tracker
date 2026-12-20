import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker_app/data/exercise_library.dart';
import 'package:gym_tracker_app/screens/home/widgets/exercise_type_icon.dart';
import 'package:gym_tracker_app/screens/home/widgets/sheets/exercise_picker_sheet.dart';
import 'package:gym_tracker_app/state/clock_provider.dart';
import 'package:gym_tracker_app/state/exercise_library_state.dart';
import 'package:gym_tracker_app/theme/app_tokens.dart';
import 'package:gym_tracker_app/theme/app_typography.dart';
import 'package:gym_tracker_app/widgets/app_bottom_sheet.dart';
import 'package:gym_tracker_app/widgets/app_button.dart';

enum ConfirmExerciseResult { add, change }

/// Shows [choice] before it is added. Completes with null if dismissed.
Future<ConfirmExerciseResult?> showConfirmExerciseSheet({
  required BuildContext context,
  required ExerciseChoice choice,
}) =>
    showAppSheet<ConfirmExerciseResult>(
      context: context,
      children: (sheetContext) {
        final t = sheetContext.tokens;
        return [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: t.spacing.gap16,
            children: [
              const Text('New exercise', style: AppTypography.sheetTitle),
              _SummaryCard(
                choice: choice,
                onChange: () => Navigator.of(sheetContext)
                    .pop(ConfirmExerciseResult.change),
              ),
              AppButton(
                label: 'Add exercise',
                onPressed: () =>
                    Navigator.of(sheetContext).pop(ConfirmExerciseResult.add),
              ),
            ],
          ),
        ];
      },
    );

class _SummaryCard extends ConsumerWidget {
  const _SummaryCard({required this.choice, required this.onChange});

  final ExerciseChoice choice;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final small = AppTypography.bodySmall.copyWith(fontSize: 12, height: 1.35);
    final lastTime = choice.isNew
        ? null
        : findByName(
            ref.watch(pickerExercisesProvider),
            choice.name,
            choice.type,
          )?.lastTime;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
      decoration: BoxDecoration(
        color: t.card2,
        borderRadius: BorderRadius.circular(t.radii.card),
      ),
      child: Row(
        spacing: t.spacing.gap14,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: t.accent,
              borderRadius: BorderRadius.circular(t.radii.tileLarge),
            ),
            child: Icon(choice.type.icon, size: 20, color: t.accentInk),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                Text(
                  choice.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.cardTitle
                      .copyWith(fontSize: 18, letterSpacing: -0.2),
                ),
                Text(
                  choice.type.label,
                  style: AppTypography.bodySmall.copyWith(color: t.muted),
                ),
                if (choice.isNew)
                  Text(
                    'New exercise',
                    style: small.copyWith(
                      color: t.accentText,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                else if (lastTime != null)
                  Text(
                    'Last time: ${formatLastTime(
                      lastTime,
                      choice.type,
                      today: ref.watch(clockProvider)(),
                    )}',
                    style: small.copyWith(color: t.muted),
                  ),
              ],
            ),
          ),
          _ChangeButton(onTap: onChange),
        ],
      ),
    );
  }
}

class _ChangeButton extends StatelessWidget {
  const _ChangeButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      child: Material(
        color: t.card,
        borderRadius: BorderRadius.circular(t.radii.tileLarge),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: t.spacing.iconButton,
            padding: EdgeInsets.symmetric(horizontal: t.spacing.gap14),
            alignment: Alignment.center,
            child: const Text('Change', style: AppTypography.toggle),
          ),
        ),
      ),
    );
  }
}
