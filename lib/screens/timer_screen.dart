import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class TimerScreen extends StatefulWidget {
  const TimerScreen({super.key});
  @override
  State<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends State<TimerScreen> {
  // --- Stopwatch ---
  // Uses dart:core's Stopwatch (a real wall-clock timer) as the source of
  // truth and just repaints from it periodically, instead of incrementing a
  // counter by exactly 1 second on every tick. The old approach would drift
  // out of sync with real time whenever a tick fired late (e.g. while the
  // app was backgrounded), since missed/delayed ticks were never made up.
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _stopwatchTicker;
  Duration _stopwatchDisplay = Duration.zero;

  // --- Countdown ---
  // Same fix: remaining time is derived from a fixed end DateTime rather
  // than counted down tick by tick, so it stays accurate.
  Duration _countdownSet = const Duration(minutes: 5);
  Duration _countdownRemaining = const Duration(minutes: 5);
  DateTime? _countdownEndAt;
  Timer? _countdownTicker;
  bool _countdownRunning = false;
  bool _countdownPaused = false;

  void _toggleStopwatch() {
    if (_stopwatch.isRunning) {
      _stopwatch.stop();
      _stopwatchTicker?.cancel();
      setState(() => _stopwatchDisplay = _stopwatch.elapsed);
      return;
    }
    _stopwatch.start();
    _stopwatchTicker = Timer.periodic(const Duration(milliseconds: 200), (_) {
      setState(() => _stopwatchDisplay = _stopwatch.elapsed);
    });
    setState(() {});
  }

  void _resetStopwatch() {
    _stopwatchTicker?.cancel();
    _stopwatch
      ..stop()
      ..reset();
    setState(() => _stopwatchDisplay = Duration.zero);
  }

  void _toggleCountdown() {
    if (_countdownRunning) {
      _countdownTicker?.cancel();
      setState(() {
        _countdownRunning = false;
        _countdownPaused = true;
      });
      return;
    }
    final remaining = _countdownPaused ? _countdownRemaining : _countdownSet;
    if (remaining <= Duration.zero) return;
    _countdownEndAt = DateTime.now().add(remaining);
    _countdownTicker = Timer.periodic(const Duration(milliseconds: 250), (_) => _tickCountdown());
    setState(() {
      _countdownRunning = true;
      _countdownPaused = false;
      _countdownRemaining = remaining;
    });
  }

  void _tickCountdown() {
    final endAt = _countdownEndAt;
    if (endAt == null) return;
    final remaining = endAt.difference(DateTime.now());
    if (remaining <= Duration.zero) {
      _countdownTicker?.cancel();
      setState(() {
        _countdownRemaining = Duration.zero;
        _countdownRunning = false;
        _countdownPaused = false;
      });
      _onCountdownFinished();
      return;
    }
    setState(() => _countdownRemaining = remaining);
  }

  void _onCountdownFinished() {
    SystemSound.play(SystemSoundType.alert);
    HapticFeedback.vibrate();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Time's up")),
    );
  }

  void _resetCountdown() {
    _countdownTicker?.cancel();
    setState(() {
      _countdownRunning = false;
      _countdownPaused = false;
      _countdownRemaining = _countdownSet;
    });
  }

  Future<void> _editCountdownDuration() async {
    if (_countdownRunning) return;
    final ctrl = TextEditingController(text: _countdownSet.inMinutes.toString());
    final minutes = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Set minutes'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Minutes'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, int.tryParse(ctrl.text)),
            child: const Text('Set'),
          ),
        ],
      ),
    );
    if (minutes != null && minutes > 0) {
      setState(() {
        _countdownSet = Duration(minutes: minutes);
        _countdownRemaining = _countdownSet;
        _countdownPaused = false;
      });
    }
  }

  String _fmt(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    return h > 0 ? '${two(h)}:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  }

  @override
  void dispose() {
    _stopwatchTicker?.cancel();
    _countdownTicker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Timer')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _card(
            title: 'Stopwatch',
            value: _fmt(_stopwatchDisplay),
            running: _stopwatch.isRunning,
            onToggle: _toggleStopwatch,
            onReset: _resetStopwatch,
          ),
          const SizedBox(height: 16),
          _card(
            title: 'Countdown',
            value: _fmt(_countdownRemaining),
            running: _countdownRunning,
            onToggle: _toggleCountdown,
            onReset: _resetCountdown,
            onValueTap: _countdownRunning ? null : _editCountdownDuration,
          ),
        ],
      ),
    );
  }

  Widget _card({
    required String title,
    required String value,
    required bool running,
    required VoidCallback onToggle,
    required VoidCallback onReset,
    VoidCallback? onValueTap,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(title, style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: onValueTap,
            child: Text(value, style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold)),
          ),
          if (onValueTap != null)
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Text('Tap to set', style: TextStyle(fontSize: 11, color: Colors.grey)),
            ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: onToggle,
                icon: Icon(running ? Icons.pause : Icons.play_arrow),
                label: Text(running ? 'Pause' : 'Start'),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(onPressed: onReset, icon: const Icon(Icons.refresh), label: const Text('Reset')),
            ],
          ),
        ],
      ),
    );
  }
}
