// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'backend_state.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The backend Supabase was connected to before the app started. `main`
/// overrides it with the saved choice.

@ProviderFor(startupBackend)
final startupBackendProvider = StartupBackendProvider._();

/// The backend Supabase was connected to before the app started. `main`
/// overrides it with the saved choice.

final class StartupBackendProvider
    extends $FunctionalProvider<Backend, Backend, Backend>
    with $Provider<Backend> {
  /// The backend Supabase was connected to before the app started. `main`
  /// overrides it with the saved choice.
  StartupBackendProvider._()
      : super(
          from: null,
          argument: null,
          retry: null,
          name: r'startupBackendProvider',
          isAutoDispose: false,
          dependencies: null,
          $allTransitiveDependencies: null,
        );

  @override
  String debugGetCreateSourceHash() => _$startupBackendHash();

  @$internal
  @override
  $ProviderElement<Backend> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Backend create(Ref ref) {
    return startupBackend(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Backend value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Backend>(value),
    );
  }
}

String _$startupBackendHash() => r'6ae6ad5b848510ec21093f88b19a0fd30b83fda9';

/// The backend in use. Changed only from the welcome screen, while signed
/// out, so no workouts or session are loaded when it switches.

@ProviderFor(BackendNotifier)
final backendProvider = BackendNotifierProvider._();

/// The backend in use. Changed only from the welcome screen, while signed
/// out, so no workouts or session are loaded when it switches.
final class BackendNotifierProvider
    extends $NotifierProvider<BackendNotifier, Backend> {
  /// The backend in use. Changed only from the welcome screen, while signed
  /// out, so no workouts or session are loaded when it switches.
  BackendNotifierProvider._()
      : super(
          from: null,
          argument: null,
          retry: null,
          name: r'backendProvider',
          isAutoDispose: false,
          dependencies: null,
          $allTransitiveDependencies: null,
        );

  @override
  String debugGetCreateSourceHash() => _$backendNotifierHash();

  @$internal
  @override
  BackendNotifier create() => BackendNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Backend value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Backend>(value),
    );
  }
}

String _$backendNotifierHash() => r'8c57fcf4cd60af97e4fc1588eaa056da0d65ec9d';

/// The backend in use. Changed only from the welcome screen, while signed
/// out, so no workouts or session are loaded when it switches.

abstract class _$BackendNotifier extends $Notifier<Backend> {
  Backend build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<Backend, Backend>;
    final element = ref.element as $ClassProviderElement<
        AnyNotifier<Backend, Backend>, Backend, Object?, Object?>;
    return element.handleCreate(ref, build);
  }
}
