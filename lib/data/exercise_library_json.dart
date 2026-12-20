import 'package:gym_tracker_app/data/exercise_library.dart';
import 'package:gym_tracker_app/models/cardio_timer.dart';
import 'package:gym_tracker_app/models/library_exercise.dart';

/// The device's copy of the exercise library, and its rows on the server.

const _version = 1;

String _encodeTime(DateTime time) => time.toUtc().toIso8601String();

DateTime _time(Object? value) => DateTime.parse(value as String).toLocal();

/// What `save_library_exercises` takes for one entry.
Map<String, dynamic> libraryRow(LibraryExercise entry) => {
      'id': entry.id,
      'name': entry.name,
      'type': entry.type.name,
      'created_at': _encodeTime(entry.createdAt),
      'last_used_at': _encodeTime(entry.lastUsedAt),
    };

/// An `exercise_library` row.
LibraryExercise mapLibraryRow(Map<String, dynamic> row) => LibraryExercise(
      id: row['id'] as String,
      name: row['name'] as String,
      type: ExerciseType.fromName(row['type']),
      createdAt: _time(row['created_at']),
      lastUsedAt: _time(row['last_used_at']),
    );

Map<String, dynamic> encodeLibrary(
  List<LibraryExercise> exercises, {
  required String userId,
}) =>
    {
      'version': _version,
      'user_id': userId,
      'exercises': [
        for (final entry in exercises)
          {
            ...libraryRow(entry),
            'synced': entry.synced,
            if (entry.lastTime case final time?)
              'last_time': {
                'at': _encodeTime(time.at),
                'sets': time.sets,
                'top_kg': time.topKg,
                'active_ms': time.activeTime.inMilliseconds,
              },
          },
      ],
    };

/// Throws [FormatException] for a file from a version it does not know.
List<LibraryExercise> decodeLibrary(Map<String, dynamic> json) {
  if (json['version'] != _version) {
    throw FormatException('Unknown library version: ${json['version']}');
  }
  return [
    for (final row in (json['exercises'] as List).cast<Map<String, dynamic>>())
      _decodeEntry(row),
  ];
}

LibraryExercise _decodeEntry(Map<String, dynamic> row) {
  final entry = mapLibraryRow(row);
  final time = row['last_time'] as Map<String, dynamic>?;
  return LibraryExercise(
    id: entry.id,
    name: entry.name,
    type: entry.type,
    createdAt: entry.createdAt,
    lastUsedAt: entry.lastUsedAt,
    synced: row['synced'] as bool,
    lastTime: time == null
        ? null
        : LastTime(
            at: _time(time['at']),
            sets: (time['sets'] as num).toInt(),
            topKg: (time['top_kg'] as num).toDouble(),
            activeTime:
                Duration(milliseconds: (time['active_ms'] as num).toInt()),
          ),
  );
}

/// The library after fetching [server]'s copy.
///
/// The server's entry wins, ID included, when both have a name under the same
/// type: two phones may have created it while offline. An entry the server
/// does not have yet is kept, as is a use it has not heard about. One that
/// was synced before and is no longer there is dropped.
List<LibraryExercise> mergeLibrary({
  required List<LibraryExercise> local,
  required List<LibraryExercise> server,
}) {
  (ExerciseType, String) key(LibraryExercise entry) =>
      (entry.type, exerciseNameKey(entry.name));
  final localByKey = {for (final entry in local) key(entry): entry};
  final serverKeys = {for (final entry in server) key(entry)};
  LibraryExercise merged(LibraryExercise theirs) {
    final ours = localByKey[key(theirs)];
    if (ours == null) {
      return theirs;
    }
    final result = !ours.synced && ours.lastUsedAt.isAfter(theirs.lastUsedAt)
        ? theirs.used(ours.lastUsedAt)
        : theirs;
    return result.withLastTime(ours.lastTime);
  }

  return [
    for (final entry in server) merged(entry),
    for (final entry in local)
      if (!entry.synced && !serverKeys.contains(key(entry))) entry,
  ];
}
