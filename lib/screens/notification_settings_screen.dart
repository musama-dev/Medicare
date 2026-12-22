import 'package:flutter/material.dart';
import 'app_widgets.dart';

class NotificationPreferences {
  bool oneSignalPush = true;
  bool medicine = true;
  bool missedAlerts = true;
  bool family = true;
  bool health = true;

  bool get masterEnabled => oneSignalPush && (medicine || missedAlerts || family || health);

  void setAll(bool value) {
    oneSignalPush = value;
    medicine = value;
    missedAlerts = value;
    family = value;
    health = value;
  }
}

class NotificationSettingsScreen extends StatefulWidget {
  static final NotificationPreferences preferences = NotificationPreferences();

  const NotificationSettingsScreen({super.key});

  static void showInAppNotification(
    BuildContext context, {
    required String message,
    bool enabled = true,
  }) {
    if (!enabled) return;
    showAppSnack(
      context,
      message: message,
      icon: Icons.notifications_active_rounded,
      iconColor: AppColors.blue,
    );
  }

  @override
  State<NotificationSettingsScreen> createState() => _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends State<NotificationSettingsScreen> {
  NotificationPreferences get _prefs => NotificationSettingsScreen.preferences;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: appBar(context, 'Notification Preferences'),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            _PrefTile(
              icon: Icons.notifications_active_rounded,
              title: 'OneSignal Push Notifications',
              subtitle: 'Receive real-time push alerts on this device',
              value: _prefs.oneSignalPush,
              onChanged: (v) => setState(() => _prefs.setAll(v)),
            ),
            const SizedBox(height: 12),
            _PrefTile(
              icon: Icons.medication_rounded,
              title: 'Medicine Reminders',
              subtitle: 'Alerts when scheduled doses are due',
              value: _prefs.medicine,
              onChanged: (v) => setState(() => _prefs.medicine = v),
            ),
            const SizedBox(height: 12),
            _PrefTile(
              icon: Icons.warning_amber_rounded,
              title: 'Missed Dose Alerts',
              subtitle: 'Follow-up push alerts for missed medications',
              value: _prefs.missedAlerts,
              onChanged: (v) => setState(() => _prefs.missedAlerts = v),
            ),
            const SizedBox(height: 12),
            _PrefTile(
              icon: Icons.groups_rounded,
              title: 'Family Care Updates',
              subtitle: 'Shared reminders and caregiver activity',
              value: _prefs.family,
              onChanged: (v) => setState(() => _prefs.family = v),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrefTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _PrefTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: appCardDecoration(),
      child: Row(
        children: [
          CircleAvatar(
            radius: 21,
            backgroundColor: AppColors.blueSoft,
            child: Icon(icon, color: AppColors.blue, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(subtitle, style: const TextStyle(color: AppColors.grey, fontSize: 13)),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: Colors.white,
            activeTrackColor: AppColors.blue,
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: const Color(0xFFCBD5E1),
            trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
          ),
        ],
      ),
    );
  }
}
