import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class WorkoutProgressStore {
  const WorkoutProgressStore();

  String _key(String userId, String sessionId) =>
      'workout_progress:$userId:$sessionId';

  Future<void> save(
    String userId,
    String sessionId,
    Map<String, dynamic> progress,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      _key(userId, sessionId),
      jsonEncode(_jsonSafe(progress)),
    );
    if (!saved) throw StateError('Workout progress could not be cached.');
  }

  Future<Map<String, dynamic>?> load(String userId, String sessionId) async {
    final preferences = await SharedPreferences.getInstance();
    final value = preferences.getString(_key(userId, sessionId));
    if (value == null) return null;
    return Map<String, dynamic>.from(jsonDecode(value) as Map);
  }

  Future<List<Map<String, dynamic>>> loadAll(String userId) async {
    final preferences = await SharedPreferences.getInstance();
    final prefix = 'workout_progress:$userId:';
    final progress = <Map<String, dynamic>>[];
    for (final key in preferences.getKeys().where(
      (key) => key.startsWith(prefix),
    )) {
      final value = preferences.getString(key);
      if (value == null) continue;
      progress.add(Map<String, dynamic>.from(jsonDecode(value) as Map));
    }
    return progress;
  }

  Future<void> remove(String userId, String sessionId) async {
    final preferences = await SharedPreferences.getInstance();
    final removed = await preferences.remove(_key(userId, sessionId));
    if (!removed) {
      final stillExists = preferences.containsKey(_key(userId, sessionId));
      if (stillExists) {
        throw StateError('Finished workout progress could not be cleared.');
      }
    }
  }

  Object? _jsonSafe(Object? value) {
    if (value is DateTime) return value.toUtc().toIso8601String();
    if (value is Map) {
      return {
        for (final entry in value.entries)
          entry.key.toString(): _jsonSafe(entry.value),
      };
    }
    if (value is Iterable) return value.map(_jsonSafe).toList();
    return value;
  }
}
