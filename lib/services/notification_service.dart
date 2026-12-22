import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../models/medicine_models.dart';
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
      final snoozeId =
          ('snooze_$medicineId').hashCode.abs() % 100000;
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
        'medicine_alarm_channel',
        'Medicine Alarms',
        channelDescription:
            'Full alarm alerts with dosage & instructions for medicine reminders',
        importance: Importance.max,
        priority: Priority.max,
        ticker: 'MediCare Alarm',
        playSound: true,
        enableVibration: true,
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

      final title = '💊 Time for ${item.name}';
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
      );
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
    }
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
  }) async {
    await initNotification();

    final now = DateTime.now();
    DateTime target = scheduledDate;
    if (target.isBefore(now)) {
      target = target.add(const Duration(days: 1));
    }

    final tz.TZDateTime tzScheduledDate =
        tz.TZDateTime.from(target, tz.local);

    final details = _notificationDetails(title: title, bigText: body);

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
