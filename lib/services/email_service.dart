import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class EmailService {
  static final EmailService instance = EmailService._();
  EmailService._();

  /// EmailJS Config - Free REST API for sending real emails from Flutter apps.
  /// Set your own EmailJS service_id, template_id, and user_id (public key) from emailjs.com.
  /// Tip: Use {{{message_html}}} in your EmailJS template to render the branded HTML email,
  /// or {{message}} for plain text.
  static String serviceId = 'service_x7x1krf';
  static String templateId = 'template_ocr60br';
  static String userId = '0rEGaBr8Gg6LXcx-u';

  String _escapeHtml(String input) {
    return input
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#39;');
  }

  String _wrapHtmlLayout({
    required String badgeText,
    required String headline,
    required String bodyHtml,
    String? ctaLabel,
    String? ctaUrl,
  }) {
    final ctaBlock = (ctaLabel != null && ctaUrl != null)
        ? '''
          <tr>
            <td style="padding: 8px 28px 24px 28px; text-align: center;">
              <a href="${_escapeHtml(ctaUrl)}"
                 style="display: inline-block; background-color: #2563EB; color: #FFFFFF; text-decoration: none; font-weight: 700; font-size: 15px; padding: 14px 28px; border-radius: 12px;">
                ${_escapeHtml(ctaLabel)}
              </a>
            </td>
          </tr>
        '''
        : '';

    return '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
</head>
<body style="margin: 0; padding: 0; background-color: #F8FAFC; font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Inter, Arial, sans-serif; color: #0F172A;">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="background-color: #F8FAFC; padding: 28px 16px;">
    <tr>
      <td align="center">
        <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="max-width: 560px; background-color: #FFFFFF; border-radius: 20px; border: 1px solid #E2E8F0; overflow: hidden;">
          <tr>
            <td style="background-color: #2563EB; padding: 20px 28px;">
              <table role="presentation" cellspacing="0" cellpadding="0">
                <tr>
                  <td style="vertical-align: middle; padding-right: 12px;">
                    <table role="presentation" cellspacing="0" cellpadding="0">
                      <tr>
                        <td style="width: 42px; height: 42px; background-color: #FFFFFF; border-radius: 11px; text-align: center; vertical-align: middle; font-size: 24px; font-weight: 900; color: #2563EB; line-height: 42px;">
                          &#10010;
                        </td>
                      </tr>
                    </table>
                  </td>
                  <td style="vertical-align: middle;">
                    <div style="font-size: 20px; font-weight: 800; color: #FFFFFF; letter-spacing: -0.3px;">MediCare</div>
                    <div style="font-size: 12px; color: #DBEAFE; margin-top: 2px;">Smart Medicine Reminder &amp; Family Care</div>
                  </td>
                </tr>
              </table>
            </td>
          </tr>
          <tr>
            <td style="padding: 24px 28px 8px 28px;">
              <span style="display: inline-block; background-color: #EFF6FF; color: #2563EB; font-size: 12px; font-weight: 700; padding: 5px 12px; border-radius: 20px;">
                ${_escapeHtml(badgeText)}
              </span>
              <h1 style="margin: 14px 0 10px 0; font-size: 21px; line-height: 1.3; color: #0F172A; font-weight: 800;">
                ${_escapeHtml(headline)}
              </h1>
            </td>
          </tr>
          <tr>
            <td style="padding: 0 28px 18px 28px; font-size: 14.5px; line-height: 1.6; color: #475569;">
              $bodyHtml
            </td>
          </tr>
          $ctaBlock
          <tr>
            <td style="background-color: #F8FAFC; border-top: 1px solid #E2E8F0; padding: 16px 28px; font-size: 12px; color: #64748B; text-align: center;">
              Sent securely by <strong>MediCare Family Care</strong> • Please do not reply to this automated notification.
            </td>
          </tr>
        </table>
      </td>
    </tr>
  </table>
</body>
</html>
''';
  }

  /// Sends a professional Medicine Reminder Email alert to the caretaker's inbox.
  Future<bool> sendCaretakerEmail({
    required String recipientEmail,
    required String caretakerName,
    required String patientName,
    required String medicineName,
    required String dosage,
    required String time,
    String? medicineType,
    String? instructions,
  }) async {
    if (recipientEmail.trim().isEmpty) return false;

    final safeCaretaker = caretakerName.trim().isNotEmpty ? caretakerName.trim() : 'Caregiver';
    final dosageDisplay = (medicineType != null && medicineType.trim().isNotEmpty)
        ? '$dosage (${medicineType.trim()})'
        : dosage;
    final cleanInstructions = instructions?.trim() ?? '';
    final subject = 'MediCare Reminder: $patientName has a scheduled dose ($medicineName)';
    final message =
        'Hello $safeCaretaker,\n\n'
        'This is an automated MediCare Caregiver Alert.\n'
        '$patientName has a scheduled medication due:\n\n'
        '• Medicine: $medicineName\n'
        '• Dosage: $dosageDisplay\n'
        '• Scheduled Time: $time\n'
        '${cleanInstructions.isNotEmpty ? "• Instructions: $cleanInstructions\n" : ""}\n'
        'Please check in with $patientName to help ensure this dose is taken on time.\n\n'
        'Warm regards,\n'
        'MediCare Family Care';

    final bodyHtml = '''
      <p style="margin: 0 0 14px 0;">Hello <strong>${_escapeHtml(safeCaretaker)}</strong>,</p>
      <p style="margin: 0 0 16px 0;">
        <strong>${_escapeHtml(patientName)}</strong> has a scheduled medication reminder that needs attention:
      </p>
      <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="background-color: #F8FAFC; border: 1px solid #E2E8F0; border-radius: 14px; padding: 14px;">
        <tr>
          <td style="padding: 6px 10px; color: #64748B; font-size: 13px;">Medicine</td>
          <td style="padding: 6px 10px; color: #0F172A; font-size: 14px; font-weight: 700; text-align: right;">${_escapeHtml(medicineName)}</td>
        </tr>
        <tr>
          <td style="padding: 6px 10px; color: #64748B; font-size: 13px;">Dosage</td>
          <td style="padding: 6px 10px; color: #0F172A; font-size: 14px; font-weight: 700; text-align: right;">${_escapeHtml(dosageDisplay)}</td>
        </tr>
        <tr>
          <td style="padding: 6px 10px; color: #64748B; font-size: 13px;">Scheduled Time</td>
          <td style="padding: 6px 10px; color: #2563EB; font-size: 14px; font-weight: 700; text-align: right;">${_escapeHtml(time)}</td>
        </tr>
        ${cleanInstructions.isNotEmpty ? '''
        <tr>
          <td style="padding: 6px 10px; color: #64748B; font-size: 13px;">How to Take</td>
          <td style="padding: 6px 10px; color: #0F172A; font-size: 13px; font-weight: 600; text-align: right;">${_escapeHtml(cleanInstructions)}</td>
        </tr>
        ''' : ''}
      </table>
      <p style="margin: 16px 0 0 0;">
        Kindly check in with ${_escapeHtml(patientName)} to confirm they take their dose on time.
      </p>
    ''';

    final messageHtml = _wrapHtmlLayout(
      badgeText: 'Caregiver Dose Alert',
      headline: 'Medication Reminder for $patientName',
      bodyHtml: bodyHtml,
    );

    return _postEmailJs(
      recipientEmail: recipientEmail.trim(),
      templateParams: {
        'to_email': recipientEmail.trim(),
        'to_name': safeCaretaker,
        'patient_name': patientName,
        'medicine_name': medicineName,
        'dosage': dosage,
        'time': time,
        'subject': subject,
        'message': message,
        'message_html': messageHtml,
      },
      debugLabel: 'CARETAKER DOSE EMAIL',
      subject: subject,
      message: message,
    );
  }

  /// Sends a branded Family Care invitation email containing the unique invite link & code.
  Future<bool> sendFamilyInviteEmail({
    required String recipientEmail,
    required String caretakerName,
    required String senderName,
    required String relation,
    required String inviteCode,
    required String inviteLink,
  }) async {
    if (recipientEmail.trim().isEmpty) return false;

    final safeCaretaker = caretakerName.trim().isNotEmpty ? caretakerName.trim() : 'there';
    final subject = '$senderName invited you to MediCare Family Care';
    final message =
        'Hello $safeCaretaker,\n\n'
        '$senderName has invited you to join MediCare Family Care as "$relation".\n'
        'Once connected, your medication schedules and adherence updates will stay synced securely.\n\n'
        '1) Tap your unique invitation link:\n'
        '$inviteLink\n\n'
        '2) Or open MediCare -> Family Members -> Join and enter Invite Code:\n'
        '$inviteCode\n\n'
        'Warm regards,\n'
        'MediCare Family Care';

    final bodyHtml = '''
      <p style="margin: 0 0 14px 0;">Hello <strong>${_escapeHtml(safeCaretaker)}</strong>,</p>
      <p style="margin: 0 0 16px 0;">
        <strong>${_escapeHtml(senderName)}</strong> has invited you to connect on <strong>MediCare Family Care</strong> as <strong>${_escapeHtml(relation)}</strong> so you can share medication schedules, adherence logs, and timely dose alerts.
      </p>
      <div style="background-color: #EFF6FF; border: 1px solid #BFDBFE; border-radius: 14px; padding: 14px 16px; text-align: center; margin-bottom: 16px;">
        <div style="font-size: 11.5px; color: #64748B; text-transform: uppercase; letter-spacing: 0.8px; font-weight: 700;">Your Unique Invite Code</div>
        <div style="font-size: 22px; color: #2563EB; font-weight: 800; letter-spacing: 1.5px; margin-top: 4px;">${_escapeHtml(inviteCode)}</div>
      </div>
      <p style="margin: 0; font-size: 13px; color: #64748B;">
        Tap the button below to open your invitation, or copy and paste the code inside <strong>Family Members → Join</strong> in the MediCare app.
      </p>
    ''';

    final messageHtml = _wrapHtmlLayout(
      badgeText: 'Family Care Invitation',
      headline: '$senderName invited you to MediCare',
      bodyHtml: bodyHtml,
      ctaLabel: 'Accept Invitation & Sync',
      ctaUrl: inviteLink,
    );

    return _postEmailJs(
      recipientEmail: recipientEmail.trim(),
      templateParams: {
        'to_email': recipientEmail.trim(),
        'to_name': safeCaretaker,
        'sender_name': senderName,
        'relation': relation,
        'invite_code': inviteCode,
        'invite_link': inviteLink,
        'subject': subject,
        'message': message,
        'message_html': messageHtml,
      },
      debugLabel: 'FAMILY INVITE EMAIL',
      subject: subject,
      message: message,
    );
  }

  Future<bool> _postEmailJs({
    required String recipientEmail,
    required Map<String, dynamic> templateParams,
    required String debugLabel,
    required String subject,
    required String message,
  }) async {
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
          'template_params': templateParams,
        }),
      );

      debugPrint('EmailJS Response (${response.statusCode}): ${response.body}');
      if (response.statusCode == 200 || response.statusCode == 201) {
        return true;
      }
    } catch (e) {
      debugPrint('EmailJS Exception: $e');
    }

    debugPrint('--------------------------------------------------');
    debugPrint('$debugLabel LOGGED TO: $recipientEmail');
    debugPrint('Subject: $subject');
    debugPrint('Message:\n$message');
    debugPrint('--------------------------------------------------');
    return false;
  }
}
