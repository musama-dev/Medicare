import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../screens/app_widgets.dart';

class CustomDaySchedule {
  final int weekday; // 1 = Mon .. 7 = Sun
  final int doses;
  final List<String> times;

  const CustomDaySchedule({
    required this.weekday,
    required this.doses,
    required this.times,
  });

  Map<String, dynamic> toMap() => {
        'weekday': weekday,
        'doses': doses,
        'times': times,
      };

  factory CustomDaySchedule.fromMap(Map<String, dynamic> map) {
    return CustomDaySchedule(
      weekday: (map['weekday'] as int?) ?? 1,
      doses: (map['doses'] as int?) ?? 1,
      times: List<String>.from(map['times'] ?? const ['08:00 AM']),
    );
  }
}

class ScheduledDose {
  final String id;
  final DateTime date;
  final String time;
  final String dosage;
  final String status; // Taken, Missed, Upcoming

  const ScheduledDose({
    required this.id,
    required this.date,
    required this.time,
    required this.dosage,
    this.status = 'Upcoming',
  });

  ScheduledDose copyWith({String? status}) {
    return ScheduledDose(
      id: id,
      date: date,
      time: time,
      dosage: dosage,
      status: status ?? this.status,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'date': date.toIso8601String(),
        'time': time,
        'dosage': dosage,
        'status': status,
      };

  factory ScheduledDose.fromMap(Map<String, dynamic> map) {
    return ScheduledDose(
      id: (map['id'] as String?) ?? '',
      date: map['date'] != null
          ? DateTime.tryParse(map['date'].toString()) ?? DateTime.now()
          : DateTime.now(),
      time: (map['time'] as String?) ?? '08:00 AM',
      dosage: (map['dosage'] as String?) ?? '1 Tablet',
      status: (map['status'] as String?) ?? 'Upcoming',
    );
  }
}

class MedicineReminder {
  final String id;
  final String name;
  final String dosage;
  final String type;
  final String time;
  final TimeOfDay timeOfDay;
  final DateTime startDate;
  final DateTime endDate;
  final String frequency; // Daily, Weekly, Custom
  final String status; // Upcoming, Taken, Missed
  final int dosesPerDay;
  final List<String> reminderTimes;
  final List<int> selectedWeekdays; // 1 = Mon .. 7 = Sun
  final Map<int, CustomDaySchedule> customDaySchedules;
  final String? familyMemberId;
  final String? familyMemberName;
  final String? instructions;
  final List<ScheduledDose> doses;

  const MedicineReminder({
    required this.id,
    required this.name,
    required this.dosage,
    required this.type,
    required this.time,
    required this.timeOfDay,
    required this.startDate,
    required this.endDate,
    required this.frequency,
    this.status = 'Upcoming',
    this.dosesPerDay = 1,
    this.reminderTimes = const [],
    this.selectedWeekdays = const [1, 2, 3, 4, 5, 6, 7],
    this.customDaySchedules = const {},
    this.familyMemberId,
    this.familyMemberName,
    this.instructions,
    this.doses = const [],
  });

  MedicineReminder copyWith({
    String? status,
    List<ScheduledDose>? doses,
    String? familyMemberId,
    String? familyMemberName,
    String? instructions,
  }) {
    return MedicineReminder(
      id: id,
      name: name,
      dosage: dosage,
      type: type,
      time: time,
      timeOfDay: timeOfDay,
      startDate: startDate,
      endDate: endDate,
      frequency: frequency,
      status: status ?? this.status,
      dosesPerDay: dosesPerDay,
      reminderTimes: reminderTimes,
      selectedWeekdays: selectedWeekdays,
      customDaySchedules: customDaySchedules,
      familyMemberId: familyMemberId ?? this.familyMemberId,
      familyMemberName: familyMemberName ?? this.familyMemberName,
      instructions: instructions ?? this.instructions,
      doses: doses ?? this.doses,
    );
  }

  static String formatTimeOfDay(TimeOfDay t) {
    final hour = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final h = hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    final period = t.period == DayPeriod.am ? 'AM' : 'PM';
    return '$h:$m $period';
  }

  static TimeOfDay parseTimeString(String value) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})\s*(AM|PM)$', caseSensitive: false)
        .firstMatch(value.trim());
    if (match == null) return const TimeOfDay(hour: 8, minute: 0);
    var hour = int.tryParse(match.group(1) ?? '8') ?? 8;
    final minute = int.tryParse(match.group(2) ?? '0') ?? 0;
    final period = (match.group(3) ?? 'AM').toUpperCase();
    if (period == 'PM' && hour != 12) hour += 12;
    if (period == 'AM' && hour == 12) hour = 0;
    return TimeOfDay(hour: hour.clamp(0, 23), minute: minute.clamp(0, 59));
  }

  static List<ScheduledDose> generateSchedule({
    required String medicineId,
    required DateTime startDate,
    required DateTime endDate,
    required String frequency,
    required String dosage,
    required List<String> reminderTimes,
    required List<int> selectedWeekdays,
    required Map<int, CustomDaySchedule> customDaySchedules,
    int maxEntries = 60,
  }) {
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final end = DateTime(endDate.year, endDate.month, endDate.day);
    if (end.isBefore(start)) return const [];

    final List<ScheduledDose> result = [];
    final safeTimes = reminderTimes.isEmpty ? const ['08:00 AM'] : reminderTimes;
    final daysSet = selectedWeekdays.isEmpty
        ? const {1, 2, 3, 4, 5, 6, 7}
        : selectedWeekdays.toSet();

    var cursor = start;
    var index = 0;
    while (!cursor.isAfter(end) && result.length < maxEntries) {
      if (frequency == 'Daily') {
        for (final t in safeTimes) {
          if (result.length >= maxEntries) break;
          result.add(
            ScheduledDose(
              id: '${medicineId}_$index',
              date: cursor,
              time: t,
              dosage: dosage,
            ),
          );
          index++;
        }
      } else if (frequency == 'Weekly') {
        if (daysSet.contains(cursor.weekday)) {
          for (final t in safeTimes) {
            if (result.length >= maxEntries) break;
            result.add(
              ScheduledDose(
                id: '${medicineId}_$index',
                date: cursor,
                time: t,
                dosage: dosage,
              ),
            );
            index++;
          }
        }
      } else {
        if (daysSet.contains(cursor.weekday)) {
          final custom = customDaySchedules[cursor.weekday];
          final dayTimes = (custom != null && custom.times.isNotEmpty)
              ? custom.times
              : safeTimes;
          for (final t in dayTimes) {
            if (result.length >= maxEntries) break;
            result.add(
              ScheduledDose(
                id: '${medicineId}_$index',
                date: cursor,
                time: t,
                dosage: dosage,
              ),
            );
            index++;
          }
        }
      }
      cursor = cursor.add(const Duration(days: 1));
    }
    return result;
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'dosage': dosage,
      'type': type,
      'time': time,
      'hour': timeOfDay.hour,
      'minute': timeOfDay.minute,
      'startDate': startDate.toIso8601String(),
      'endDate': endDate.toIso8601String(),
      'frequency': frequency,
      'status': status,
      'dosesPerDay': dosesPerDay,
      'reminderTimes': reminderTimes,
      'selectedWeekdays': selectedWeekdays,
      'customDaySchedules': {
        for (final entry in customDaySchedules.entries)
          entry.key.toString(): entry.value.toMap(),
      },
      'familyMemberId': familyMemberId,
      'familyMemberName': familyMemberName,
      'instructions': instructions,
      'doses': doses.map((d) => d.toMap()).toList(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  factory MedicineReminder.fromMap(Map<String, dynamic> map, String docId) {
    final frequency = (map['frequency'] as String?) ?? 'Daily';
    final dosage = (map['dosage'] as String?) ?? '1 Tablet';
    final primaryTime = (map['time'] as String?) ?? '08:00 AM';
    final startDate = map['startDate'] != null
        ? DateTime.tryParse(map['startDate'].toString()) ?? DateTime.now()
        : DateTime.now();
    final endDate = map['endDate'] != null
        ? DateTime.tryParse(map['endDate'].toString()) ??
            DateTime.now().add(const Duration(days: 6))
        : DateTime.now().add(const Duration(days: 6));

    final rawTimes = map['reminderTimes'] as List<dynamic>?;
    final reminderTimes = rawTimes != null && rawTimes.isNotEmpty
        ? rawTimes.map((e) => e.toString()).toList()
        : [primaryTime];

    final rawDays = map['selectedWeekdays'] as List<dynamic>?;
    final selectedWeekdays = rawDays != null && rawDays.isNotEmpty
        ? rawDays.map((e) => (e as num).toInt()).toList()
        : [1, 2, 3, 4, 5, 6, 7];

    final rawCustom = map['customDaySchedules'] as Map<String, dynamic>?;
    final customDaySchedules = <int, CustomDaySchedule>{};
    if (rawCustom != null) {
      for (final entry in rawCustom.entries) {
        final dayInt = int.tryParse(entry.key);
        if (dayInt != null && entry.value is Map) {
          customDaySchedules[dayInt] = CustomDaySchedule.fromMap(
            Map<String, dynamic>.from(entry.value as Map),
          );
        }
      }
    }

    final rawDoses = map['doses'] as List<dynamic>?;
    final parsedDoses = rawDoses != null && rawDoses.isNotEmpty
        ? rawDoses
            .whereType<Map>()
            .map((d) => ScheduledDose.fromMap(Map<String, dynamic>.from(d)))
            .toList()
        : generateSchedule(
            medicineId: docId,
            startDate: startDate,
            endDate: endDate,
            frequency: frequency,
            dosage: dosage,
            reminderTimes: reminderTimes,
            selectedWeekdays: selectedWeekdays,
            customDaySchedules: customDaySchedules,
          );

    return MedicineReminder(
      id: docId,
      name: (map['name'] as String?) ?? '',
      dosage: dosage,
      type: (map['type'] as String?) ?? 'Tablet',
      time: primaryTime,
      timeOfDay: TimeOfDay(
        hour: (map['hour'] as num?)?.toInt() ?? 8,
        minute: (map['minute'] as num?)?.toInt() ?? 0,
      ),
      startDate: startDate,
      endDate: endDate,
      frequency: frequency,
      status: (map['status'] as String?) ?? 'Upcoming',
      dosesPerDay: (map['dosesPerDay'] as num?)?.toInt() ?? reminderTimes.length,
      reminderTimes: reminderTimes,
      selectedWeekdays: selectedWeekdays,
      customDaySchedules: customDaySchedules,
      familyMemberId: map['familyMemberId'] as String?,
      familyMemberName: map['familyMemberName'] as String?,
      instructions: map['instructions'] as String?,
      doses: parsedDoses,
    );
  }
}

class MedicineHistory {
  final String id;
  final String medicineId;
  final String? doseId;
  final String name;
  final String dosage;
  final String type;
  final String scheduledTime;
  final String? familyMemberName;
  final DateTime takenAt;
  final String status; // Taken, Missed, Upcoming
  final bool isTaken;

  const MedicineHistory({
    required this.id,
    required this.medicineId,
    this.doseId,
    required this.name,
    required this.dosage,
    required this.type,
    required this.scheduledTime,
    this.familyMemberName,
    required this.takenAt,
    this.status = 'Taken',
    this.isTaken = true,
  });

  MedicineHistory copyWith({bool? isTaken, String? status, DateTime? takenAt}) {
    final nextTaken = isTaken ?? this.isTaken;
    return MedicineHistory(
      id: id,
      medicineId: medicineId,
      doseId: doseId,
      name: name,
      dosage: dosage,
      type: type,
      scheduledTime: scheduledTime,
      familyMemberName: familyMemberName,
      takenAt: takenAt ?? this.takenAt,
      status: status ?? (nextTaken ? 'Taken' : 'Upcoming'),
      isTaken: nextTaken,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'medicineId': medicineId,
      'doseId': doseId,
      'name': name,
      'dosage': dosage,
      'type': type,
      'scheduledTime': scheduledTime,
      'familyMemberName': familyMemberName,
      'takenAt': Timestamp.fromDate(takenAt),
      'isTaken': isTaken,
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  factory MedicineHistory.fromMap(Map<String, dynamic> map, String docId) {
    final rawTakenAt = map['takenAt'];
    DateTime parsedDate;
    if (rawTakenAt is Timestamp) {
      parsedDate = rawTakenAt.toDate();
    } else if (rawTakenAt is String) {
      parsedDate = DateTime.tryParse(rawTakenAt) ?? DateTime.now();
    } else {
      parsedDate = DateTime.now();
    }
    final isTaken = (map['isTaken'] as bool?) ?? (map['status'] == 'Taken');
    final status = (map['status'] as String?) ?? (isTaken ? 'Taken' : 'Upcoming');

    return MedicineHistory(
      id: docId,
      medicineId: (map['medicineId'] as String?) ?? '',
      doseId: map['doseId'] as String?,
      name: (map['name'] as String?) ?? '',
      dosage: (map['dosage'] as String?) ?? '',
      type: (map['type'] as String?) ?? 'Tablet',
      scheduledTime: (map['scheduledTime'] as String?) ?? '',
      familyMemberName: map['familyMemberName'] as String?,
      takenAt: parsedDate,
      status: status,
      isTaken: isTaken,
    );
  }
}

class FamilyMember {
  static const Map<String, Color> _relationColors = {
    'Mother': Color(0xFFEC4899),
    'Daughter': Color(0xFFEC4899),
    'Father': Color(0xFF22C55E),
    'Brother': Color(0xFF2563EB),
    'Sister': Color(0xFFF59E0B),
    'Spouse': Color(0xFF8B5CF6),
    'Son': Color(0xFF0EA5E9),
  };

  static Color colorForRelation(String relation) {
    return _relationColors[relation] ?? AppColors.blue;
  }

  final String id;
  final String name;
  final String relation;
  final Color color;
  final String? gender;
  final String? dateOfBirth;
  final String? email;
  final String? phone;
  final String accessRole; // Caregiver, Full Access, View Only
  final bool sharedReminders;
  final String inviteCode;
  final String? linkedUid;
  final bool isConnected;

  const FamilyMember(
    this.name,
    this.relation,
    this.color, {
    this.id = '',
    this.gender,
    this.dateOfBirth,
    this.email,
    this.phone,
    this.accessRole = 'Caregiver',
    this.sharedReminders = true,
    this.inviteCode = '',
    this.linkedUid,
    this.isConnected = false,
  });

  FamilyMember copyWith({
    String? id,
    String? name,
    String? relation,
    Color? color,
    String? gender,
    String? dateOfBirth,
    String? email,
    String? phone,
    String? accessRole,
    bool? sharedReminders,
    String? inviteCode,
    String? linkedUid,
    bool? isConnected,
  }) {
    return FamilyMember(
      name ?? this.name,
      relation ?? this.relation,
      color ?? this.color,
      id: id ?? this.id,
      gender: gender ?? this.gender,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      accessRole: accessRole ?? this.accessRole,
      sharedReminders: sharedReminders ?? this.sharedReminders,
      inviteCode: inviteCode ?? this.inviteCode,
      linkedUid: linkedUid ?? this.linkedUid,
      isConnected: isConnected ?? this.isConnected,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'relation': relation,
      'color': color.toARGB32(),
      'gender': gender,
      'dateOfBirth': dateOfBirth,
      'email': email,
      'phone': phone,
      'accessRole': accessRole,
      'sharedReminders': sharedReminders,
      'inviteCode': inviteCode,
      'linkedUid': linkedUid,
      'isConnected': isConnected,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  factory FamilyMember.fromMap(Map<String, dynamic> map, String docId) {
    final relation = (map['relation'] as String?) ?? 'Other';
    final colorValue = map['color'] as int?;
    return FamilyMember(
      (map['name'] as String?) ?? '',
      relation,
      colorValue != null ? Color(colorValue) : colorForRelation(relation),
      id: docId,
      gender: map['gender'] as String?,
      dateOfBirth: map['dateOfBirth'] as String?,
      email: map['email'] as String?,
      phone: map['phone'] as String?,
      accessRole: (map['accessRole'] as String?) ?? 'Caregiver',
      sharedReminders: (map['sharedReminders'] as bool?) ?? true,
      inviteCode: (map['inviteCode'] as String?) ??
          'MC-${docId.substring(0, docId.length.clamp(0, 6)).toUpperCase()}',
      linkedUid: map['linkedUid'] as String?,
      isConnected: (map['isConnected'] as bool?) ?? false,
    );
  }
}

class AppNotificationItem {
  final String id;
  final String title;
  final String body;
  final String category; // Upcoming, Reminders, Missed, Family
  final String? medicineId;
  final DateTime createdAt;
  final bool isRead;

  const AppNotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    this.medicineId,
    required this.createdAt,
    this.isRead = false,
  });

  AppNotificationItem copyWith({bool? isRead}) {
    return AppNotificationItem(
      id: id,
      title: title,
      body: body,
      category: category,
      medicineId: medicineId,
      createdAt: createdAt,
      isRead: isRead ?? this.isRead,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'body': body,
        'category': category,
        'medicineId': medicineId,
        'createdAt': Timestamp.fromDate(createdAt),
        'isRead': isRead,
        'channel': 'OneSignal',
      };

  factory AppNotificationItem.fromMap(Map<String, dynamic> map, String docId) {
    final rawCreated = map['createdAt'];
    DateTime parsed;
    if (rawCreated is Timestamp) {
      parsed = rawCreated.toDate();
    } else if (rawCreated is String) {
      parsed = DateTime.tryParse(rawCreated) ?? DateTime.now();
    } else {
      parsed = DateTime.now();
    }
    return AppNotificationItem(
      id: docId,
      title: (map['title'] as String?) ?? '',
      body: (map['body'] as String?) ?? '',
      category: (map['category'] as String?) ?? 'Reminders',
      medicineId: map['medicineId'] as String?,
      createdAt: parsed,
      isRead: (map['isRead'] as bool?) ?? false,
    );
  }
}
