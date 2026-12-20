import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gym_tracker_app/theme/app_tokens.dart';

/// Opens [children] in the shared bottom sheet. Tapping the scrim or dragging
/// the sheet down closes it and completes with null.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required List<Widget> Function(BuildContext context) children,
}) {
  final t = context.tokens;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    elevation: 0,
    barrierColor: t.scrim,
    // The sheet paints its own surface so it can carry the design's shadow.
    backgroundColor: t.sheet.withValues(alpha: 0),
    builder: (sheetContext) => AppSheet(children: children(sheetContext)),
  );
}

/// Opens a sheet that fills the screen up to [AppTallSheet.topInset] below the
/// top, or the status bar where that is taller. [builder] lays out its own
/// scrolling. Closes like [showAppSheet].
Future<T?> showAppTallSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  final t = context.tokens;
  // Read here because the sheet's own context has no top padding.
  final top = math.max(
    AppTallSheet.topInset,
    MediaQuery.viewPaddingOf(context).top,
  );
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    elevation: 0,
    barrierColor: t.scrim,
    backgroundColor: t.sheet.withValues(alpha: 0),
    builder: (sheetContext) => LayoutBuilder(
      builder: (context, constraints) => AppTallSheet(
        height: constraints.maxHeight - top,
        child: Builder(builder: builder),
      ),
    ),
  );
}

BoxDecoration _sheetSurface(AppTokens t) {
  final radius = Radius.circular(t.radii.sheet);
  return BoxDecoration(
    color: t.sheet,
    borderRadius: BorderRadius.only(topLeft: radius, topRight: radius),
    boxShadow: t.sheetShadows,
  );
}

class _GrabHandle extends StatelessWidget {
  const _GrabHandle();

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          width: 40,
          height: 5,
          decoration: BoxDecoration(
            color: context.tokens.line,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      );
}

/// The same surface as [AppSheet] at a fixed [height]. The keyboard covers
/// its bottom edge and [child] is laid out above it.
class AppTallSheet extends StatelessWidget {
  const AppTallSheet({super.key, required this.height, required this.child});

  static const topInset = 54.0;

  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Container(
      height: height,
      decoration: _sheetSurface(t),
      clipBehavior: Clip.antiAlias,
      padding: EdgeInsets.fromLTRB(
        t.spacing.screen,
        10,
        t.spacing.screen,
        math.max(40, keyboard + t.spacing.gap16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _GrabHandle(),
          SizedBox(height: t.spacing.gap18),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// The surface every bottom sheet shares: sheet colour, 32 top radius, a grab
/// handle, and content that scrolls once it passes [maxHeight].
class AppSheet extends StatelessWidget {
  const AppSheet({super.key, required this.children});

  final List<Widget> children;

  static const maxHeight = 800.0;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    // Keeps the content above the keyboard.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;

    return Container(
      constraints: const BoxConstraints(maxHeight: maxHeight),
      decoration: _sheetSurface(t),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          t.spacing.screen,
          10,
          t.spacing.screen,
          40 + keyboard,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: t.spacing.gap18,
          children: [
            const _GrabHandle(),
            ...children,
          ],
        ),
      ),
    );
  }
}
