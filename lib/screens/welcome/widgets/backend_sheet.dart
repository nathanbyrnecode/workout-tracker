import 'package:flutter/material.dart';
import 'package:gym_tracker_app/data/backend.dart';
import 'package:gym_tracker_app/theme/app_tokens.dart';
import 'package:gym_tracker_app/theme/app_typography.dart';
import 'package:gym_tracker_app/widgets/app_bottom_sheet.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// The hidden menu for choosing the backend, opened by tapping the logo on
/// the welcome screen five times. Completes with the chosen backend, or null
/// if it was dismissed.
Future<Backend?> showBackendSheet({
  required BuildContext context,
  required Backend current,
}) {
  return showAppSheet<Backend>(
    context: context,
    children: (sheetContext) {
      final t = sheetContext.tokens;
      return [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            const Text('Database', style: AppTypography.cardTitleLarge),
            Text(
              'Sign-in and all data use this one.',
              style: AppTypography.bodySmall.copyWith(color: t.muted),
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: t.spacing.gap8,
          children: [
            for (final backend in Backend.values)
              _BackendOption(
                backend: backend,
                selected: backend == current,
                onTap: () => Navigator.of(sheetContext).pop(backend),
              ),
          ],
        ),
      ];
    },
  );
}

class _BackendOption extends StatelessWidget {
  const _BackendOption({
    required this.backend,
    required this.selected,
    required this.onTap,
  });

  final Backend backend;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: t.card2,
        borderRadius: BorderRadius.circular(t.radii.setRow),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: t.spacing.sheetOptionHeight,
            padding: EdgeInsets.symmetric(horizontal: t.spacing.gap16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    backend.label,
                    style: AppTypography.body.copyWith(
                      fontWeight: FontWeight.w500,
                      color: t.fg,
                    ),
                  ),
                ),
                if (selected)
                  Icon(LucideIcons.check, size: 18, color: t.accentText),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
