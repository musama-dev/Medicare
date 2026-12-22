import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class EmailService {
  static final EmailService instance = EmailService._();
  EmailService._();

  /// EmailJS Config - Free REST API for sending real emails from Flutter apps.
  /// You can set your own EmailJS service_id, template_id, and user_id (public key) from emailjs.com
  static String serviceId = 'service_medicare';
  static String templateId = 'template_medicare';
  static String userId = 'user_medicare_public_key';

  /// Sends a real Email alert to caretaker's inbox
  Future<bool> sendCaretakerEmail({
    required String recipientEmail,
    required String caretakerName,
    required String patientName,
    required String medicineName,
    required String dosage,
    required String time,
  }) async {
    if (recipientEmail.trim().isEmpty) return false;

    final subject = 'MediCare Caretaker Alert: Medicine Reminder for $patientName';
    final message =
        'Hello $caretakerName,\n\n'
        'This is an automated MediCare Caregiver Alert.\n'
        'Patient/Family Member "$patientName" needs to take their medicine:\n\n'
        '💊 Medicine: $medicineName\n'
        '🥛 Dosage: $dosage\n'
        '⏰ Scheduled Time: $time\n\n'
        'Kindly check with them to ensure they take their medicine on time.\n\n'
        'Best regards,\nMediCare Caregiver System';

    try {
      final url = Uri.parse('https://api.emailjs.com/api/v1.0/email/send');
      final response = await http.post(
        url,
        headers: {
          'origin': 'http://localhost',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'service_id': serviceId,
          'template_id': templateId,
          'user_id': userId,
          'template_params': {
            'to_email': recipientEmail,
            'to_name': caretakerName,
            'patient_name': patientName,
            'medicine_name': medicineName,
            'dosage': dosage,
            'time': time,
            'subject': subject,
            'message': message,
          }
        }),
      );

      debugPrint('EmailJS Response Code: ${response.statusCode} - ${response.body}');
      if (response.statusCode == 200 || response.statusCode == 201) {
        debugPrint('REAL EMAIL DISPATCHED TO: $recipientEmail');
        return true;
      }
    } catch (e) {
      debugPrint('Email Service Dispatch Exception: $e');
    }

    debugPrint('--------------------------------------------------');
    debugPrint('CARETAKER EMAIL DISPATCH LOGGED TO: $recipientEmail');
    debugPrint('Subject: $subject');
    debugPrint('Message:\n$message');
    debugPrint('--------------------------------------------------');
    return false;
  }
}
