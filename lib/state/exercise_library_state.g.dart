// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'exercise_library_state.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The exercises the user has added before (`dev/decisions.md` 24).
///
/// The device's copy is what the app reads, so adding an exercise never needs
/// the network. [sync] sends the server what it does not have and fetches the
/// rest. A failed sync is only logged: the entries stay marked as not synced
/// and the next sync tries again.

@ProviderFor(ExerciseLibraryNotifier)
final exerciseLibraryProvider = ExerciseLibraryNotifierProvider._();

/// The exercises the user has added before (`dev/decisions.md` 24).
///
/// The device's copy is what the app reads, so adding an exercise never needs
/// the network. [sync] sends the server what it does not have and fetches the
/// rest. A failed sync is only logged: the entries stay marked as not synced
/// and the next sync tries again.
final class ExerciseLibraryNotifierProvider extends $NotifierProvider<
    ExerciseLibraryNotifier, ExerciseLibraryStateData> {
  /// The exercises the user has added before (`dev/decisions.md` 24).
  ///
  /// The device's copy is what the app reads, so adding an exercise never needs
  /// the network. [sync] sends the server what it does not have and fetches the
  /// rest. A failed sync is only logged: the entries stay marked as not synced
  /// and the next sync tries again.
  ExerciseLibraryNotifierProvider._()
      : super(
          from: null,
          argument: null,
          retry: null,
          name: r'exerciseLibraryProvider',
          isAutoDispose: false,
          dependencies: null,
          $allTransitiveDependencies: null,
        );

  @override
  String debugGetCreateSourceHash() => _$exerciseLibraryNotifierHash();

  @$internal
  @override
  ExerciseLibraryNotifier create() => ExerciseLibraryNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ExerciseLibraryStateData value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ExerciseLibraryStateData>(value),
    );
  }
}

String _$exerciseLibraryNotifierHash() =>
    r'7da38e08030d5b2e7b172dcd5bf06f271c729ac0';

/// The exercises the user has added before (`dev/decisions.md` 24).
///
/// The device's copy is what the app reads, so adding an exercise never needs
/// the network. [sync] sends the server what it does not have and fetches the
/// rest. A failed sync is only logged: the entries stay marked as not synced
/// and the next sync tries again.

abstract class _$ExerciseLibraryNotifier
    extends $Notifier<ExerciseLibraryStateData> {
  ExerciseLibraryStateData build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<ExerciseLibraryStateData, ExerciseLibraryStateData>;
    final element = ref.element as $ClassProviderElement<
        AnyNotifier<ExerciseLibraryStateData, ExerciseLibraryStateData>,
        ExerciseLibraryStateData,
        Object?,
        Object?>;
    return element.handleCreate(ref, build);
  }
}

/// The library as the picker shows it: last times also count the exercises
/// already finished in the workout in progress.

@ProviderFor(pickerExercises)
final pickerExercisesProvider = PickerExercisesProvider._();

/// The library as the picker shows it: last times also count the exercises
/// already finished in the workout in progress.

final class PickerExercisesProvider extends $FunctionalProvider<
    List<LibraryExercise>,
    List<LibraryExercise>,
    List<LibraryExercise>> with $Provider<List<LibraryExercise>> {
  /// The library as the picker shows it: last times also count the exercises
  /// already finished in the workout in progress.
  PickerExercisesProvider._()
      : super(
          from: null,
          argument: null,
          retry: null,
          name: r'pickerExercisesProvider',
          isAutoDispose: false,
          dependencies: null,
          $allTransitiveDependencies: null,
        );

  @override
  String debugGetCreateSourceHash() => _$pickerExercisesHash();

  @$internal
  @override
  $ProviderElement<List<LibraryExercise>> $createElement(
          $ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  List<LibraryExercise> create(Ref ref) {
    return pickerExercises(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<LibraryExercise> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<LibraryExercise>>(value),
    );
  }
}

String _$pickerExercisesHash() => r'0c1fe1d6cb4e2b4557158749d5a82dc0b735551f';
