import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/profile.dart';
import '../models/settings.dart';

/// Profiles and settings live on this device only (shared_preferences). Nothing is sent anywhere.
class Storage {
  Storage(this._p);
  final SharedPreferences _p;

  static Future<Storage> open() async => Storage(await SharedPreferences.getInstance());

  List<Profile> loadProfiles() {
    final raw = _p.getString('profiles');
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List).map((e) => Profile.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (_) {
      return []; // a damaged list must not stop the app from opening
    }
  }

  Future<void> saveProfiles(List<Profile> list) => _p.setString('profiles', jsonEncode(list.map((p) => p.toJson()).toList()));

  AppSettings loadSettings() {
    final raw = _p.getString('settings');
    if (raw == null) return AppSettings();
    try {
      return AppSettings.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
    } catch (_) {
      return AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings s) => _p.setString('settings', jsonEncode(s.toJson()));
}
