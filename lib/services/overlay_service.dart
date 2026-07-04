import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OverlayService {
  static const _xKey = 'bubble_x';
  static const _yKey = 'bubble_y';
  static const _enabledKey = 'bubble_enabled';

  static Future<bool> hasPermission() => FlutterOverlayWindow.isPermissionGranted();

  static Future<void> requestPermission() => FlutterOverlayWindow.requestPermission();

  static Future<bool> isEnabledPref() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_enabledKey) ?? true;
  }

  static Future<void> setEnabledPref(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, v);
    if (!v) await closeBubble();
  }

  /// Call this from app lifecycle: shows the bubble the moment the app goes
  /// to background (so it's there the instant you hit "back"/home), and
  /// hides it again once you reopen the app. No-op if the user turned the
  /// bubble off in Settings, or if overlay permission hasn't been granted
  /// (won't spam the permission prompt from a lifecycle callback).
  static Future<void> onAppBackgrounded() async {
    if (!await isEnabledPref()) return;
    if (!await hasPermission()) return;
    await showBubble();
  }

  static Future<void> onAppForegrounded() async {
    await closeBubble();
  }

  static Future<void> showBubble() async {
    final granted = await hasPermission();
    if (!granted) {
      await requestPermission();
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final x = prefs.getInt(_xKey) ?? 0;
    final y = prefs.getInt(_yKey) ?? 300;

    await FlutterOverlayWindow.showOverlay(
      height: 120,
      width: 120,
      alignment: OverlayAlignment.topLeft,
      positionGravity: PositionGravity.auto,
      startPosition: OverlayPosition(x.toDouble(), y.toDouble()),
      enableDrag: true,
      flag: OverlayFlag.defaultFlag,
    );
  }

  static Future<void> closeBubble() => FlutterOverlayWindow.closeOverlay();

  static Future<void> savePosition(double x, double y) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_xKey, x.toInt());
    await prefs.setInt(_yKey, y.toInt());
  }

  static Future<void> shareToOverlay(Map<String, dynamic> data) =>
      FlutterOverlayWindow.shareData(data);
}
