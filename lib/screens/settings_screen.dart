import 'package:flutter/material.dart';
import '../services/overlay_service.dart';
import 'app_lock_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _bubbleOn = true;

  @override
  void initState() {
    super.initState();
    OverlayService.isEnabledPref().then((v) {
      if (mounted) setState(() => _bubbleOn = v);
    });
  }

  Future<void> _toggleBubble(bool v) async {
    if (v) {
      final granted = await OverlayService.hasPermission();
      if (!granted) {
        await OverlayService.requestPermission();
        // User has to flip the switch again after granting — Android
        // returns to the app but doesn't tell us the result synchronously.
        return;
      }
    }
    await OverlayService.setEnabledPref(v);
    setState(() => _bubbleOn = v);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          SwitchListTile(
            title: const Text('Floating Bubble'),
            subtitle: const Text('Show quick-access bubble over other apps when you leave'),
            value: _bubbleOn,
            onChanged: _toggleBubble,
          ),
          ListTile(
            title: const Text('App Locker'),
            subtitle: const Text('Lock apps behind a PIN and block their notifications'),
            leading: const Icon(Icons.lock_outline),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AppLockScreen()),
            ),
          ),
          ListTile(
            title: const Text('Backup & Restore'),
            leading: const Icon(Icons.backup),
            onTap: () {},
          ),
          ListTile(
            title: const Text('Dark / Light Mode'),
            leading: const Icon(Icons.brightness_6),
            onTap: () {},
          ),
          ListTile(
            title: const Text('Default Alarm Tone'),
            leading: const Icon(Icons.music_note),
            onTap: () {},
          ),
        ],
      ),
    );
  }
}
