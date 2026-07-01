import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OverlayService {
  static const _xKey = 'bubble_x';
  static const _yKey = 'bubble_y';

  static Future<bool> hasPermission() => FlutterOverlayWindow.isPermissionGranted();

  static Future<void> requestPermission() => FlutterOverlayWindow.requestPermission();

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
