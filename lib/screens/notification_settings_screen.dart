import 'package:flutter/material.dart';
import 'package:get_storage/get_storage.dart';
import '../services/firestore_service.dart';
import '../services/notification_service.dart';
import '../services/onesignal_service.dart';
import 'app_widgets.dart';

class NotificationPreferences {
  static const String _storageKey = 'notification_preferences';

  bool oneSignalPush;
  bool medicine;
  bool missedAlerts;
  bool family;
  bool health;
  int leadTimeMinutes;

  NotificationPreferences({
    this.oneSignalPush = true,
    this.medicine = true,
    this.missedAlerts = true,
    this.family = true,
    this.health = true,
    this.leadTimeMinutes = 10,
  });

  bool get masterEnabled =>
      oneSignalPush && (medicine || missedAlerts || family || health);

  void load() {
    try {
      final raw = GetStorage().read(_storageKey);
      if (raw is Map) {
        oneSignalPush = (raw['oneSignalPush'] as bool?) ?? true;
        medicine = (raw['medicine'] as bool?) ?? true;
        missedAlerts = (raw['missedAlerts'] as bool?) ?? true;
        family = (raw['family'] as bool?) ?? true;
        health = (raw['health'] as bool?) ?? true;
        leadTimeMinutes = (raw['leadTimeMinutes'] as int?) ?? 10;
      }
    } catch (_) {}
  }

  void save() {
    final payload = {
      'oneSignalPush': oneSignalPush,
      'medicine': medicine,
      'missedAlerts': missedAlerts,
      'family': family,
      'health': health,
      'leadTimeMinutes': leadTimeMinutes,
    };
    try {
      GetStorage().write(_storageKey, payload);
      FirestoreService.instance.saveUserSettings({
        'notificationPreferences': payload,
      });
    } catch (_) {}
  }

  void setAll(bool value) {
    oneSignalPush = value;
    medicine = value;
    missedAlerts = value;
    family = value;
    health = value;
    save();
  }
}

class NotificationSettingsScreen extends StatefulWidget {
  static final NotificationPreferences preferences =
      NotificationPreferences()..load();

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
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  static const _leadTimes = [5, 10, 15, 30];

  NotificationPreferences get _prefs => NotificationSettingsScreen.preferences;

  @override
  void initState() {
    super.initState();
    _prefs.load();
  }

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
              icon: Icons.notifications_active_outlined,
              iconColor: AppColors.blue,
              iconBg: AppColors.blueSoft,
              title: 'OneSignal Push Notifications',
              subtitle: 'Master switch for all mobile push alerts',
              value: _prefs.oneSignalPush,
              onChanged: (v) {
                setState(() => _prefs.setAll(v));
                OneSignalService().setPushEnabled(v);
              },
            ),
            const SizedBox(height: 12),
            _PrefTile(
              icon: Icons.alarm_rounded,
              iconColor: AppColors.green,
              iconBg: AppColors.greenSoft,
              title: 'Medicine Reminders',
              subtitle:
                  'Alert ${_prefs.leadTimeMinutes} minutes before scheduled doses',
              value: _prefs.medicine,
              onChanged: (v) => setState(() {
                _prefs.medicine = v;
                _prefs.save();
              }),
            ),
            const SizedBox(height: 12),
            _PrefTile(
              icon: Icons.notification_important_outlined,
              iconColor: AppColors.error,
              iconBg: AppColors.errorSoft,
              title: 'Missed Dose Alerts',
              subtitle: 'Follow-up reminder if a dose is overdue',
              value: _prefs.missedAlerts,
              onChanged: (v) => setState(() {
                _prefs.missedAlerts = v;
                _prefs.save();
              }),
            ),
            const SizedBox(height: 12),
            _PrefTile(
              icon: Icons.groups_outlined,
              iconColor: AppColors.blue,
              iconBg: AppColors.blueSoft,
              title: 'Family Care Updates',
              subtitle: 'Caregiver activity and shared schedule changes',
              value: _prefs.family,
              onChanged: (v) => setState(() {
                _prefs.family = v;
                _prefs.save();
              }),
            ),
            const SizedBox(height: 12),

            // Reminder Lead Time Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: appCardDecoration(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.warningSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.schedule_rounded,
                          color: AppColors.warning,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Reminder Lead Time',
                              style: TextStyle(
                                color: AppColors.navy,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'How early to notify before each dose',
                              style: TextStyle(
                                color: AppColors.grey,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      for (final mins in _leadTimes) ...[
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() {
                              _prefs.leadTimeMinutes = mins;
                              _prefs.save();
                            }),
                            child: Container(
                              margin: EdgeInsets.only(
                                right: mins == _leadTimes.last ? 0 : 8,
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: _prefs.leadTimeMinutes == mins
                                    ? AppColors.blue
                                    : AppColors.bg,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: _prefs.leadTimeMinutes == mins
                                      ? AppColors.blue
                                      : AppColors.border,
                                ),
                              ),
                              child: Text(
                                '$mins min',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: _prefs.leadTimeMinutes == mins
                                      ? Colors.white
                                      : AppColors.navy,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 50,
              child: OutlinedButton.icon(
                onPressed: () async {
                  final granted =
                      await NotificationService().ensurePermissions();
                  if (!granted) {
                    if (!context.mounted) return;
                    showAppSnack(
                      context,
                      message:
                          'Please allow Notifications in Android Settings for MediCare',
                      backgroundColor: AppColors.error,
                      icon: Icons.notifications_off_rounded,
                      iconColor: Colors.white,
                    );
                    return;
                  }
                  final meds = await FirestoreService.instance.getMedicines();
                  await NotificationService().showTestMedicineAlarm(
                    sample: meds.isNotEmpty ? meds.first : null,
                  );
                  if (!context.mounted) return;
                  showAppSnack(
                    context,
                    message: 'Test Medicine Alarm triggered with alarm tune',
                    icon: Icons.alarm_on_rounded,
                    iconColor: AppColors.blue,
                  );
                },
                icon: const Icon(
                  Icons.alarm_on_rounded,
                  color: AppColors.blue,
                  size: 20,
                ),
                label: const Text(
                  'Test Medicine Alarm & Tune',
                  style: TextStyle(
                    color: AppColors.blue,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  backgroundColor: AppColors.card,
                  side: const BorderSide(color: AppColors.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrefTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _PrefTile({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: appCardDecoration(),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppColors.grey,
                    fontSize: 12.5,
                  ),
                ),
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
            trackOutlineColor:
                const WidgetStatePropertyAll(Colors.transparent),
          ),
        ],
      ),
    );
  }
}
