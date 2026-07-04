import 'package:flutter/material.dart';
import '../services/app_lock_service.dart';

class AppLockScreen extends StatefulWidget {
  const AppLockScreen({super.key});

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen> {
  List<AppInfo> _apps = [];
  Set<String> _locked = {};
  Set<String> _notifLocked = {};
  bool _loading = true;
  bool _accessibilityOn = false;
  bool _notifListenerOn = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final results = await Future.wait([
      AppLockService.getInstalledApps(),
      AppLockService.getLockedApps(),
      AppLockService.getNotifLockedApps(),
      AppLockService.isAccessibilityEnabled(),
      AppLockService.isNotificationListenerEnabled(),
    ]);
    if (!mounted) return;
    setState(() {
      _apps = results[0] as List<AppInfo>;
      _locked = results[1] as Set<String>;
      _notifLocked = results[2] as Set<String>;
      _accessibilityOn = results[3] as bool;
      _notifListenerOn = results[4] as bool;
      _loading = false;
    });
  }

  Future<void> _setPin() async {
    final controller = TextEditingController();
    final pin = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Set lock PIN'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          obscureText: true,
          maxLength: 6,
          decoration: const InputDecoration(hintText: '4-6 digit PIN'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (pin != null && pin.isNotEmpty) {
      await AppLockService.setPin(pin);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN saved')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _apps.where((a) => a.label.toLowerCase().contains(_query.toLowerCase())).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('App Locker')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (!_accessibilityOn || !_notifListenerOn)
                  Container(
                    width: double.infinity,
                    color: Colors.orange.withOpacity(0.15),
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'App Locker needs two permissions to actually block apps:',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        if (!_accessibilityOn)
                          _permRow('Accessibility Service (blocks app opening)', () async {
                            await AppLockService.openAccessibilitySettings();
                            _load();
                          }),
                        if (!_notifListenerOn)
                          _permRow('Notification Access (blocks notifications)', () async {
                            await AppLockService.openNotificationListenerSettings();
                            _load();
                          }),
                      ],
                    ),
                  ),
                ListTile(
                  leading: const Icon(Icons.pin_outlined),
                  title: const Text('Set / change PIN'),
                  onTap: _setPin,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Search apps',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (ctx, i) {
                      final app = filtered[i];
                      final isLocked = _locked.contains(app.package);
                      final isNotifLocked = _notifLocked.contains(app.package);
                      return ListTile(
                        leading: app.icon != null
                            ? Image.memory(app.icon!, width: 36, height: 36)
                            : const Icon(Icons.apps),
                        title: Text(app.label),
                        subtitle: Text(app.package, style: const TextStyle(fontSize: 10)),
                        trailing: Wrap(
                          spacing: 4,
                          children: [
                            IconButton(
                              tooltip: 'Block opening',
                              icon: Icon(
                                isLocked ? Icons.lock : Icons.lock_open,
                                color: isLocked ? Colors.redAccent : Colors.grey,
                              ),
                              onPressed: () async {
                                await AppLockService.toggleAppLock(app.package, !isLocked);
                                setState(() => isLocked ? _locked.remove(app.package) : _locked.add(app.package));
                              },
                            ),
                            IconButton(
                              tooltip: 'Block notifications',
                              icon: Icon(
                                isNotifLocked ? Icons.notifications_off : Icons.notifications_none,
                                color: isNotifLocked ? Colors.redAccent : Colors.grey,
                              ),
                              onPressed: () async {
                                await AppLockService.toggleNotifLock(app.package, !isNotifLocked);
                                setState(() => isNotifLocked
                                    ? _notifLocked.remove(app.package)
                                    : _notifLocked.add(app.package));
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }

  Widget _permRow(String label, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 12))),
          TextButton(onPressed: onTap, child: const Text('Enable')),
        ],
      ),
    );
  }
}
