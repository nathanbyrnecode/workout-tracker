// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'backend.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(backendStorage)
final backendStorageProvider = BackendStorageProvider._();

final class BackendStorageProvider
    extends $FunctionalProvider<BackendStorage, BackendStorage, BackendStorage>
    with $Provider<BackendStorage> {
  BackendStorageProvider._()
      : super(
          from: null,
          argument: null,
          retry: null,
          name: r'backendStorageProvider',
          isAutoDispose: false,
          dependencies: null,
          $allTransitiveDependencies: null,
        );

  @override
  String debugGetCreateSourceHash() => _$backendStorageHash();

  @$internal
  @override
  $ProviderElement<BackendStorage> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  BackendStorage create(Ref ref) {
    return backendStorage(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BackendStorage value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BackendStorage>(value),
    );
  }
}

String _$backendStorageHash() => r'afb6e275385ebaca445bc5b618c83c4934a2159b';

@ProviderFor(backendConnector)
final backendConnectorProvider = BackendConnectorProvider._();

final class BackendConnectorProvider extends $FunctionalProvider<
    BackendConnector,
    BackendConnector,
    BackendConnector> with $Provider<BackendConnector> {
  BackendConnectorProvider._()
      : super(
          from: null,
          argument: null,
          retry: null,
          name: r'backendConnectorProvider',
          isAutoDispose: false,
          dependencies: null,
          $allTransitiveDependencies: null,
        );

  @override
  String debugGetCreateSourceHash() => _$backendConnectorHash();

  @$internal
  @override
  $ProviderElement<BackendConnector> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  BackendConnector create(Ref ref) {
    return backendConnector(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BackendConnector value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BackendConnector>(value),
    );
  }
}

String _$backendConnectorHash() => r'166bc9421edf44a3c123218399d0e80a5f54d72c';
