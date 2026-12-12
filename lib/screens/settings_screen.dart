import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/sms_service.dart';

/// Settings: switch on SMS-based expense suggestions.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  static const SmsService _smsService = SmsService();

  SmsStatus _status = SmsStatus.off;
  bool _loading = true;
  bool _busy = false;
  bool _enableFailed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Refresh when coming back from the system app-settings page.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    try {
      final status = await _smsService.getStatus();
      if (!mounted) return;
      setState(() {
        _status = status;
        _loading = false;
        if (status.enabled) _enableFailed = false;
      });
    } on PlatformException {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _toggle(bool value) async {
    setState(() => _busy = true);
    try {
      final status =
          value ? await _smsService.enable() : await _smsService.disable();
      if (!mounted) return;
      setState(() {
        _status = status;
        _enableFailed = value && !status.enabled;
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not change the setting: ${e.message ?? e.code}')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendTest() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _smsService.sendTestNotification();
    } on PlatformException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not send test: ${e.message ?? e.code}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: SwitchListTile(
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      secondary: Icon(Icons.sms_rounded, color: scheme.primary),
                      title: const Text('Detect expenses from SMS'),
                      subtitle: const Text(
                        'Get a notification when a bank, UPI or card debit SMS '
                        'arrives, then add it in one tap.',
                      ),
                      value: _status.enabled,
                      onChanged: !_smsService.isSupported || _busy ? null : _toggle,
                    ),
                  ),
                  if (!_smsService.isSupported)
                    _InfoCard(
                      icon: Icons.info_outline_rounded,
                      color: scheme.secondaryContainer,
                      textColor: scheme.onSecondaryContainer,
                      text: 'SMS detection is only available on Android.',
                    ),
                  if (_enableFailed) ...[
                    const SizedBox(height: 16),
                    _InfoCard(
                      icon: Icons.warning_amber_rounded,
                      color: scheme.errorContainer,
                      textColor: scheme.onErrorContainer,
                      text: _status.smsGranted
                          ? 'Notifications are turned off for this app. Allow '
                              'notifications in the app settings, then switch '
                              'this on again.'
                          : 'SMS permission was not granted. If you installed '
                              'the app from an APK, Android may block it: open '
                              'the app settings, tap the ⋮ menu and choose '
                              '"Allow restricted settings", then allow SMS '
                              'under Permissions.',
                      action: TextButton(
                        onPressed: _smsService.openAppSettings,
                        child: const Text('Open app settings'),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  Text('How it works',
                      style: textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  const _Bullet('When a debit SMS arrives, you get an "Add this expense?" notification.'),
                  const _Bullet('Tap it: the amount is already filled in. You choose the title, category, payment method and notes.'),
                  const _Bullet('Only the amount is read. The SMS is not saved or uploaded, and nothing leaves your phone.'),
                  const _Bullet('Messages from phone numbers (friends) and non-debit messages (OTPs, credits, refunds) are ignored.'),
                  if (_status.enabled) ...[
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: _sendTest,
                      icon: const Icon(Icons.notifications_active_rounded),
                      label: const Text('Send a test notification'),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.color,
    required this.textColor,
    required this.text,
    this.action,
  });

  final IconData icon;
  final Color color;
  final Color textColor;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: textColor),
              const SizedBox(width: 12),
              Expanded(
                child: Text(text, style: TextStyle(color: textColor)),
              ),
            ],
          ),
          if (action != null)
            Align(alignment: Alignment.centerRight, child: action),
        ],
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('•  '),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
