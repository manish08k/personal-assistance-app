import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppInfo {
  AppInfo({required this.package, required this.label, this.icon});
  final String package;
  final String label;
  final Uint8List? icon;
}

class AppLockService {
  static const _channel = MethodChannel('app_lock');
  static const _lockedKey = 'locked_apps';
  static const _notifLockedKey = 'notif_locked_apps';
  static const _pinKey = 'lock_pin';

  static Future<bool> isAccessibilityEnabled() async {
    try {
      return await _channel.invokeMethod<bool>('isAccessibilityEnabled') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openAccessibilitySettings() =>
      _channel.invokeMethod('openAccessibilitySettings');

  static Future<bool> isNotificationListenerEnabled() async {
    try {
      return await _channel.invokeMethod<bool>('isNotificationListenerEnabled') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openNotificationListenerSettings() =>
      _channel.invokeMethod('openNotificationListenerSettings');

  static Future<List<AppInfo>> getInstalledApps() async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('getLaunchableApps') ?? [];
      final apps = raw.map((e) {
        final m = Map<Object?, Object?>.from(e as Map);
        return AppInfo(
          package: m['package'] as String,
          label: m['label'] as String,
          icon: m['icon'] != null ? Uint8List.fromList(List<int>.from(m['icon'] as List)) : null,
        );
      }).toList();
      apps.sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
      return apps;
    } catch (_) {
      return [];
    }
  }

  static Future<Set<String>> getLockedApps() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_lockedKey);
    if (raw == null) return {};
    return (jsonDecode(raw) as List).cast<String>().toSet();
  }

  static Future<Set<String>> getNotifLockedApps() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_notifLockedKey);
    if (raw == null) return {};
    return (jsonDecode(raw) as List).cast<String>().toSet();
  }

  static Future<void> setLockedApps(Set<String> packages) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lockedKey, jsonEncode(packages.toList()));
  }

  static Future<void> setNotifLockedApps(Set<String> packages) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_notifLockedKey, jsonEncode(packages.toList()));
  }

  static Future<void> toggleAppLock(String package, bool locked) async {
    final set = await getLockedApps();
    locked ? set.add(package) : set.remove(package);
    await setLockedApps(set);
  }

  static Future<void> toggleNotifLock(String package, bool locked) async {
    final set = await getNotifLockedApps();
    locked ? set.add(package) : set.remove(package);
    await setNotifLockedApps(set);
  }

  static Future<String?> getPin() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_pinKey);
  }

  static Future<void> setPin(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pinKey, pin);
  }
}
