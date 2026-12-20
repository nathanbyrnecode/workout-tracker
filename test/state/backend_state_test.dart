import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker_app/data/backend.dart';
import 'package:gym_tracker_app/state/backend_state.dart';

import '../helpers/backend.dart';

void main() {
  late MemoryBackendStorage storage;
  late FakeBackendConnector connector;

  ProviderContainer container({Backend startup = Backend.live}) {
    final c = ProviderContainer(overrides: [
      startupBackendProvider.overrideWithValue(startup),
      backendStorageProvider.overrideWithValue(storage),
      backendConnectorProvider.overrideWithValue(connector.call),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  setUp(() {
    storage = MemoryBackendStorage();
    connector = FakeBackendConnector();
  });

  test('starts on the backend main connected to', () {
    expect(container().read(backendProvider), Backend.live);
    expect(container(startup: Backend.dev).read(backendProvider), Backend.dev);
  });

  test('switching reconnects, then saves the choice', () async {
    final c = container();
    await c.read(backendProvider.notifier).select(Backend.dev);

    expect(c.read(backendProvider), Backend.dev);
    expect(connector.connected, [Backend.dev]);
    expect(storage.value, 'dev');
  });

  test('choosing the backend in use does nothing', () async {
    final c = container();
    await c.read(backendProvider.notifier).select(Backend.live);

    expect(connector.connected, isEmpty);
    expect(storage.writes, 0);
  });

  test('a failed connection keeps the old backend and saves nothing', () async {
    connector.fail = true;
    final c = container();

    await expectLater(
      c.read(backendProvider.notifier).select(Backend.dev),
      throwsStateError,
    );
    expect(c.read(backendProvider), Backend.live);
    expect(storage.writes, 0);
  });

  test('a second switch while one is under way is ignored', () async {
    final c = container();
    final notifier = c.read(backendProvider.notifier);
    final first = notifier.select(Backend.dev);
    await notifier.select(Backend.dev);
    await first;

    expect(connector.connected, [Backend.dev]);
  });

  group('readSavedBackend', () {
    test('is live when nothing was saved', () async {
      expect(await readSavedBackend(MemoryBackendStorage()), Backend.live);
    });

    test('reads a saved choice', () async {
      expect(await readSavedBackend(MemoryBackendStorage('dev')), Backend.dev);
    });

    test('is live for anything it does not recognise', () async {
      expect(
        await readSavedBackend(MemoryBackendStorage('staging')),
        Backend.live,
      );
    });

    test('is live when the file cannot be read', () async {
      expect(await readSavedBackend(_BrokenStorage()), Backend.live);
    });
  });

  test('each backend points at its own project', () {
    expect(Backend.live.url, isNot(Backend.dev.url));
    expect(Backend.live.publishableKey, isNot(Backend.dev.publishableKey));
    expect(Backend.fallback, Backend.live);
  });
}

class _BrokenStorage implements BackendStorage {
  @override
  Future<String?> read() => throw const FormatException('unreadable');

  @override
  Future<void> write(String value) async {}
}
