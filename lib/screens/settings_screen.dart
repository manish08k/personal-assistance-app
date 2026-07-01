import 'package:flutter/material.dart';
import '../services/overlay_service.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          SwitchListTile(
            title: const Text('Floating Bubble'),
            subtitle: const Text('Show quick-access bubble over other apps'),
            value: true,
            onChanged: (v) async {
              if (v) {
                await OverlayService.showBubble();
              } else {
                await OverlayService.closeBubble();
              }
            },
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
