import 'package:flutter/material.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';

// Separate entrypoint required by flutter_overlay_window plugin.
@pragma('vm:entry-point')
void overlayMain() {
  runApp(const OverlayApp());
}

class OverlayApp extends StatefulWidget {
  const OverlayApp({super.key});
  @override
  State<OverlayApp> createState() => _OverlayAppState();
}

class _OverlayAppState extends State<OverlayApp> {
  bool expanded = false;
  Map<String, dynamic>? data;

  @override
  void initState() {
    super.initState();
    FlutterOverlayWindow.overlayListener.listen((event) {
      if (event is Map) setState(() => data = Map<String, dynamic>.from(event));
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: Scaffold(
        backgroundColor: Colors.transparent,
        body: GestureDetector(
          onTap: () => setState(() => expanded = !expanded),
          child: expanded ? const _QuickPanel() : const _Bubble(),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble();
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 56,
      height: 56,
      decoration: const BoxDecoration(
        color: Colors.black87,
        shape: BoxShape.circle,
      ),
      child: const Icon(Icons.notifications_active, color: Colors.white, size: 26),
    );
  }
}

class _QuickPanel extends StatelessWidget {
  const _QuickPanel();
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 280,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[900],
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Next reminder', style: TextStyle(color: Colors.white70, fontSize: 12)),
          const SizedBox(height: 4),
          const Text('—', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _action(Icons.add_task, 'Add'),
              _action(Icons.note_add, 'Notes'),
              _action(Icons.mic, 'Voice'),
              _action(Icons.check, 'Done'),
              _action(Icons.snooze, 'Snooze'),
              _action(Icons.timer, 'Timer'),
              _action(Icons.open_in_full, 'Open App'),
              _action(Icons.close, 'Close', onTap: () => FlutterOverlayWindow.closeOverlay()),
            ],
          ),
        ],
      ),
    );
  }

  Widget _action(IconData icon, String label, {VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap ?? () {},
      child: Column(
        children: [
          CircleAvatar(backgroundColor: Colors.grey[800], child: Icon(icon, color: Colors.white, size: 18)),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10)),
        ],
      ),
    );
  }
}
