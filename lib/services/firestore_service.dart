import 'dart:math';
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

  static const String _inviteAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static final Random _secureRandom = Random.secure();

  String _generateUniqueInviteCode() {
    final buffer = StringBuffer('MC-');
    for (var i = 0; i < 8; i++) {
      buffer.write(_inviteAlphabet[_secureRandom.nextInt(_inviteAlphabet.length)]);
    }
    return buffer.toString();
  }

  Future<FamilyMember> saveFamilyMember(FamilyMember member) async {
    final ref = _familyRef;
    if (ref == null) return member;
    final docId = member.id.isNotEmpty ? member.id : ref.doc().id;
    final code = member.inviteCode.isNotEmpty
        ? member.inviteCode
        : _generateUniqueInviteCode();
    final saved = member.copyWith(id: docId, inviteCode: code);
    await ref.doc(docId).set(saved.toMap(), SetOptions(merge: true));
    return saved;
  }

  Future<void> deleteFamilyMember(String id) async {
    final ref = _familyRef;
    if (ref == null) return;
    await ref.doc(id).delete();
  }

  // --- Family Invites & Real Data Sync ---

  String extractInviteCode(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.contains('/invite/')) {
      return trimmed.split('/invite/').last.split('?').first.trim().toUpperCase();
    }
    return trimmed.toUpperCase();
  }

  Future<String> createFamilyInvite({FamilyMember? member}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('Please sign in to create an invite');
    }

    var code = member?.inviteCode.isNotEmpty == true
        ? member!.inviteCode.toUpperCase()
        : _generateUniqueInviteCode();

    // Ensure no collision with another user's active invite in Firestore
    if (member == null || member.inviteCode.isEmpty) {
      for (var attempt = 0; attempt < 5; attempt++) {
        final existing = await _db.collection('family_invites').doc(code).get();
        if (!existing.exists) break;
        code = _generateUniqueInviteCode();
      }
    }

    await _db.collection('family_invites').doc(code).set({
      'inviteCode': code,
      'ownerUid': user.uid,
      'ownerName': user.displayName ?? 'MediCare User',
      'ownerEmail': user.email ?? '',
      'memberId': member?.id ?? '',
      'memberName': member?.name ?? '',
      'relation': member?.relation ?? 'Other',
      'accessRole': member?.accessRole ?? 'Caregiver',
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    return code;
  }

  Future<String> acceptFamilyInvite(String rawCodeOrUrl) async {
    final acceptor = FirebaseAuth.instance.currentUser;
    if (acceptor == null) {
      throw Exception('Please sign in first to accept an invitation');
    }

    final code = extractInviteCode(rawCodeOrUrl);
    if (code.isEmpty) {
      throw Exception('Please enter a valid invite code or link');
    }

    final inviteDoc = await _db.collection('family_invites').doc(code).get();
    if (!inviteDoc.exists || inviteDoc.data() == null) {
      throw Exception('Invite code "$code" not found');
    }

    final data = inviteDoc.data()!;
    final ownerUid = (data['ownerUid'] as String?) ?? '';
    if (ownerUid.isEmpty) {
      throw Exception('Invalid invitation record');
    }
    if (ownerUid == acceptor.uid) {
      throw Exception('You cannot accept your own invitation on the same account');
    }

    final acceptorName = (acceptor.displayName?.trim().isNotEmpty == true)
        ? acceptor.displayName!.trim()
        : (acceptor.email?.split('@').first ?? 'Family Member');
    final acceptorEmail = acceptor.email ?? '';
    final relation = (data['relation'] as String?) ?? 'Other';
    final accessRole = (data['accessRole'] as String?) ?? 'Caregiver';
    final existingMemberId = (data['memberId'] as String?) ?? '';

    // 1. Mark invite as accepted
    await _db.collection('family_invites').doc(code).set({
      'status': 'accepted',
      'acceptedByUid': acceptor.uid,
      'acceptedByName': acceptorName,
      'acceptedByEmail': acceptorEmail,
      'acceptedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    // 2. Link / create member profile in owner's family_members
    final ownerFamilyRef =
        _db.collection('users').doc(ownerUid).collection('family_members');
    final targetMemberId = existingMemberId.isNotEmpty
        ? existingMemberId
        : ownerFamilyRef.doc().id;

    final memberProfile = FamilyMember(
      acceptorName,
      relation,
      FamilyMember.colorForRelation(relation),
      id: targetMemberId,
      email: acceptorEmail,
      accessRole: accessRole,
      sharedReminders: true,
      inviteCode: code,
      linkedUid: acceptor.uid,
      isConnected: true,
    );
    await ownerFamilyRef
        .doc(targetMemberId)
        .set(memberProfile.toMap(), SetOptions(merge: true));

    // 3. Copy acceptor's existing medicines & history into owner's care workspace
    final acceptorMedsSnap = await _db
        .collection('users')
        .doc(acceptor.uid)
        .collection('medicines')
        .get();
    final ownerMedsRef =
        _db.collection('users').doc(ownerUid).collection('medicines');

    for (final doc in acceptorMedsSnap.docs) {
      final med = MedicineReminder.fromMap(doc.data(), doc.id).copyWith(
        familyMemberId: targetMemberId,
        familyMemberName: acceptorName,
      );
      await ownerMedsRef.doc(doc.id).set(med.toMap(), SetOptions(merge: true));
    }

    final acceptorHistSnap = await _db
        .collection('users')
        .doc(acceptor.uid)
        .collection('history')
        .get();
    final ownerHistRef =
        _db.collection('users').doc(ownerUid).collection('history');

    for (final doc in acceptorHistSnap.docs) {
      final hist = MedicineHistory.fromMap(doc.data(), doc.id);
      await ownerHistRef.doc(doc.id).set({
        ...hist.toMap(),
        'familyMemberName': acceptorName,
      }, SetOptions(merge: true));
    }

    // 4. Notify owner in Notification Center
    await _db
        .collection('users')
        .doc(ownerUid)
        .collection('notifications')
        .add(
          AppNotificationItem(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            title: 'Family Care Synced',
            body:
                '$acceptorName accepted your invitation ($accessRole). ${acceptorMedsSnap.docs.length} medicine(s) synced.',
            category: 'Family',
            createdAt: DateTime.now(),
          ).toMap(),
        );

    return data['ownerName'] as String? ?? 'Caregiver';
  }

  Future<int> syncConnectedMemberData(FamilyMember member) async {
    final uid = _uid;
    final linkedUid = member.linkedUid;
    if (uid == null || linkedUid == null || linkedUid.isEmpty) return 0;

    final memberMedsSnap = await _db
        .collection('users')
        .doc(linkedUid)
        .collection('medicines')
        .get();
    final ownerMedsRef = _medicinesRef;
    if (ownerMedsRef == null) return 0;

    for (final doc in memberMedsSnap.docs) {
      final med = MedicineReminder.fromMap(doc.data(), doc.id).copyWith(
        familyMemberId: member.id,
        familyMemberName: member.name,
      );
      await ownerMedsRef.doc(doc.id).set(med.toMap(), SetOptions(merge: true));
    }

    final memberHistSnap = await _db
        .collection('users')
        .doc(linkedUid)
        .collection('history')
        .get();
    final ownerHistRef = _historyRef;
    if (ownerHistRef != null) {
      for (final doc in memberHistSnap.docs) {
        final hist = MedicineHistory.fromMap(doc.data(), doc.id);
        await ownerHistRef.doc(doc.id).set({
          ...hist.toMap(),
          'familyMemberName': member.name,
        }, SetOptions(merge: true));
      }
    }

    return memberMedsSnap.docs.length;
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
