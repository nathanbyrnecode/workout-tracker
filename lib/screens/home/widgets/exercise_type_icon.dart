import 'package:flutter/widgets.dart';
import 'package:gym_tracker_app/models/cardio_timer.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// How each exercise type is shown: its icon and its name.
extension ExerciseTypeDisplay on ExerciseType {
  IconData get icon => switch (this) {
        ExerciseType.strength => LucideIcons.dumbbell,
        ExerciseType.cardio => LucideIcons.heartPulse,
      };

  String get label => switch (this) {
        ExerciseType.strength => 'Strength',
        ExerciseType.cardio => 'Cardio',
      };
}
