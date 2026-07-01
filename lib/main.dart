import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'screens/root_screen.dart';
import 'screens/settings_screen.dart';
import 'services/notification_service.dart';
import 'services/home_widget_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService().init();
  await HomeWidgetService.init();
  runApp(const ProviderScope(child: SwiftRemindersApp()));
}

class SwiftRemindersApp extends StatelessWidget {
  const SwiftRemindersApp({super.key});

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
