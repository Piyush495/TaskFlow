import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/task.dart';

class TaskStorage {
  static const _key = 'tasks_v1';
  static const _corruptKey = 'tasks_v1.corrupt';

  Future<List<Task>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      return Task.decodeList(raw);
    } catch (e, st) {
      debugPrint('TaskStorage.load failed: $e\n$st');
      await prefs.setString(_corruptKey, raw);
      await prefs.remove(_key);
      return [];
    }
  }

  Future<void> save(List<Task> tasks) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, Task.encodeList(tasks));
  }
}
