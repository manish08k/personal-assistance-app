import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'screens/root_screen.dart';
import 'screens/settings_screen.dart';
import 'services/notification_service.dart';
import 'services/home_widget_service.dart';
import 'services/overlay_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService().init();
  await HomeWidgetService.init();
  runApp(const ProviderScope(child: SwiftRemindersApp()));
}

class SwiftRemindersApp extends StatefulWidget {
  const SwiftRemindersApp({super.key});

  @override
  State<SwiftRemindersApp> createState() => _SwiftRemindersAppState();
}

class _SwiftRemindersAppState extends State<SwiftRemindersApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // This is what makes the floating bubble appear the instant you leave
    // the app (home/back/recents) and disappear again once you come back —
    // previously the bubble only ever showed if you manually flipped the
    // Settings switch, so it never followed you out of the app.
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      OverlayService.onAppBackgrounded();
    } else if (state == AppLifecycleState.resumed) {
      OverlayService.onAppForegrounded();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: Colors.blueGrey,
      brightness: Brightness.dark,
    );
    return MaterialApp(
      title: 'Swift Reminders',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: Colors.black,
      ),
      home: const RootScreen(),
      routes: {
        '/settings': (_) => const SettingsScreen(),
      },
    );
  }
}
