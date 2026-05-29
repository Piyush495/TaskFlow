import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/fine_settings.dart';

class FineSettingsStorage {
  static const _key = 'fine_settings_v1';

  Future<FineSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return const FineSettings();
    try {
      return FineSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (e, st) {
      debugPrint('FineSettingsStorage.load failed: $e\n$st');
      await prefs.remove(_key);
      return const FineSettings();
    }
  }

  Future<void> save(FineSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(settings.toJson()));
  }
}
