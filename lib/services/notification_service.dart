import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../models/medicine_models.dart';
import '../screens/app_widgets.dart';
import '../screens/medicine_details_screen.dart';
import '../screens/notification_settings_screen.dart';
import 'firestore_service.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  static const String actionMarkTaken = 'mark_taken';
  static const String actionSnooze10 = 'snooze_10';

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;

  Future<void> initNotification() async {
    if (_isInitialized) return;

    tz.initializeTimeZones();

    const AndroidInitializationSettings androidInitializationSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings iosInitializationSettings =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const InitializationSettings initializationSettings =
        InitializationSettings(
      android: androidInitializationSettings,
      iOS: iosInitializationSettings,
    );

    await _notificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: _handleNotificationResponse,
    );

    final androidImplementation =
        _notificationsPlugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    if (androidImplementation != null) {
      await androidImplementation.requestNotificationsPermission();
      await androidImplementation.requestExactAlarmsPermission();
    }

    _isInitialized = true;
  }

  Future<void> _handleNotificationResponse(
    NotificationResponse details,
  ) async {
    final rawPayload = details.payload;
    if (rawPayload == null || rawPayload.isEmpty) return;

    Map<String, dynamic> data = {};
    try {
      final decoded = jsonDecode(rawPayload);
      if (decoded is Map) {
        data = Map<String, dynamic>.from(decoded);
      }
    } catch (_) {
      data = {'medicineId': rawPayload};
    }

    final medicineId = (data['medicineId'] as String?) ?? '';
    if (medicineId.isEmpty) return;

    if (details.actionId == actionSnooze10) {
      final snoozeTime = DateTime.now().add(const Duration(minutes: 10));
      final snoozeId = ('snooze_$medicineId').hashCode.abs() % 100000;
      await scheduleNotification(
        id: snoozeId,
        title: (data['title'] as String?) ?? 'Snoozed Medicine Alarm',
        body: (data['body'] as String?) ?? 'Time to take your medicine',
        scheduledDate: snoozeTime,
        payload: rawPayload,
      );
      return;
    }

    try {
      final meds = await FirestoreService.instance.getMedicines();
      final med = meds.where((m) => m.id == medicineId).firstOrNull;
      if (med == null) return;

      if (details.actionId == actionMarkTaken) {
        final updated = med.copyWith(status: 'Taken');
        await FirestoreService.instance.saveMedicine(updated);
        await cancelMedicineAlarms(medicineId);
        await FirestoreService.instance.logMedicineHistory(
          medicine: updated,
          status: 'Taken',
        );
        Get.snackbar(
          'Dose Logged ✓',
          '${med.name} marked as taken',
          snackPosition: SnackPosition.TOP,
        );
        return;
      }

      // Notification body tapped -> open Medicine Schedule & Details
      Get.to(() => MedicineDetailsScreen(medicine: med));
    } catch (e) {
      debugPrint('Error handling notification response: $e');
    }
  }

  NotificationDetails _notificationDetails({
    String? title,
    String? bigText,
    bool insistentAlarm = true,
  }) {
    final style = (bigText != null && bigText.isNotEmpty)
        ? BigTextStyleInformation(
            bigText,
            contentTitle: title,
            summaryText: 'MediCare Medicine Alarm',
          )
        : null;

    return NotificationDetails(
      android: AndroidNotificationDetails(
        'medicine_alarm_tune_channel',
        'Medicine Alarms (With Tune)',
        channelDescription:
            'Insistent alarm ringtone & full-screen alerts for scheduled medicines',
        importance: Importance.max,
        priority: Priority.max,
        color: AppColors.blue,
        ticker: 'MediCare Medicine Alarm',
        playSound: true,
        sound: const UriAndroidNotificationSound(
          'content://settings/system/alarm_alert',
        ),
        enableVibration: true,
        vibrationPattern: Int64List.fromList(<int>[0, 600, 300, 600, 300, 800]),
        additionalFlags:
            insistentAlarm ? Int32List.fromList(<int>[4]) : null, // FLAG_INSISTENT
        fullScreenIntent: true,
        category: AndroidNotificationCategory.alarm,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        styleInformation: style,
        actions: const [
          AndroidNotificationAction(
            actionMarkTaken,
            '✓ Mark Taken',
            showsUserInterface: true,
            cancelNotification: true,
          ),
          AndroidNotificationAction(
            actionSnooze10,
            '⏰ Snooze 10m',
            showsUserInterface: false,
            cancelNotification: true,
          ),
        ],
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        interruptionLevel: InterruptionLevel.timeSensitive,
      ),
    );
  }

  NotificationDetails _quietUpdateDetails({
    String? title,
    String? bigText,
  }) {
    final style = (bigText != null && bigText.isNotEmpty)
        ? BigTextStyleInformation(
            bigText,
            contentTitle: title,
            summaryText: 'MediCare Update',
          )
        : null;

    return NotificationDetails(
      android: AndroidNotificationDetails(
        'medicine_updates_channel',
        'Medicine & Care Updates',
        channelDescription:
            'Missed dose check-ins and family care sync notifications',
        importance: Importance.high,
        priority: Priority.high,
        color: AppColors.blue,
        playSound: true,
        enableVibration: true,
        styleInformation: style,
        actions: const [
          AndroidNotificationAction(
            actionMarkTaken,
            '✓ Mark Taken',
            showsUserInterface: true,
            cancelNotification: true,
          ),
        ],
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );
  }

  Future<void> showUsefulUpdateNotification({
    required String title,
    required String body,
    String? medicineId,
  }) async {
    if (kIsWeb) return;
    await initNotification();
    final id = ('update_${medicineId ?? title}').hashCode.abs() % 100000;
    await _notificationsPlugin.show(
      id,
      title,
      body,
      _quietUpdateDetails(title: title, bigText: body),
      payload: medicineId != null ? jsonEncode({'medicineId': medicineId}) : null,
    );
  }

  String buildRichAlarmBody(MedicineReminder item, String timeLabel) {
    final lines = <String>[
      'Medicine: ${item.name}',
      'Dosage: ${item.dosage} (${item.type})',
      'Scheduled: $timeLabel',
      'For: ${item.familyMemberName ?? 'Myself'}',
    ];
    if (item.instructions != null && item.instructions!.trim().isNotEmpty) {
      lines.add('How to take: ${item.instructions!.trim()}');
    }
    return lines.join('\n');
  }

  Future<void> scheduleMedicineAlarms(MedicineReminder item) async {
    if (kIsWeb) return;
    final prefs = NotificationSettingsScreen.preferences;
    if (!prefs.medicine || item.status == 'Taken') return;

    final times =
        item.reminderTimes.isNotEmpty ? item.reminderTimes : [item.time];
    final leadMinutes = prefs.leadTimeMinutes;
    final now = DateTime.now();
    final repeatComponent = item.frequency == 'Daily'
        ? DateTimeComponents.time
        : (item.frequency == 'Weekly'
            ? DateTimeComponents.dayOfWeekAndTime
            : null);

    for (var i = 0; i < times.length; i++) {
      final parsed = MedicineReminder.parseTimeString(times[i]);
      var target = DateTime(
        now.year,
        now.month,
        now.day,
        parsed.hour,
        parsed.minute,
      ).subtract(Duration(minutes: leadMinutes));
      if (!target.isAfter(now)) {
        target = target.add(const Duration(days: 1));
      }

      final title = '💊 Medicine Alarm: ${item.name}';
      final body = buildRichAlarmBody(item, times[i]);
      final payload = jsonEncode({
        'medicineId': item.id,
        'time': times[i],
        'title': title,
        'body': body,
      });

      final notifId = ('${item.id}_$i').hashCode.abs() % 100000;
      await scheduleNotification(
        id: notifId,
        title: title,
        body: body,
        scheduledDate: target,
        payload: payload,
        matchDateTimeComponents: repeatComponent,
      );

      // Schedule polite 30-min Missed Dose follow-up check if enabled
      if (prefs.missedAlerts) {
        final missedTime = target.add(Duration(minutes: leadMinutes + 30));
        final missedId = ('missed_${item.id}_$i').hashCode.abs() % 100000;
        await scheduleNotification(
          id: missedId,
          title: '⏰ Missed Dose Check: ${item.name}',
          body:
              'Did you take ${item.dosage} of ${item.name} scheduled at ${times[i]}? Tap ✓ Mark Taken to log it.',
          scheduledDate: missedTime,
          payload: payload,
          useAlarmStyle: false,
        );
      }
    }
  }

  Future<void> scheduleAllMedicines(List<MedicineReminder> items) async {
    if (kIsWeb) return;
    for (final item in items) {
      await scheduleMedicineAlarms(item);
    }
  }

  Future<void> cancelMedicineAlarms(String medicineId) async {
    if (kIsWeb) return;
    for (var i = 0; i < 6; i++) {
      final notifId = ('${medicineId}_$i').hashCode.abs() % 100000;
      await cancelNotification(notifId);
      final missedId = ('missed_${medicineId}_$i').hashCode.abs() % 100000;
      await cancelNotification(missedId);
    }
  }

  /// Plays the medicine alarm notification immediately (for testing or foreground trigger)
  Future<void> showTestMedicineAlarm({MedicineReminder? sample}) async {
    final title = sample != null
        ? '💊 Medicine Alarm: ${sample.name}'
        : '💊 MediCare Medicine Alarm';
    final body = sample != null
        ? buildRichAlarmBody(sample, sample.time)
        : 'Medicine: Scheduled Dose\nDosage: Check your schedule\nHow to take: Tap to view full instructions';

    if (!kIsWeb) {
      await showNotification(
        id: 99901,
        title: title,
        body: body,
        payload: sample != null
            ? jsonEncode({'medicineId': sample.id, 'time': sample.time})
            : null,
      );
    }
  }

  /// Shows a professional in-app alarm modal when a scheduled medicine timer fires
  Future<void> showInAppAlarmDialog(MedicineReminder item) async {
    if (!kIsWeb) {
      await showNotification(
        id: item.id.hashCode.abs() % 100000,
        title: '💊 Medicine Alarm: ${item.name}',
        body: buildRichAlarmBody(item, item.time),
        payload: jsonEncode({'medicineId': item.id, 'time': item.time}),
      );
    }

    if (Get.isDialogOpen == true) return;
    await Get.dialog<void>(
      AlertDialog(
        backgroundColor: AppColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        contentPadding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.blueSoft,
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.blue.withValues(alpha: 0.25),
                  width: 2,
                ),
              ),
              child: const Icon(
                Icons.alarm_on_rounded,
                color: AppColors.blue,
                size: 32,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Time to Take Medicine',
              style: TextStyle(
                color: AppColors.navy,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${item.name} • ${item.dosage} (${item.type})',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.blue,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Scheduled: ${item.time} • For ${item.familyMemberName ?? 'Myself'}',
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (item.instructions != null &&
                      item.instructions!.trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'How to take: ${item.instructions!.trim()}',
                      style: const TextStyle(
                        color: AppColors.grey,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                onPressed: () async {
                  Get.back<void>();
                  final updated = item.copyWith(status: 'Taken');
                  await FirestoreService.instance.saveMedicine(updated);
                  await FirestoreService.instance.logMedicineHistory(
                    medicine: updated,
                    status: 'Taken',
                  );
                  Get.snackbar(
                    'Dose Logged ✓',
                    '${item.name} marked as taken',
                    snackPosition: SnackPosition.TOP,
                  );
                },
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text(
                  'Mark as Taken',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.green,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Get.back<void>();
                      scheduleNotification(
                        id: ('snooze_${item.id}').hashCode.abs() % 100000,
                        title: '💊 Snoozed: ${item.name}',
                        body: buildRichAlarmBody(item, item.time),
                        scheduledDate:
                            DateTime.now().add(const Duration(minutes: 10)),
                        payload: jsonEncode({
                          'medicineId': item.id,
                          'time': item.time,
                        }),
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.blue,
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Snooze 10m'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextButton(
                    onPressed: () => Get.back<void>(),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.grey,
                    ),
                    child: const Text('Dismiss'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> showNotification({
    int id = 0,
    String? title,
    String? body,
    String? payload,
  }) async {
    await initNotification();
    await _notificationsPlugin.show(
      id,
      title,
      body,
      _notificationDetails(title: title, bigText: body),
      payload: payload,
    );
  }

  Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
    bool useAlarmStyle = true,
  }) async {
    await initNotification();

    final now = DateTime.now();
    DateTime target = scheduledDate;
    if (target.isBefore(now)) {
      target = target.add(const Duration(days: 1));
    }

    final tz.TZDateTime tzScheduledDate =
        tz.TZDateTime.from(target, tz.local);

    final details = useAlarmStyle
        ? _notificationDetails(title: title, bigText: body)
        : _quietUpdateDetails(title: title, bigText: body);

    try {
      await _notificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        tzScheduledDate,
        details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: matchDateTimeComponents,
        payload: payload,
      );
    } catch (e) {
      await _notificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        tzScheduledDate,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: matchDateTimeComponents,
        payload: payload,
      );
    }
  }

  Future<void> cancelNotification(int id) async {
    await _notificationsPlugin.cancel(id);
  }

  Future<void> cancelAllNotifications() async {
    await _notificationsPlugin.cancelAll();
  }
}
