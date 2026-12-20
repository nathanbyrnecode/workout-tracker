import 'package:gym_tracker_app/data/backend.dart';

/// Keeps the saved backend in memory.
class MemoryBackendStorage implements BackendStorage {
  MemoryBackendStorage([this.value]);

  String? value;
  int writes = 0;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async {
    writes++;
    this.value = value;
  }
}

/// Records the backends Supabase was asked to connect to. With [fail] set,
/// connecting throws.
class FakeBackendConnector {
  final List<Backend> connected = [];
  bool fail = false;

  Future<void> call(Backend backend) async {
    if (fail) {
      throw StateError('Could not connect');
    }
    connected.add(backend);
  }
}
