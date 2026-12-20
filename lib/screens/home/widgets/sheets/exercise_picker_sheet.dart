import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker_app/data/exercise_library.dart';
import 'package:gym_tracker_app/models/cardio_timer.dart';
import 'package:gym_tracker_app/models/library_exercise.dart';
import 'package:gym_tracker_app/screens/home/widgets/exercise_type_icon.dart';
import 'package:gym_tracker_app/state/clock_provider.dart';
import 'package:gym_tracker_app/state/exercise_library_state.dart';
import 'package:gym_tracker_app/theme/app_tokens.dart';
import 'package:gym_tracker_app/theme/app_typography.dart';
import 'package:gym_tracker_app/widgets/app_bottom_sheet.dart';
import 'package:gym_tracker_app/widgets/dashed_border.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// The exercise picked to add. One with [isNew] is not in the library yet.
typedef ExerciseChoice = ({String name, ExerciseType type, bool isNew});

/// Asks which exercise to add: a past one, or a new name under the selected
/// type. Opens on [current]'s type with it ticked, or on Strength. Completes
/// with null if it was cancelled or dismissed. Nothing is saved here.
Future<ExerciseChoice?> showExercisePickerSheet({
  required BuildContext context,
  ExerciseChoice? current,
}) =>
    showAppTallSheet<ExerciseChoice>(
      context: context,
      builder: (sheetContext) => _ExercisePicker(current: current),
    );

class _ExercisePicker extends ConsumerStatefulWidget {
  const _ExercisePicker({required this.current});

  final ExerciseChoice? current;

  @override
  ConsumerState<_ExercisePicker> createState() => _ExercisePickerState();
}

class _ExercisePickerState extends ConsumerState<_ExercisePicker> {
  final _text = TextEditingController();
  late ExerciseType _type = widget.current?.type ?? ExerciseType.strength;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _pick(LibraryExercise exercise) => Navigator.of(context)
      .pop((name: exercise.name, type: exercise.type, isNew: false));

  void _addNew() => Navigator.of(context)
      .pop((name: cleanExerciseName(_text.text), type: _type, isNew: true));

  bool _isCurrent(LibraryExercise exercise) {
    final current = widget.current;
    return current != null &&
        !current.isNew &&
        current.type == exercise.type &&
        exerciseNameKey(current.name) == exerciseNameKey(exercise.name);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final name = cleanExerciseName(_text.text);
    final search = searchExercises(
      ref.watch(pickerExercisesProvider),
      text: name,
      type: _type,
    );
    final today = ref.watch(clockProvider)();
    final kind = _type.label.toLowerCase();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Choose exercise', style: AppTypography.sheetTitle),
        SizedBox(height: t.spacing.gap14),
        Row(
          children: [
            Expanded(
              child: _SearchField(
                controller: _text,
                onChanged: () => setState(() {}),
              ),
            ),
            SizedBox(width: t.spacing.gap10),
            _CancelButton(onTap: () => Navigator.of(context).pop()),
          ],
        ),
        SizedBox(height: t.spacing.gap12),
        _TypeTabs(
          selected: _type,
          counts: search.counts,
          onSelected: (type) => setState(() => _type = type),
        ),
        if (search.canAdd) ...[
          SizedBox(height: t.spacing.gap12),
          _AddNewRow(
            name: name,
            message: 'Add as a new $kind exercise',
            onTap: _addNew,
          ),
        ],
        if (!search.hasHistory)
          Expanded(child: _EmptyState(kind: kind))
        else if (search.results.isEmpty) ...[
          SizedBox(height: t.spacing.gap8),
          Expanded(
            child: SingleChildScrollView(
              child: Text(
                'No past $kind exercises match “$name”. '
                'It’ll be added as a new exercise.',
                style: AppTypography.bodySmall.copyWith(color: t.muted),
              ),
            ),
          ),
        ] else ...[
          SizedBox(height: t.spacing.gap14),
          Text(
            name.isEmpty
                ? 'RECENT'
                : '${search.results.length} '
                    '${search.results.length == 1 ? 'MATCH' : 'MATCHES'}',
            style: AppTypography.label.copyWith(color: t.muted),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: ListView(
              // A new search or tab starts from the top of its results.
              key: ValueKey((_type, name)),
              padding: EdgeInsets.zero,
              children: [
                for (final exercise in search.results)
                  _ExerciseRow(
                    exercise: exercise,
                    query: name,
                    today: today,
                    current: _isCurrent(exercise),
                    onTap: () => _pick(exercise),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _SearchField extends StatefulWidget {
  const _SearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  late final _focus = FocusNode()..addListener(() => setState(() {}));

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return GestureDetector(
      // The icon and the padding focus the field too.
      onTap: _focus.requestFocus,
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      child: Container(
        height: 50,
        padding: const EdgeInsets.only(left: 14, right: 6),
        decoration: BoxDecoration(
          color: t.card2,
          borderRadius: BorderRadius.circular(t.radii.searchField),
          border: Border.all(color: _focus.hasFocus ? t.muted : t.line),
        ),
        child: Row(
          children: [
            Icon(LucideIcons.search, size: 17, color: t.muted),
            SizedBox(width: t.spacing.gap8),
            Expanded(
              child: TextField(
                controller: widget.controller,
                focusNode: _focus,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                onChanged: (_) => widget.onChanged(),
                cursorColor: t.accentText,
                style: AppTypography.input.copyWith(color: t.fg),
                decoration: InputDecoration.collapsed(
                  hintText: 'Search or type a new name',
                  hintStyle: AppTypography.input.copyWith(color: t.muted),
                ),
              ),
            ),
            if (widget.controller.text.isNotEmpty)
              Semantics(
                button: true,
                label: 'Clear',
                child: InkWell(
                  onTap: () {
                    widget.controller.clear();
                    widget.onChanged();
                  },
                  borderRadius: BorderRadius.circular(t.radii.tile),
                  child: SizedBox(
                    width: 36,
                    height: 44,
                    child: Icon(LucideIcons.circleX, size: 18, color: t.muted),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CancelButton extends StatelessWidget {
  const _CancelButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(t.radii.chip),
        child: Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          alignment: Alignment.center,
          child: Text(
            'Cancel',
            style: AppTypography.button.copyWith(color: t.accentText),
          ),
        ),
      ),
    );
  }
}

class _TypeTabs extends StatelessWidget {
  const _TypeTabs({
    required this.selected,
    required this.counts,
    required this.onSelected,
  });

  final ExerciseType selected;
  final Map<ExerciseType, int> counts;
  final ValueChanged<ExerciseType> onSelected;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: t.card2,
        borderRadius: BorderRadius.circular(t.radii.tileLarge),
      ),
      child: Row(
        children: [
          for (final type in ExerciseType.values)
            Expanded(child: _tab(t, type)),
        ],
      ),
    );
  }

  Widget _tab(AppTokens t, ExerciseType type) {
    final isSelected = type == selected;
    final color = isSelected ? t.fg : t.muted;
    final count = counts[type] ?? 0;
    return Semantics(
      container: true,
      button: true,
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      label: '${type.label}, $count',
      onTap: () => onSelected(type),
      excludeSemantics: true,
      child: Material(
        color: isSelected ? t.card : t.card.withValues(alpha: 0),
        borderRadius: BorderRadius.circular(t.radii.tileSmall),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onSelected(type),
          child: SizedBox(
            height: 38,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 7,
              children: [
                Icon(type.icon, size: 15, color: color),
                Flexible(
                  child: Text(
                    type.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.buttonSecondary.copyWith(color: color),
                  ),
                ),
                Text(
                  '$count',
                  style: AppTypography.labelLarge
                      .copyWith(letterSpacing: 0, color: t.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Offers the typed name as a new exercise: the name on one line, cut short
/// if it is long, and what will happen below it, wrapping if needed.
class _AddNewRow extends StatelessWidget {
  const _AddNewRow({
    required this.name,
    required this.message,
    required this.onTap,
  });

  final String name;
  final String message;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Row(
            spacing: t.spacing.gap12,
            children: [
              DashedBorder(
                color: t.line,
                borderRadius: t.radii.tileMedium,
                child: SizedBox.square(
                  dimension: 36,
                  child: Icon(LucideIcons.plus, size: 16, color: t.muted),
                ),
              ),
              Expanded(
                child: Padding(
                  // Keeps a wrapped message off the row's edges.
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.body.copyWith(fontSize: 16),
                      ),
                      Text(
                        message,
                        style: AppTypography.bodySmall
                            .copyWith(fontSize: 12, color: t.muted),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow({
    required this.exercise,
    required this.query,
    required this.today,
    required this.current,
    required this.onTap,
  });

  final LibraryExercise exercise;
  final String query;
  final DateTime today;

  /// The choice being changed, which is ticked.
  final bool current;
  final VoidCallback onTap;

  /// The name, with the part that matches the search bold.
  TextSpan _name(AppTokens t) {
    final name = exercise.name;
    final lower = name.toLowerCase();
    final start = lower.indexOf(query.toLowerCase());
    // A few letters change length in lower case, which would move the match.
    if (query.isEmpty || start < 0 || lower.length != name.length) {
      return TextSpan(text: name);
    }
    final end = start + query.length;
    return TextSpan(
      style: TextStyle(color: t.muted),
      children: [
        TextSpan(text: name.substring(0, start)),
        TextSpan(
          text: name.substring(start, end),
          style: TextStyle(color: t.fg, fontWeight: FontWeight.w700),
        ),
        TextSpan(text: name.substring(end)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final lastTime = exercise.lastTime;
    final prefix = exercise.type == ExerciseType.cardio ? 'Cardio · ' : '';
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: current ? true : null,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 62),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: t.line)),
            ),
            child: Row(
              spacing: t.spacing.gap12,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: t.card2,
                    borderRadius: BorderRadius.circular(t.radii.tileMedium),
                  ),
                  child: Icon(exercise.type.icon, size: 17, color: t.muted),
                ),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      Text.rich(
                        _name(t),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.body.copyWith(fontSize: 16),
                      ),
                      if (lastTime != null)
                        Text(
                          prefix +
                              formatLastTime(
                                lastTime,
                                exercise.type,
                                today: today,
                              ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySmall
                              .copyWith(fontSize: 12, color: t.muted),
                        ),
                    ],
                  ),
                ),
                if (current)
                  Icon(LucideIcons.check, size: 18, color: t.accentText),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.kind});

  final String kind;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Center(
      // Scrolls when the keyboard leaves too little room.
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: t.card2,
                borderRadius: BorderRadius.circular(t.radii.iconButton),
              ),
              child: Icon(LucideIcons.clock, size: 22, color: t.muted),
            ),
            SizedBox(height: t.spacing.gap14),
            Text(
              'No past $kind exercises yet',
              textAlign: TextAlign.center,
              style: AppTypography.cardTitle,
            ),
            SizedBox(height: t.spacing.gap6),
            Text(
              'Type a name above to add your first one. Exercises you add '
              'will show up here next time.',
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall
                  .copyWith(height: 1.45, color: t.muted),
            ),
          ],
        ),
      ),
    );
  }
}
