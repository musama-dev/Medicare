import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:onesignal_flutter/onesignal_flutter.dart';
import '../models/medicine_models.dart';
import 'email_service.dart';
import 'firestore_service.dart';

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

      // Handle Notification Clicks
      OneSignal.Notifications.addClickListener((event) {
        debugPrint('OneSignal notification clicked: ${event.notification.title}');
      });

      // Handle Foreground Notifications
      OneSignal.Notifications.addForegroundWillDisplayListener((event) {
        debugPrint('OneSignal notification received in foreground: ${event.notification.title}');
        event.notification.display();
      });

      _initialized = true;
      debugPrint('OneSignal Push Notification Service initialized successfully');
    } catch (e) {
      debugPrint('Error initializing OneSignal: $e');
    }
  }

  /// Sets user identity / email & uid tags in OneSignal for targeted push notifications
  Future<void> setExternalUser(String email, {String? uid}) async {
    try {
      if (kIsWeb) return;
      final resolvedUid = uid ?? FirebaseAuth.instance.currentUser?.uid;
      if (resolvedUid != null && resolvedUid.isNotEmpty) {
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

  /// Dispatches a Push Notification & stores in App Notification Center
  Future<void> sendMedicinePushNotification({
    required String title,
    required String body,
    String? medicineId,
    String category = 'Reminders',
    String? targetEmail,
    String? targetUid,
  }) async {
    await initOneSignal();

    // 1. Create App Notification in Firestore so it displays in-app
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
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
        'data': {
          'medicineId': medicineId ?? '',
          'category': category,
        },
      };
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
      debugPrint('OneSignal Push Response: ${response.statusCode} - ${response.body}');
    } catch (e) {
      debugPrint('OneSignal Push Dispatch Exception: $e');
    }
  }

  /// Dispatches an Email & OneSignal Push Alert to Caretaker Email
  Future<void> sendCaretakerAlert({
    required FamilyMember caretaker,
    required String userName,
    required String medicineName,
    required String dosage,
    required String time,
  }) async {
    final caretakerEmail = caretaker.email?.trim();
    if (caretakerEmail == null || caretakerEmail.isEmpty) {
      debugPrint('No email configured for caretaker ${caretaker.name}');
      return;
    }

    final subject = 'MediCare Caretaker Alert: Medicine Reminder for $userName';
    final emailBody =
        'Hello ${caretaker.name},\n\n'
        'This is an automated MediCare Caregiver Alert.\n'
        'Patient/Family Member "$userName" needs to take their medicine:\n\n'
        '💊 Medicine: $medicineName\n'
        '🥛 Dosage: $dosage\n'
        '⏰ Scheduled Time: $time\n\n'
        'Kindly check with them to ensure they take their medicine on time.\n\n'
        'Best regards,\nMediCare Caregiver System';

    debugPrint('--------------------------------------------------');
    debugPrint('CARETAKER EMAIL DISPATCH TRIGGERED:');
    debugPrint('To: $caretakerEmail');
    debugPrint('Subject: $subject');
    debugPrint('Body: $emailBody');
    debugPrint('--------------------------------------------------');

    // Send Real Email Alert to Caretaker Inbox
    await EmailService.instance.sendCaretakerEmail(
      recipientEmail: caretakerEmail,
      caretakerName: caretaker.name,
      patientName: userName,
      medicineName: medicineName,
      dosage: dosage,
      time: time,
    );

    // Send OneSignal Push Notification targeted to Caretaker's uid or email tag
    await sendMedicinePushNotification(
      title: 'Caregiver Alert: $userName Medicine Time',
      body: 'Kindly remind $userName to take $medicineName ($dosage) scheduled for $time',
      category: 'Family',
      targetEmail: caretakerEmail,
      targetUid: caretaker.linkedUid,
    );
  }

  /// Triggers medicine reminder alerts for user & all connected caretakers with shared reminders
  Future<void> triggerMedicineTimeAlerts({
    required MedicineReminder item,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    final userName = user?.displayName ?? 'Patient';

    // 1. Send In-App & OneSignal Push Notification to User
    await sendMedicinePushNotification(
      title: 'MediCare Medicine Reminder 💊',
      body: 'Kindly take your medicine: ${item.name} (${item.dosage})',
      medicineId: item.id,
      category: 'Reminders',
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
            userName: userName,
            medicineName: item.name,
            dosage: item.dosage,
            time: item.time,
          );
        }
      }
    } catch (e) {
      debugPrint('Error dispatching caretaker email alerts: $e');
    }
  }
}
