import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/medicine_models.dart';

class FirestoreService {
  FirestoreService._();

  static final FirestoreService instance = FirestoreService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  DocumentReference<Map<String, dynamic>>? get _userDoc =>
      _uid == null ? null : _db.collection('users').doc(_uid);

  CollectionReference<Map<String, dynamic>>? get _medicinesRef =>
      _userDoc?.collection('medicines');

  CollectionReference<Map<String, dynamic>>? get _historyRef =>
      _userDoc?.collection('history');

  CollectionReference<Map<String, dynamic>>? get _familyRef =>
      _userDoc?.collection('family_members');

  CollectionReference<Map<String, dynamic>>? get _notificationsRef =>
      _userDoc?.collection('notifications');

  // --- Medicines ---

  Future<List<MedicineReminder>> getMedicines() async {
    final ref = _medicinesRef;
    if (ref == null) return [];
    final snapshot = await ref.get();
    return snapshot.docs
        .map((doc) => MedicineReminder.fromMap(doc.data(), doc.id))
        .toList();
  }

  Future<void> saveMedicine(MedicineReminder medicine) async {
    final ref = _medicinesRef;
    if (ref == null) return;
    await ref.doc(medicine.id).set(medicine.toMap(), SetOptions(merge: true));
  }

  Future<void> deleteMedicine(String id) async {
    final ref = _medicinesRef;
    if (ref == null) return;
    await ref.doc(id).delete();
  }

  Future<void> updateDoseStatus({
    required MedicineReminder medicine,
    required String doseId,
    required String nextStatus,
  }) async {
    final updatedDoses = medicine.doses
        .map((d) => d.id == doseId ? d.copyWith(status: nextStatus) : d)
        .toList();

    final allTaken =
        updatedDoses.isNotEmpty && updatedDoses.every((d) => d.status == 'Taken');
    final anyMissed = updatedDoses.any((d) => d.status == 'Missed');
    final nextMedicineStatus =
        allTaken ? 'Taken' : (anyMissed ? 'Missed' : 'Upcoming');

    final updatedMedicine = medicine.copyWith(
      status: nextMedicineStatus,
      doses: updatedDoses,
    );
    await saveMedicine(updatedMedicine);

    final matchedDose = updatedDoses.where((d) => d.id == doseId).firstOrNull;
    if (matchedDose != null &&
        (nextStatus == 'Taken' || nextStatus == 'Missed')) {
      final histRef = _historyRef;
      if (histRef != null) {
        final doc = histRef.doc();
        final entry = MedicineHistory(
          id: doc.id,
          medicineId: medicine.id,
          doseId: doseId,
          name: medicine.name,
          dosage: matchedDose.dosage,
          type: medicine.type,
          scheduledTime: matchedDose.time,
          familyMemberName: medicine.familyMemberName,
          takenAt: DateTime.now(),
          status: nextStatus,
          isTaken: nextStatus == 'Taken',
        );
        await doc.set(entry.toMap());
      }
    }
  }

  // --- History ---

  Future<List<MedicineHistory>> getHistory() async {
    final ref = _historyRef;
    if (ref == null) return [];
    final snapshot = await ref.orderBy('takenAt', descending: true).get();
    return snapshot.docs
        .map((doc) => MedicineHistory.fromMap(doc.data(), doc.id))
        .toList();
  }

  Future<void> saveHistoryEntry(MedicineHistory entry) async {
    final ref = _historyRef;
    if (ref == null) return;
    await ref.doc(entry.id).set(entry.toMap(), SetOptions(merge: true));
  }

  Future<void> logMedicineHistory({
    required MedicineReminder medicine,
    required String status,
  }) async {
    final ref = _historyRef;
    if (ref == null) return;
    final doc = ref.doc();
    final entry = MedicineHistory(
      id: doc.id,
      medicineId: medicine.id,
      name: medicine.name,
      dosage: medicine.dosage,
      type: medicine.type,
      scheduledTime: medicine.time,
      familyMemberName: medicine.familyMemberName,
      takenAt: DateTime.now(),
      status: status,
      isTaken: status == 'Taken',
    );
    await doc.set(entry.toMap());
  }

  Future<void> deleteHistoryEntry(String id) async {
    final ref = _historyRef;
    if (ref == null) return;
    await ref.doc(id).delete();
  }

  // --- Family Members ---

  Future<List<FamilyMember>> getFamilyMembers() async {
    final ref = _familyRef;
    if (ref == null) return [];
    final snapshot = await ref.get();
    return snapshot.docs
        .map((doc) => FamilyMember.fromMap(doc.data(), doc.id))
        .toList();
  }

  Future<FamilyMember> saveFamilyMember(FamilyMember member) async {
    final ref = _familyRef;
    if (ref == null) return member;
    final docId = member.id.isNotEmpty ? member.id : ref.doc().id;
    final code = member.inviteCode.isNotEmpty
        ? member.inviteCode
        : 'MC-${docId.substring(0, docId.length.clamp(0, 6)).toUpperCase()}';
    final saved = member.copyWith(id: docId, inviteCode: code);
    await ref.doc(docId).set(saved.toMap(), SetOptions(merge: true));
    return saved;
  }

  Future<void> deleteFamilyMember(String id) async {
    final ref = _familyRef;
    if (ref == null) return;
    await ref.doc(id).delete();
  }

  // --- Notifications ---

  Future<List<AppNotificationItem>> getNotifications() async {
    final ref = _notificationsRef;
    if (ref == null) return [];
    try {
      final snapshot = await ref.orderBy('createdAt', descending: true).get();
      return snapshot.docs
          .map((doc) => AppNotificationItem.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      debugPrint('Error loading notifications: $e');
      return [];
    }
  }

  Future<void> saveNotification(AppNotificationItem item) async {
    final ref = _notificationsRef;
    if (ref == null) return;
    final docId = item.id.isNotEmpty ? item.id : ref.doc().id;
    await ref.doc(docId).set(
          AppNotificationItem(
            id: docId,
            title: item.title,
            body: item.body,
            category: item.category,
            medicineId: item.medicineId,
            createdAt: item.createdAt,
            isRead: item.isRead,
          ).toMap(),
          SetOptions(merge: true),
        );
  }

  Future<void> markAllNotificationsRead(List<AppNotificationItem> items) async {
    final ref = _notificationsRef;
    if (ref == null) return;
    final batch = _db.batch();
    for (final item in items) {
      if (!item.isRead) {
        batch.set(
          ref.doc(item.id),
          {'isRead': true},
          SetOptions(merge: true),
        );
      }
    }
    await batch.commit();
  }

  Future<void> updateUserName(String fullName) async {
    final doc = _userDoc;
    if (doc == null) return;
    await FirebaseAuth.instance.currentUser?.updateDisplayName(fullName);
    await doc.set(
      {'fullName': fullName, 'updatedAt': FieldValue.serverTimestamp()},
      SetOptions(merge: true),
    );
  }
}
