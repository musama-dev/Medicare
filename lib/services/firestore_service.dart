import 'dart:async';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get_storage/get_storage.dart';
import '../models/medicine_models.dart';
import 'notification_service.dart';
import 'onesignal_service.dart';

class FirestoreService {
  FirestoreService._();

  static final FirestoreService instance = FirestoreService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final GetStorage _storage = GetStorage();
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _medicinesSub;

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  Future<String?> _resolveLinkedUid(String? familyMemberId) async {
    if (familyMemberId == null ||
        familyMemberId.isEmpty ||
        familyMemberId.startsWith('inviter_')) {
      return null;
    }
    final cached = _readCache('family_members')
        .map((f) => FamilyMember.fromMap(f, (f['id'] as String?) ?? ''))
        .where((f) => f.id == familyMemberId)
        .firstOrNull;
    if (cached?.linkedUid != null && cached!.linkedUid!.isNotEmpty) {
      return cached.linkedUid;
    }
    try {
      final members = await getFamilyMembers();
      final match =
          members.where((f) => f.id == familyMemberId).firstOrNull;
      if (match?.linkedUid != null && match!.linkedUid!.isNotEmpty) {
        return match.linkedUid;
      }
    } catch (_) {}
    return null;
  }

  void startRealtimeMedicineSync({
    void Function(List<MedicineReminder> medicines)? onChanged,
  }) {
    final ref = _medicinesRef;
    if (ref == null) return;
    _medicinesSub?.cancel();
    _medicinesSub = ref.snapshots().listen(
      (snapshot) {
        final list = snapshot.docs
            .map((doc) => MedicineReminder.fromMap(doc.data(), doc.id))
            .toList();
        _writeCache('medicines', list.map((m) => m.toMap()).toList());
        NotificationService().scheduleAllMedicines(list);
        onChanged?.call(list);
      },
      onError: (e) => debugPrint('Realtime medicine sync error: $e'),
    );
  }

  Future<void> stopRealtimeMedicineSync() async {
    await _medicinesSub?.cancel();
    _medicinesSub = null;
  }

  String? _cacheKey(String collection) =>
      _uid == null ? null : 'cache_${_uid}_$collection';

  dynamic _toJsonSafe(dynamic value) {
    if (value is Timestamp) {
      return value.toDate().toIso8601String();
    }
    if (value is FieldValue) {
      return DateTime.now().toIso8601String();
    }
    if (value is Map) {
      return {
        for (final entry in value.entries)
          entry.key.toString(): _toJsonSafe(entry.value),
      };
    }
    if (value is List) {
      return value.map(_toJsonSafe).toList();
    }
    return value;
  }

  void _writeCache(String collection, List<Map<String, dynamic>> items) {
    final key = _cacheKey(collection);
    if (key == null) return;
    try {
      _storage.write(key, items.map(_toJsonSafe).toList());
    } catch (e) {
      debugPrint('Local cache write error ($collection): $e');
    }
  }

  List<Map<String, dynamic>> _readCache(String collection) {
    final key = _cacheKey(collection);
    if (key == null) return const [];
    try {
      final raw = _storage.read(key);
      if (raw is List) {
        return raw
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();
      }
    } catch (e) {
      debugPrint('Local cache read error ($collection): $e');
    }
    return const [];
  }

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
    try {
      final snapshot = await ref.get();
      final list = snapshot.docs
          .map((doc) => MedicineReminder.fromMap(doc.data(), doc.id))
          .toList();
      _writeCache('medicines', list.map((m) => m.toMap()).toList());
      return list;
    } catch (e) {
      debugPrint('Firestore getMedicines fallback to local cache: $e');
      return _readCache('medicines')
          .map((m) => MedicineReminder.fromMap(m, (m['id'] as String?) ?? ''))
          .toList();
    }
  }

  Future<void> saveMedicine(MedicineReminder medicine) async {
    final cached = _readCache('medicines')
        .map((m) => MedicineReminder.fromMap(m, (m['id'] as String?) ?? ''))
        .toList();
    final idx = cached.indexWhere((m) => m.id == medicine.id);
    if (idx >= 0) {
      cached[idx] = medicine;
    } else {
      cached.add(medicine);
    }
    _writeCache('medicines', cached.map((m) => m.toMap()).toList());

    final ref = _medicinesRef;
    if (ref == null) return;
    await ref.doc(medicine.id).set(medicine.toMap(), SetOptions(merge: true));

    // Mirror to linked family member's own account so their app schedules alarms automatically
    final linkedUid = await _resolveLinkedUid(medicine.familyMemberId);
    if (linkedUid != null && linkedUid != _uid) {
      try {
        final memberMedicine = MedicineReminder(
          id: medicine.id,
          name: medicine.name,
          dosage: medicine.dosage,
          type: medicine.type,
          time: medicine.time,
          timeOfDay: medicine.timeOfDay,
          startDate: medicine.startDate,
          endDate: medicine.endDate,
          frequency: medicine.frequency,
          status: medicine.status,
          dosesPerDay: medicine.dosesPerDay,
          reminderTimes: medicine.reminderTimes,
          selectedWeekdays: medicine.selectedWeekdays,
          customDaySchedules: medicine.customDaySchedules,
          instructions: medicine.instructions,
          doses: medicine.doses,
        );
        await _db
            .collection('users')
            .doc(linkedUid)
            .collection('medicines')
            .doc(medicine.id)
            .set(memberMedicine.toMap(), SetOptions(merge: true));

        final senderName =
            FirebaseAuth.instance.currentUser?.displayName ?? 'Caregiver';
        await _db
            .collection('users')
            .doc(linkedUid)
            .collection('notifications')
            .add(
              AppNotificationItem(
                id: DateTime.now().millisecondsSinceEpoch.toString(),
                title: 'New Medicine Scheduled',
                body:
                    '$senderName scheduled ${medicine.name} (${medicine.dosage}) at ${medicine.time}.',
                category: 'Reminders',
                medicineId: medicine.id,
                createdAt: DateTime.now(),
              ).toMap(),
            );

        await OneSignalService().sendMedicinePushNotification(
          title: '💊 New Medicine Scheduled',
          body:
              '$senderName scheduled ${medicine.name} (${medicine.dosage}) at ${medicine.time}. Open app to sync alarm.',
          medicineId: medicine.id,
          category: 'Reminders',
          targetUid: linkedUid,
        );
      } catch (e) {
        debugPrint('Mirror medicine to linked member skipped: $e');
      }
    }

    // Schedule (or cancel if Taken) OneSignal cloud push for exact dose time
    if (medicine.status == 'Taken') {
      unawaited(OneSignalService().cancelMedicineCloudAlarms(medicine.id));
    } else {
      unawaited(OneSignalService().scheduleMedicineCloudAlarms(medicine));
    }
  }

  Future<void> deleteMedicine(String id) async {
    final existingCached = _readCache('medicines')
        .map((m) => MedicineReminder.fromMap(m, (m['id'] as String?) ?? ''))
        .where((m) => m.id == id)
        .firstOrNull;
    final linkedUid =
        await _resolveLinkedUid(existingCached?.familyMemberId);

    final cached = _readCache('medicines')
        .where((m) => m['id'] != id)
        .toList();
    _writeCache('medicines', cached);

    final ref = _medicinesRef;
    if (ref == null) return;
    await ref.doc(id).delete();
    unawaited(OneSignalService().cancelMedicineCloudAlarms(id));

    if (linkedUid != null && linkedUid != _uid) {
      try {
        await _db
            .collection('users')
            .doc(linkedUid)
            .collection('medicines')
            .doc(id)
            .delete();
      } catch (e) {
        debugPrint('Mirror delete to linked member skipped: $e');
      }
    }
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

      // Mirror dose log to linked family member's history
      final linkedUid = await _resolveLinkedUid(medicine.familyMemberId);
      if (linkedUid != null && linkedUid != _uid) {
        try {
          final memberHistDoc = _db
              .collection('users')
              .doc(linkedUid)
              .collection('history')
              .doc();
          final memberEntry = MedicineHistory(
            id: memberHistDoc.id,
            medicineId: medicine.id,
            doseId: doseId,
            name: medicine.name,
            dosage: matchedDose.dosage,
            type: medicine.type,
            scheduledTime: matchedDose.time,
            takenAt: DateTime.now(),
            status: nextStatus,
            isTaken: nextStatus == 'Taken',
          );
          await memberHistDoc.set(memberEntry.toMap());
        } catch (e) {
          debugPrint('Mirror dose history to linked member skipped: $e');
        }
      }
    }
  }

  // --- History ---

  Future<List<MedicineHistory>> getHistory() async {
    final ref = _historyRef;
    if (ref == null) return [];
    try {
      final snapshot = await ref.orderBy('takenAt', descending: true).get();
      final list = snapshot.docs
          .map((doc) => MedicineHistory.fromMap(doc.data(), doc.id))
          .toList();
      _writeCache('history', list.map((h) => h.toMap()).toList());
      return list;
    } catch (e) {
      debugPrint('Firestore getHistory fallback to local cache: $e');
      return _readCache('history')
          .map((h) => MedicineHistory.fromMap(h, (h['id'] as String?) ?? ''))
          .toList();
    }
  }

  Future<void> saveHistoryEntry(MedicineHistory entry) async {
    final cached = _readCache('history')
        .map((h) => MedicineHistory.fromMap(h, (h['id'] as String?) ?? ''))
        .toList();
    final idx = cached.indexWhere((h) => h.id == entry.id);
    if (idx >= 0) {
      cached[idx] = entry;
    } else {
      cached.insert(0, entry);
    }
    _writeCache('history', cached.map((h) => h.toMap()).toList());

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
    await saveHistoryEntry(entry);
  }

  Future<void> deleteHistoryEntry(String id) async {
    final cached = _readCache('history')
        .where((h) => h['id'] != id)
        .toList();
    _writeCache('history', cached);

    final ref = _historyRef;
    if (ref == null) return;
    await ref.doc(id).delete();
  }

  // --- Family Members ---

  Future<List<FamilyMember>> getFamilyMembers() async {
    final ref = _familyRef;
    if (ref == null) return [];
    try {
      final snapshot = await ref.get();
      final list = snapshot.docs
          .map((doc) => FamilyMember.fromMap(doc.data(), doc.id))
          .toList();
      _writeCache('family_members', list.map((f) => f.toMap()).toList());
      return list;
    } catch (e) {
      debugPrint('Firestore getFamilyMembers fallback to local cache: $e');
      return _readCache('family_members')
          .map((f) => FamilyMember.fromMap(f, (f['id'] as String?) ?? ''))
          .toList();
    }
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
    final cached = _readCache('family_members')
        .map((f) => FamilyMember.fromMap(f, (f['id'] as String?) ?? ''))
        .toList();
    final idx = cached.indexWhere((f) => f.id == docId);
    if (idx >= 0) {
      cached[idx] = saved;
    } else {
      cached.add(saved);
    }
    _writeCache('family_members', cached.map((f) => f.toMap()).toList());

    await ref.doc(docId).set(saved.toMap(), SetOptions(merge: true));
    return saved;
  }

  Future<void> deleteFamilyMember(String id) async {
    final cached = _readCache('family_members')
        .where((f) => f['id'] != id)
        .toList();
    _writeCache('family_members', cached);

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

    final ownerName = (data['ownerName'] as String?)?.trim().isNotEmpty == true
        ? (data['ownerName'] as String).trim()
        : 'Caregiver';
    final ownerEmail = (data['ownerEmail'] as String?) ?? '';

    // 2b. Save inviter in acceptor's own family_members so acceptor sees who invited them
    final inviterProfile = FamilyMember(
      ownerName,
      'Caregiver (Invited You)',
      FamilyMember.colorForRelation('Caregiver'),
      id: 'inviter_$ownerUid',
      email: ownerEmail,
      accessRole: accessRole,
      sharedReminders: true,
      inviteCode: code,
      linkedUid: ownerUid,
      isConnected: true,
    );
    await saveFamilyMember(inviterProfile);

    // 3. Copy acceptor's existing medicines & history into owner's care workspace
    final acceptorMedsSnap = await _db
        .collection('users')
        .doc(acceptor.uid)
        .collection('medicines')
        .get();
    final ownerMedsRef =
        _db.collection('users').doc(ownerUid).collection('medicines');

    var syncedMedCount = 0;
    for (final doc in acceptorMedsSnap.docs) {
      final parsed = MedicineReminder.fromMap(doc.data(), doc.id);
      // Only sync acceptor's own personal medicines, never third-party family members' data
      if (parsed.familyMemberId != null && parsed.familyMemberId!.isNotEmpty) {
        continue;
      }
      final med = parsed.copyWith(
        familyMemberId: targetMemberId,
        familyMemberName: acceptorName,
      );
      await ownerMedsRef.doc(doc.id).set(med.toMap(), SetOptions(merge: true));
      syncedMedCount++;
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
      final histMember = hist.familyMemberName?.trim() ?? '';
      if (histMember.isNotEmpty &&
          histMember != 'Myself' &&
          histMember != acceptorName) {
        continue;
      }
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
                '$acceptorName accepted your invitation ($accessRole). $syncedMedCount medicine(s) synced.',
            category: 'Family',
            createdAt: DateTime.now(),
          ).toMap(),
        );

    // 4b. Notify acceptor in their Notification Center
    await _db
        .collection('users')
        .doc(acceptor.uid)
        .collection('notifications')
        .add(
          AppNotificationItem(
            id: (DateTime.now().millisecondsSinceEpoch + 1).toString(),
            title: 'Connected with $ownerName',
            body:
                'You joined $ownerName\'s family care circle ($accessRole). Your medicines & reminders are synced.',
            category: 'Family',
            createdAt: DateTime.now(),
          ).toMap(),
        );

    return ownerName;
  }

  Future<int> syncConnectedMemberData(FamilyMember member) async {
    // Joiner cannot pull Inviter's personal medicines/history
    if (member.id.startsWith('inviter_')) return 0;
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

    var syncedCount = 0;
    for (final doc in memberMedsSnap.docs) {
      final parsed = MedicineReminder.fromMap(doc.data(), doc.id);
      // Only sync this member's own personal medicines, never third-party members' data
      if (parsed.familyMemberId != null && parsed.familyMemberId!.isNotEmpty) {
        continue;
      }
      final med = parsed.copyWith(
        familyMemberId: member.id,
        familyMemberName: member.name,
      );
      await ownerMedsRef.doc(doc.id).set(med.toMap(), SetOptions(merge: true));
      syncedCount++;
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
        final histMember = hist.familyMemberName?.trim() ?? '';
        if (histMember.isNotEmpty &&
            histMember != 'Myself' &&
            histMember != member.name) {
          continue;
        }
        await ownerHistRef.doc(doc.id).set({
          ...hist.toMap(),
          'familyMemberName': member.name,
        }, SetOptions(merge: true));
      }
    }

    return syncedCount;
  }

  // --- Notifications ---

  Future<List<AppNotificationItem>> getNotifications() async {
    final ref = _notificationsRef;
    if (ref == null) return [];
    try {
      final snapshot = await ref.orderBy('createdAt', descending: true).get();
      final list = snapshot.docs
          .map((doc) => AppNotificationItem.fromMap(doc.data(), doc.id))
          .toList();
      _writeCache('notifications', list.map((n) => n.toMap()).toList());
      return list;
    } catch (e) {
      debugPrint('Error loading notifications, using local cache: $e');
      return _readCache('notifications')
          .map((n) => AppNotificationItem.fromMap(n, (n['id'] as String?) ?? ''))
          .toList();
    }
  }

  Future<void> saveNotification(AppNotificationItem item) async {
    final ref = _notificationsRef;
    final docId =
        item.id.isNotEmpty ? item.id : (ref?.doc().id ?? DateTime.now().microsecondsSinceEpoch.toString());
    final savedItem = AppNotificationItem(
      id: docId,
      title: item.title,
      body: item.body,
      category: item.category,
      medicineId: item.medicineId,
      createdAt: item.createdAt,
      isRead: item.isRead,
    );

    final cached = _readCache('notifications')
        .map((n) => AppNotificationItem.fromMap(n, (n['id'] as String?) ?? ''))
        .toList();
    final idx = cached.indexWhere((n) => n.id == docId);
    if (idx >= 0) {
      cached[idx] = savedItem;
    } else {
      cached.insert(0, savedItem);
    }
    _writeCache('notifications', cached.map((n) => n.toMap()).toList());

    if (ref == null) return;
    await ref.doc(docId).set(savedItem.toMap(), SetOptions(merge: true));
  }

  Future<void> markAllNotificationsRead(List<AppNotificationItem> items) async {
    final updated = items.map((n) => n.copyWith(isRead: true)).toList();
    _writeCache('notifications', updated.map((n) => n.toMap()).toList());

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

  Future<void> saveUserSettings(Map<String, dynamic> settings) async {
    final doc = _userDoc;
    if (doc == null) return;
    try {
      await doc.set(
        {...settings, 'updatedAt': FieldValue.serverTimestamp()},
        SetOptions(merge: true),
      );
    } catch (e) {
      debugPrint('Could not sync user settings to Firestore: $e');
    }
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

  Future<void> updateUserPhoto(String? photoBase64) async {
    final doc = _userDoc;
    if (doc == null) return;
    await doc.set(
      {'photoBase64': photoBase64, 'updatedAt': FieldValue.serverTimestamp()},
      SetOptions(merge: true),
    );
  }
}
