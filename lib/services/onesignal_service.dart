import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:http/http.dart' as http;
import 'package:onesignal_flutter/onesignal_flutter.dart';
import '../models/medicine_models.dart';
import '../routes/app_routes.dart';
import '../screens/medicine_details_screen.dart';
import '../screens/notification_settings_screen.dart';
import 'email_service.dart';
import 'firestore_service.dart';
import 'notification_service.dart';

class OneSignalService {
  static final OneSignalService _instance = OneSignalService._internal();
  factory OneSignalService() => _instance;
  OneSignalService._internal();

  // OneSignal App Configuration
  static const String oneSignalAppId = '8f58cfde-4fb2-45ad-9975-6f73fef782f6';
  static const String oneSignalRestApiKey =
      String.fromEnvironment('ONESIGNAL_REST_API_KEY');

  bool _initialized = false;

  Future<void> initOneSignal() async {
    if (_initialized) return;

    try {
      if (kIsWeb) {
        debugPrint('OneSignal initialized on web platform mode');
        _initialized = true;
        return;
      }

      // Debug logging
      OneSignal.Debug.setLogLevel(OSLogLevel.verbose);

      // OneSignal App ID Initialization
      OneSignal.initialize(oneSignalAppId);

      // Request Push Notification Permissions
      await OneSignal.Notifications.requestPermission(true);

      // Handle Notification Clicks & Action Buttons
      OneSignal.Notifications.addClickListener((event) {
        _handleNotificationClick(event);
      });

      // Handle Foreground Notifications & Auto-Sync Local Alarms
      OneSignal.Notifications.addForegroundWillDisplayListener((event) {
        debugPrint(
          'OneSignal notification received in foreground: ${event.notification.title}',
        );
        event.notification.display();
        FirestoreService.instance
            .getMedicines()
            .then(NotificationService().scheduleAllMedicines)
            .catchError((_) {});
      });

      _initialized = true;
      debugPrint('OneSignal Push Notification Service initialized successfully');
    } catch (e) {
      debugPrint('Error initializing OneSignal: $e');
    }
  }

  Future<void> _handleNotificationClick(OSNotificationClickEvent event) async {
    try {
      final data = event.notification.additionalData ?? const <String, dynamic>{};
      final medicineId = (data['medicineId'] as String?) ?? '';
      final category = (data['category'] as String?) ?? '';
      final actionId = event.result.actionId;

      if (medicineId.isNotEmpty) {
        final meds = await FirestoreService.instance.getMedicines();
        final med = meds.where((m) => m.id == medicineId).firstOrNull;
        if (med != null) {
          if (actionId == 'mark_taken') {
            final updated = med.copyWith(status: 'Taken');
            await FirestoreService.instance.saveMedicine(updated);
            await NotificationService().cancelMedicineAlarms(medicineId);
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
          Get.to(() => MedicineDetailsScreen(medicine: med));
          return;
        }
      }

      if (category == 'Family') {
        Get.toNamed(Routes.FAMILY);
      } else {
        Get.toNamed(Routes.NOTIFICATIONS);
      }
    } catch (e) {
      debugPrint('Error handling OneSignal click: $e');
    }
  }

  /// Sets user identity / external_id, email & uid tags in OneSignal
  Future<void> setExternalUser(String email, {String? uid}) async {
    try {
      if (kIsWeb) return;
      await initOneSignal();
      final resolvedUid = uid ?? FirebaseAuth.instance.currentUser?.uid;
      if (resolvedUid != null && resolvedUid.isNotEmpty) {
        await OneSignal.login(resolvedUid);
        await OneSignal.User.addTagWithKey('uid', resolvedUid);
      }
      if (email.trim().isNotEmpty) {
        await OneSignal.User.addTagWithKey('email', email.trim());
        await OneSignal.User.addEmail(email.trim());
      }
    } catch (e) {
      debugPrint('Error setting OneSignal user tags: $e');
    }
  }

  /// Clears OneSignal user identity on logout so next user doesn't inherit alerts
  Future<void> clearUser() async {
    try {
      if (kIsWeb) return;
      await OneSignal.logout();
    } catch (e) {
      debugPrint('Error logging out OneSignal user: $e');
    }
  }

  /// Enables or pauses device push subscription at OneSignal SDK level
  Future<void> setPushEnabled(bool enabled) async {
    try {
      if (kIsWeb) return;
      await initOneSignal();
      if (enabled) {
        await OneSignal.User.pushSubscription.optIn();
      } else {
        await OneSignal.User.pushSubscription.optOut();
      }
    } catch (e) {
      debugPrint('Error updating OneSignal subscription state: $e');
    }
  }

  /// Dispatches a Push Notification (immediate or scheduled via send_after) & stores immediate ones in App Notification Center
  Future<String?> sendMedicinePushNotification({
    required String title,
    required String body,
    String? medicineId,
    String category = 'Reminders',
    String? targetEmail,
    String? targetUid,
    DateTime? sendAfter,
  }) async {
    await initOneSignal();

    final isScheduled = sendAfter != null && sendAfter.isAfter(DateTime.now());

    // 1. Create App Notification in Firestore for immediate alerts
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (!isScheduled && uid != null) {
      final notif = AppNotificationItem(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        title: title,
        body: body,
        category: category,
        medicineId: medicineId,
        createdAt: DateTime.now(),
      );
      try {
        await FirestoreService.instance.saveNotification(notif);
      } catch (e) {
        debugPrint('Error saving notification item to Firestore: $e');
      }
    }

    // 2. Trigger OneSignal REST API Push Notification
    try {
      final url = Uri.parse('https://api.onesignal.com/notifications');
      final authScheme =
          oneSignalRestApiKey.startsWith('os_v2_') ? 'Key' : 'Basic';
      final headers = {
        'Content-Type': 'application/json; charset=utf-8',
        'Authorization': '$authScheme $oneSignalRestApiKey',
      };
      final payload = <String, dynamic>{
        'app_id': oneSignalAppId,
        'headings': {'en': title},
        'contents': {'en': body},
        'priority': 10,
        'ttl': 86400,
        'android_accent_color': 'FF2563EB',
        'android_visibility': 1,
        'android_group': 'medicare_alerts',
        'ios_interruption_level': 'time-sensitive',
        'data': {
          'medicineId': medicineId ?? '',
          'category': category,
        },
      };
      if (medicineId != null && medicineId.isNotEmpty) {
        payload['buttons'] = [
          {'id': 'mark_taken', 'text': '✓ Mark Taken'},
          {'id': 'view_details', 'text': 'View'},
        ];
      }
      if (isScheduled) {
        payload['send_after'] = sendAfter.toUtc().toIso8601String();
      }
      if (targetUid != null && targetUid.trim().isNotEmpty) {
        payload['filters'] = [
          {
            'field': 'tag',
            'key': 'uid',
            'relation': '=',
            'value': targetUid.trim(),
          }
        ];
      } else if (targetEmail != null && targetEmail.trim().isNotEmpty) {
        payload['filters'] = [
          {
            'field': 'tag',
            'key': 'email',
            'relation': '=',
            'value': targetEmail.trim(),
          }
        ];
      } else {
        payload['included_segments'] = ['Subscribed Users'];
      }

      final response = await http.post(
        url,
        headers: headers,
        body: jsonEncode(payload),
      );
      debugPrint(
        'OneSignal Push Response (${isScheduled ? "scheduled" : "now"}): '
        '${response.statusCode} - ${response.body}',
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map && decoded['id'] is String) {
          return decoded['id'] as String;
        }
      }
    } catch (e) {
      debugPrint('OneSignal Push Dispatch Exception: $e');
    }
    return null;
  }

  /// Schedules OneSignal cloud push notifications at exact dose times so they
  /// deliver even when the app is completely closed.
  Future<void> scheduleMedicineCloudAlarms(MedicineReminder item) async {
    if (!NotificationSettingsScreen.preferences.oneSignalPush ||
        item.status == 'Taken') {
      return;
    }

    await cancelMedicineCloudAlarms(item.id);

    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    final currentEmail = FirebaseAuth.instance.currentUser?.email;
    final members = await FirestoreService.instance.getFamilyMembers();

    String? targetUid = currentUid;
    String? targetEmail = currentEmail;

    if (item.familyMemberId != null && item.familyMemberId!.isNotEmpty) {
      final matched =
          members.where((m) => m.id == item.familyMemberId).firstOrNull;
      if (matched?.linkedUid != null && matched!.linkedUid!.isNotEmpty) {
        targetUid = matched.linkedUid;
        targetEmail = matched.email;
      }
    }

    final times =
        item.reminderTimes.isNotEmpty ? item.reminderTimes : [item.time];
    final now = DateTime.now();
    final scheduledIds = <String>[];
    DateTime? latestTarget;
    final missedEnabled = NotificationSettingsScreen.preferences.missedAlerts;

    for (final timeStr in times) {
      final parsed = MedicineReminder.parseTimeString(timeStr);
      var target = DateTime(
        now.year,
        now.month,
        now.day,
        parsed.hour,
        parsed.minute,
      );
      if (!target.isAfter(now)) {
        target = target.add(const Duration(days: 1));
      }
      if (latestTarget == null || target.isAfter(latestTarget)) {
        latestTarget = target;
      }

      final id = await sendMedicinePushNotification(
        title: '💊 Medicine Time: ${item.name}',
        body:
            'Take ${item.dosage} (${item.type}) scheduled for $timeStr'
            '${item.instructions != null && item.instructions!.trim().isNotEmpty ? " • ${item.instructions!.trim()}" : ""}',
        medicineId: item.id,
        category: 'Reminders',
        targetUid: targetUid,
        targetEmail: targetEmail,
        sendAfter: target,
      );
      if (id != null && id.isNotEmpty) {
        scheduledIds.add(id);
      }

      // Schedule 30-min Missed Dose Cloud Follow-up if enabled
      if (missedEnabled) {
        final missedId = await sendMedicinePushNotification(
          title: '⏰ Missed Dose Check: ${item.name}',
          body:
              'Did you take ${item.dosage} of ${item.name} scheduled at $timeStr? Tap ✓ Mark Taken to log it.',
          medicineId: item.id,
          category: 'Missed',
          targetUid: targetUid,
          targetEmail: targetEmail,
          sendAfter: target.add(const Duration(minutes: 30)),
        );
        if (missedId != null && missedId.isNotEmpty) {
          scheduledIds.add(missedId);
        }
      }

      // Also schedule cloud reminder for connected caretakers with sharedReminders enabled
      final ownerName =
          FirebaseAuth.instance.currentUser?.displayName ?? 'Patient';
      for (final member in members) {
        final hasTarget = (member.linkedUid != null &&
                member.linkedUid!.trim().isNotEmpty) ||
            (member.email != null && member.email!.trim().isNotEmpty);
        if (member.sharedReminders &&
            hasTarget &&
            member.linkedUid != targetUid) {
          final careId = await sendMedicinePushNotification(
            title: 'Family Care Reminder: ${item.name}',
            body:
                '$ownerName has ${item.name} (${item.dosage}) scheduled at $timeStr.',
            medicineId: item.id,
            category: 'Family',
            targetUid: member.linkedUid,
            targetEmail: member.email,
            sendAfter: target,
          );
          if (careId != null && careId.isNotEmpty) {
            scheduledIds.add(careId);
          }
        }
      }
    }

    if (scheduledIds.isNotEmpty) {
      try {
        final storage = GetStorage();
        storage.write('onesignal_sched_${item.id}', scheduledIds);
        if (latestTarget != null) {
          storage.write(
            'onesignal_sched_exp_${item.id}',
            latestTarget.millisecondsSinceEpoch,
          );
        }
      } catch (_) {}
    }
  }

  /// Ensures active medicines have an upcoming cloud push queued when the previous one expires.
  Future<void> syncCloudAlarmsIfNeeded(List<MedicineReminder> items) async {
    if (!NotificationSettingsScreen.preferences.oneSignalPush) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final storage = GetStorage();
    for (final item in items) {
      if (item.status == 'Taken') continue;
      final expMs = storage.read('onesignal_sched_exp_${item.id}');
      if (expMs is! int || expMs <= nowMs) {
        await scheduleMedicineCloudAlarms(item);
      }
    }
  }

  Future<void> cancelMedicineCloudAlarms(String medicineId) async {
    try {
      final storage = GetStorage();
      storage.remove('onesignal_sched_exp_$medicineId');
      final raw = storage.read('onesignal_sched_$medicineId');
      if (raw is! List || raw.isEmpty) return;

      final authScheme =
          oneSignalRestApiKey.startsWith('os_v2_') ? 'Key' : 'Basic';
      final headers = {'Authorization': '$authScheme $oneSignalRestApiKey'};

      for (final id in raw) {
        if (id is String && id.isNotEmpty) {
          final url = Uri.parse(
            'https://api.onesignal.com/notifications/$id?app_id=$oneSignalAppId',
          );
          await http.delete(url, headers: headers);
        }
      }
      storage.remove('onesignal_sched_$medicineId');
    } catch (e) {
      debugPrint('Error cancelling OneSignal scheduled notifications: $e');
    }
  }

  /// Dispatches an Email & OneSignal Push Alert to Caretaker Email
  Future<void> sendCaretakerAlert({
    required FamilyMember caretaker,
    required String userName,
    required String medicineName,
    required String dosage,
    required String time,
    String? medicineId,
    String? medicineType,
    String? instructions,
  }) async {
    final caretakerEmail = caretaker.email?.trim();
    if (caretakerEmail == null || caretakerEmail.isEmpty) {
      debugPrint('No email configured for caretaker ${caretaker.name}');
      return;
    }

    // Prevent duplicate caretaker emails for the same dose on the same day
    final now = DateTime.now();
    final dayKey =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final dedupeKey =
        'email_sent_${medicineId ?? medicineName}_${dayKey}_${time}_$caretakerEmail';
    final storage = GetStorage();
    if (storage.read(dedupeKey) == true) {
      return;
    }

    // Send Real Email Alert to Caretaker Inbox
    final sent = await EmailService.instance.sendCaretakerEmail(
      recipientEmail: caretakerEmail,
      caretakerName: caretaker.name,
      patientName: userName,
      medicineName: medicineName,
      dosage: dosage,
      time: time,
      medicineType: medicineType,
      instructions: instructions,
    );
    if (sent) {
      storage.write(dedupeKey, true);
    }

    // Send OneSignal Push Notification targeted to Caretaker's uid or email tag
    await sendMedicinePushNotification(
      title: 'Caregiver Alert: $userName Medicine Time',
      body: 'Kindly remind $userName to take $medicineName ($dosage) scheduled for $time',
      medicineId: medicineId,
      category: 'Family',
      targetEmail: caretakerEmail,
      targetUid: caretaker.linkedUid,
    );
  }

  /// Triggers medicine reminder alerts for user & all connected caretakers with shared reminders
  Future<void> triggerMedicineTimeAlerts({
    required MedicineReminder item,
  }) async {
    if (item.status == 'Taken') return;
    final user = FirebaseAuth.instance.currentUser;
    final patientName = (item.familyMemberName?.trim().isNotEmpty == true)
        ? item.familyMemberName!.trim()
        : (user?.displayName ?? 'Patient');

    // 1. Send In-App & OneSignal Push Notification to User
    await sendMedicinePushNotification(
      title: 'MediCare Medicine Reminder 💊',
      body: 'Kindly take your medicine: ${item.name} (${item.dosage})',
      medicineId: item.id,
      category: 'Reminders',
      targetUid: user?.uid,
      targetEmail: user?.email,
    );

    // 2. Fetch Caretakers / Family Members & dispatch Caretaker Email Alerts
    try {
      final members = await FirestoreService.instance.getFamilyMembers();
      for (final member in members) {
        if (member.sharedReminders &&
            member.email != null &&
            member.email!.trim().isNotEmpty) {
          await sendCaretakerAlert(
            caretaker: member,
            userName: patientName,
            medicineName: item.name,
            dosage: item.dosage,
            time: item.time,
            medicineId: item.id,
            medicineType: item.type,
            instructions: item.instructions,
          );
        }
      }
    } catch (e) {
      debugPrint('Error dispatching caretaker email alerts: $e');
    }
  }
}
