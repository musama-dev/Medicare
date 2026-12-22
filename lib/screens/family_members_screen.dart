import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../models/medicine_models.dart';
import '../routes/app_routes.dart';
import '../services/email_service.dart';
import '../services/firestore_service.dart';
import '../services/notification_service.dart';
import '../widgets/app_navigation_drawer.dart';
import 'add_medicine_screen.dart';
import 'app_widgets.dart';
import 'medicine_reminders_screen.dart';

class FamilyMembersScreen extends StatefulWidget {
  static final List<FamilyMember> members = [];

  const FamilyMembersScreen({super.key});

  @override
  State<FamilyMembersScreen> createState() => _FamilyMembersScreenState();
}

class _FamilyMembersScreenState extends State<FamilyMembersScreen> {
  static const _relations = [
    'Mother',
    'Father',
    'Spouse',
    'Son',
    'Daughter',
    'Brother',
    'Sister',
    'Other',
  ];
  static const _genders = ['Male', 'Female', 'Other'];
  static const _roles = ['Caregiver', 'Full Access', 'View Only'];

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadFromFirestore();
  }

  Future<void> _loadFromFirestore() async {
    setState(() => _isLoading = true);
    try {
      final list = await FirestoreService.instance.getFamilyMembers();
      if (!mounted) return;
      setState(() {
        FamilyMembersScreen.members
          ..clear()
          ..addAll(list);
      });
    } catch (e) {
      debugPrint('Error loading family members from Firestore: $e');
      if (mounted) {
        showAppSnack(
          context,
          message: 'Failed to load family members',
          backgroundColor: AppColors.error,
          icon: Icons.error_outline_rounded,
          iconColor: Colors.white,
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _roleHint(String role) {
    switch (role) {
      case 'Full Access':
        return 'Can add, edit, and manage all medicines & schedules';
      case 'View Only':
        return 'Can view medication schedules and adherence status only';
      default:
        return 'Can view schedules, log doses & receive dose alerts';
    }
  }

  Future<void> _openMemberFormSheet({FamilyMember? existing, int? index}) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final relCtrl = TextEditingController(text: existing?.relation ?? '');
    final genderCtrl = TextEditingController(text: existing?.gender ?? '');
    final dobCtrl = TextEditingController(text: existing?.dateOfBirth ?? '');
    final emailCtrl = TextEditingController(text: existing?.email ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    String role = existing?.accessRole ?? 'Caregiver';
    bool shared = existing?.sharedReminders ?? true;
    bool sendInviteEmail = existing == null;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setModalState) => ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetCtx).size.height * 0.9,
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              MediaQuery.of(sheetCtx).viewInsets.bottom + 24,
            ),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.border,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.blueSoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.person_add_alt_1_rounded,
                            color: AppColors.blue,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                existing != null
                                    ? 'Edit Family Member'
                                    : 'Add Family Member',
                                style: const TextStyle(
                                  color: AppColors.navy,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const Text(
                                'Manage caregiver access & shared dose alerts',
                                style: TextStyle(
                                  color: AppColors.grey,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => Navigator.pop(sheetCtx),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: AppColors.bg,
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.border),
                            ),
                            child: const Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: AppColors.grey,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    LabeledFormField(
                      label: 'Full Name',
                      child: TextFormField(
                        controller: nameCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: appInputDecoration(
                          'Enter full name',
                          Icons.person_outline_rounded,
                        ),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Name is required'
                            : null,
                      ),
                    ),
                    const SizedBox(height: 12),
                    LabeledFormField(
                      label: 'Relationship',
                      child: DropdownPickerField(
                        controller: relCtrl,
                        hint: 'Select relationship',
                        icon: Icons.people_outline_rounded,
                        options: _relations,
                        validator: (v) => v == null || v.isEmpty
                            ? 'Relationship is required'
                            : null,
                        onChanged: () => setModalState(() {}),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: LabeledFormField(
                            label: 'Gender',
                            child: DropdownPickerField(
                              controller: genderCtrl,
                              hint: 'Gender',
                              icon: Icons.wc_rounded,
                              options: _genders,
                              validator: (v) =>
                                  v == null || v.isEmpty ? 'Required' : null,
                              onChanged: () => setModalState(() {}),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: LabeledFormField(
                            label: 'Date of Birth',
                            child: TextFormField(
                              controller: dobCtrl,
                              readOnly: true,
                              canRequestFocus: false,
                              onTap: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: DateTime(1995),
                                  firstDate: DateTime(1900),
                                  lastDate: DateTime.now(),
                                );
                                if (picked == null) return;
                                final d = picked.day.toString().padLeft(2, '0');
                                final m =
                                    picked.month.toString().padLeft(2, '0');
                                dobCtrl.text = '$d/$m/${picked.year}';
                              },
                              decoration: appInputDecoration(
                                'DD/MM/YYYY',
                                Icons.calendar_today_outlined,
                              ),
                              validator: (v) =>
                                  v == null || v.isEmpty ? 'Required' : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    LabeledFormField(
                      label: 'Caretaker Email (For Invite & Alerts)',
                      child: TextFormField(
                        controller: emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        onChanged: (_) => setModalState(() {}),
                        decoration: appInputDecoration(
                          'caretaker@example.com',
                          Icons.email_outlined,
                        ),
                        validator: (v) {
                          final trimmed = v?.trim() ?? '';
                          if (trimmed.isNotEmpty &&
                              !GetUtils.isEmail(trimmed)) {
                            return 'Enter a valid email address';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    LabeledFormField(
                      label: 'Phone Number',
                      child: TextFormField(
                        controller: phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: appInputDecoration(
                          '+92 300 1234567',
                          Icons.phone_outlined,
                        ),
                        validator: (v) {
                          final digits =
                              (v ?? '').replaceAll(RegExp(r'[^0-9]'), '');
                          if ((v?.trim().isNotEmpty ?? false) &&
                              digits.length < 7) {
                            return 'Enter a valid phone number';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Access Management Role',
                      style: TextStyle(
                        color: AppColors.navy,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final r in _roles)
                          ChoiceChip(
                            label: Text(r),
                            selected: role == r,
                            onSelected: (_) => setModalState(() => role = r),
                            shape: const StadiumBorder(),
                            selectedColor: AppColors.blue,
                            backgroundColor: AppColors.bg,
                            side: BorderSide(
                              color:
                                  role == r ? AppColors.blue : AppColors.border,
                            ),
                            labelStyle: TextStyle(
                              color: role == r ? Colors.white : AppColors.navy,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                            showCheckmark: false,
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _roleHint(role),
                      style: const TextStyle(
                        color: AppColors.grey,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Shared Medicine Reminders',
                        style: TextStyle(
                          color: AppColors.navy,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: const Text(
                        'Send OneSignal & email alerts for shared doses',
                        style: TextStyle(color: AppColors.grey, fontSize: 12),
                      ),
                      value: shared,
                      onChanged: (v) => setModalState(() => shared = v),
                      activeThumbColor: Colors.white,
                      activeTrackColor: AppColors.blue,
                    ),
                    if (emailCtrl.text.trim().isNotEmpty)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Send Invite Link to Email',
                          style: TextStyle(
                            color: AppColors.navy,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: const Text(
                          'Send unique invite link for instant sync',
                          style: TextStyle(color: AppColors.grey, fontSize: 12),
                        ),
                        value: sendInviteEmail,
                        onChanged: (v) =>
                            setModalState(() => sendInviteEmail = v),
                        activeThumbColor: Colors.white,
                        activeTrackColor: AppColors.green,
                      ),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 50,
                      child: ElevatedButton(
                        onPressed: saving
                            ? null
                            : () async {
                                if (!formKey.currentState!.validate()) return;
                                setModalState(() => saving = true);
                                final relation = relCtrl.text;
                                final member = FamilyMember(
                                  nameCtrl.text.trim(),
                                  relation,
                                  FamilyMember.colorForRelation(relation),
                                  id: existing?.id ?? '',
                                  gender: genderCtrl.text,
                                  dateOfBirth: dobCtrl.text,
                                  email: emailCtrl.text.trim(),
                                  phone: phoneCtrl.text.trim(),
                                  accessRole: role,
                                  sharedReminders: shared,
                                  inviteCode: existing?.inviteCode ?? '',
                                  linkedUid: existing?.linkedUid,
                                  isConnected: existing?.isConnected ?? false,
                                );
                                try {
                                  final saved = await FirestoreService.instance
                                      .saveFamilyMember(member);
                                  final hasEmail = saved.email != null &&
                                      saved.email!.trim().isNotEmpty;
                                  bool emailSent = false;
                                  if (hasEmail && sendInviteEmail) {
                                    final code = await FirestoreService.instance
                                        .createFamilyInvite(member: saved);
                                    final inviteLink =
                                        'https://medicare.app/invite/$code';
                                    final senderName = FirebaseAuth.instance
                                            .currentUser?.displayName ??
                                        'MediCare User';
                                    emailSent = await EmailService.instance
                                        .sendFamilyInviteEmail(
                                      recipientEmail: saved.email!.trim(),
                                      caretakerName: saved.name,
                                      senderName: senderName,
                                      relation: saved.relation,
                                      inviteCode: code,
                                      inviteLink: inviteLink,
                                    );
                                  }
                                  if (!mounted || !sheetCtx.mounted) return;
                                  setState(() {
                                    if (index != null) {
                                      FamilyMembersScreen.members[index] =
                                          saved;
                                    } else {
                                      FamilyMembersScreen.members.add(saved);
                                    }
                                  });
                                  Navigator.pop(sheetCtx);
                                  showAppSnack(
                                    this.context,
                                    message: existing != null
                                        ? (sendInviteEmail && hasEmail
                                            ? (emailSent
                                                ? '${saved.name} updated & invite emailed'
                                                : '${saved.name} updated! Invite code: ${saved.inviteCode}')
                                            : '${saved.name} updated')
                                        : (hasEmail && sendInviteEmail
                                            ? (emailSent
                                                ? '${saved.name} added & invite email sent to ${saved.email}'
                                                : '${saved.name} added! Invite code: ${saved.inviteCode}')
                                            : '${saved.name} added to family care'),
                                  );
                                } catch (e) {
                                if (mounted) {
                                  showAppSnack(
                                    this.context,
                                    message: 'Failed to save family member',
                                    backgroundColor: AppColors.error,
                                    icon: Icons.error_outline_rounded,
                                    iconColor: Colors.white,
                                  );
                                }
                              } finally {
                                if (sheetCtx.mounted) {
                                  setModalState(() => saving = false);
                                }
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.blue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.2,
                              ),
                            )
                          : Text(
                              existing != null ? 'Update Member' : 'Save Family Member',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
    );
  }

  Future<void> _openInviteSheet({FamilyMember? member}) async {
    String code = member?.inviteCode.isNotEmpty == true
        ? member!.inviteCode
        : 'MC-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    try {
      code = await FirestoreService.instance.createFamilyInvite(member: member);
    } catch (e) {
      if (mounted) {
        showAppSnack(
          context,
          message: 'Could not create invite: $e',
          backgroundColor: AppColors.error,
          icon: Icons.error_outline_rounded,
          iconColor: Colors.white,
        );
      }
      return;
    }
    if (!mounted) return;
    final inviteLink = 'https://medicare.app/invite/$code';
    final emailCtrl = TextEditingController(text: member?.email ?? '');
    bool sendingEmail = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setModalState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              MediaQuery.of(sheetCtx).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.blueSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.link_rounded, color: AppColors.blue),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          member != null
                              ? 'Invite ${member.name}'
                              : 'Family Care Invitation Link',
                          style: const TextStyle(
                            color: AppColors.navy,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Text(
                          'Share this link or code so they can sync their medicines with you',
                          style: TextStyle(color: AppColors.grey, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.blueSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Invite Code',
                      style: TextStyle(
                        color: AppColors.grey,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SelectableText(
                      code,
                      style: const TextStyle(
                        color: AppColors.blue,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.bg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        inviteLink,
                        style: const TextStyle(
                          color: AppColors.navy,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: inviteLink));
                        Navigator.pop(sheetCtx);
                        showAppSnack(context, message: 'Invitation link copied');
                      },
                      icon: const Icon(Icons.copy_rounded, color: AppColors.blue, size: 20),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: appInputDecoration(
                  'Caretaker email to send invite',
                  Icons.email_outlined,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: sendingEmail
                            ? null
                            : () async {
                                final targetEmail = emailCtrl.text.trim();
                                if (targetEmail.isEmpty) {
                                  showAppSnack(
                                    this.context,
                                    message: 'Please enter a caretaker email',
                                    backgroundColor: AppColors.warning,
                                    icon: Icons.warning_amber_rounded,
                                    iconColor: Colors.white,
                                  );
                                  return;
                                }
                                setModalState(() => sendingEmail = true);
                                final senderName = FirebaseAuth
                                        .instance.currentUser?.displayName ??
                                    'MediCare User';
                                final sent = await EmailService.instance
                                    .sendFamilyInviteEmail(
                                  recipientEmail: targetEmail,
                                  caretakerName: member?.name ?? '',
                                  senderName: senderName,
                                  relation: member?.relation ?? 'Family',
                                  inviteCode: code,
                                  inviteLink: inviteLink,
                                );
                                if (!sheetCtx.mounted || !mounted) return;
                                setModalState(() => sendingEmail = false);
                                Navigator.pop(sheetCtx);
                                showAppSnack(
                                  this.context,
                                  message: sent
                                      ? 'Invite link emailed to $targetEmail'
                                      : 'Invite ready ($code) — configure EmailJS keys to send live email',
                                );
                              },
                        icon: const Icon(Icons.email_outlined, size: 17),
                        label: Text(
                          sendingEmail ? 'Sending...' : 'Email Link',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.blue,
                          side: const BorderSide(color: AppColors.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: inviteLink));
                          Navigator.pop(sheetCtx);
                          showAppSnack(
                            this.context,
                            message:
                                'Invite link & code ($code) copied to clipboard',
                          );
                        },
                        icon: const Icon(Icons.share_rounded, size: 17),
                        label: const Text('Copy Link'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.blue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  }

  void _openAcceptInviteSheet() {
    final codeCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool submitting = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            MediaQuery.of(sheetCtx).viewInsets.bottom + 24,
          ),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Accept Family Invite',
                  style: TextStyle(
                    color: AppColors.navy,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Paste the invite link or code shared by your caregiver to sync your medicines & schedule.',
                  style: TextStyle(color: AppColors.grey, fontSize: 13),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: codeCtrl,
                  decoration: appInputDecoration(
                    'https://medicare.app/invite/MC-... or MC-...',
                    Icons.qr_code_rounded,
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Please enter an invite link or code'
                      : null,
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 50,
                  child: ElevatedButton(
                    onPressed: submitting
                        ? null
                        : () async {
                            if (!formKey.currentState!.validate()) return;
                            setModalState(() => submitting = true);
                            try {
                              final ownerName = await FirestoreService.instance
                                  .acceptFamilyInvite(codeCtrl.text);
                              if (!sheetCtx.mounted || !mounted) return;
                              Navigator.pop(sheetCtx);
                              await _loadFromFirestore();
                              if (!mounted) return;
                              showAppSnack(
                                this.context,
                                message:
                                    'Connected & synced with $ownerName',
                              );
                            } catch (e) {
                              if (mounted) {
                                showAppSnack(
                                  this.context,
                                  message: e
                                      .toString()
                                      .replaceFirst('Exception: ', ''),
                                  backgroundColor: AppColors.error,
                                  icon: Icons.error_outline_rounded,
                                  iconColor: Colors.white,
                                );
                              }
                            } finally {
                              if (sheetCtx.mounted) {
                                setModalState(() => submitting = false);
                              }
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.blue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: submitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.2,
                            ),
                          )
                        : const Text(
                            'Connect & Sync Data',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openMemberManagementSheet(FamilyMember member, int index) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setModalState) {
          final current = FamilyMembersScreen.members[index];
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: current.color.withValues(alpha: 0.14),
                        child: Icon(Icons.person_rounded, color: current.color, size: 28),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              current.name,
                              style: const TextStyle(
                                color: AppColors.navy,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${current.relation} • ${current.email?.isNotEmpty == true ? current.email : 'No email'}',
                              style: const TextStyle(color: AppColors.grey, fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Access Level',
                    style: TextStyle(
                      color: AppColors.navy,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final r in _roles)
                        ChoiceChip(
                          label: Text(r),
                          selected: current.accessRole == r,
                          onSelected: (_) async {
                            final updated = current.copyWith(accessRole: r);
                            setModalState(() {});
                            setState(() => FamilyMembersScreen.members[index] = updated);
                            await FirestoreService.instance.saveFamilyMember(updated);
                          },
                          selectedColor: AppColors.blue,
                          backgroundColor: AppColors.bg,
                          side: BorderSide(
                            color: current.accessRole == r
                                ? AppColors.blue
                                : AppColors.border,
                          ),
                          labelStyle: TextStyle(
                            color: current.accessRole == r
                                ? Colors.white
                                : AppColors.navy,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                          showCheckmark: false,
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Shared Reminders Enabled',
                      style: TextStyle(
                        color: AppColors.navy,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    value: current.sharedReminders,
                    onChanged: (v) async {
                      final updated = current.copyWith(sharedReminders: v);
                      setModalState(() {});
                      setState(() => FamilyMembersScreen.members[index] = updated);
                      await FirestoreService.instance.saveFamilyMember(updated);
                    },
                    activeThumbColor: Colors.white,
                    activeTrackColor: AppColors.blue,
                  ),
                  const SizedBox(height: 12),
                  if (current.id.startsWith('inviter_'))
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.blueSoft,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.blue.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.verified_user_outlined,
                            color: AppColors.blue,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '${current.name} invited you to MediCare. You only see your own medicines & history, while ${current.name} can manage your shared reminders.',
                              style: const TextStyle(
                                color: AppColors.navy,
                                fontSize: 12.5,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...[
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetCtx);
                            Navigator.push(
                              this.context,
                              MaterialPageRoute(
                                builder: (_) => MedicineRemindersScreen(
                                  filterMember: current,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.medication_rounded, size: 18),
                          label: const Text('Manage Medicines'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.blue,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            Navigator.pop(sheetCtx);
                            final added = await Navigator.push<MedicineReminder>(
                              this.context,
                              MaterialPageRoute(
                                builder: (_) => AddMedicineScreen(
                                  initialMember: current,
                                ),
                              ),
                            );
                            if (added != null) {
                              await FirestoreService.instance
                                  .saveMedicine(added);
                              await NotificationService()
                                  .scheduleMedicineAlarms(added);
                              if (!mounted) return;
                              showAppSnack(
                                this.context,
                                message:
                                    '${added.name} scheduled for ${current.name}',
                              );
                            }
                          },
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Add Medicine'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.green,
                            side: BorderSide(
                              color: AppColors.green.withValues(alpha: 0.4),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (current.linkedUid != null &&
                      current.linkedUid!.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () async {
                        Navigator.pop(sheetCtx);
                        final synced = await FirestoreService.instance
                            .syncConnectedMemberData(current);
                        if (!mounted) return;
                        showAppSnack(
                          this.context,
                          message:
                              'Synced $synced medicine(s) from ${current.name}',
                        );
                      },
                      icon: const Icon(Icons.sync_rounded, size: 18),
                      label: Text('Sync Latest Data from ${current.name}'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.blue,
                        side: const BorderSide(color: AppColors.border),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetCtx);
                            _openInviteSheet(member: current);
                          },
                          icon: const Icon(Icons.link_rounded, size: 18),
                          label: const Text('Invite Link'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.blue,
                            side: const BorderSide(color: AppColors.border),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetCtx);
                            _openMemberFormSheet(existing: current, index: index);
                          },
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text('Edit'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.navy,
                            side: const BorderSide(color: AppColors.border),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      IconButton(
                        onPressed: () async {
                          Navigator.pop(sheetCtx);
                          await FirestoreService.instance
                              .deleteFamilyMember(current.id);
                          if (!mounted) return;
                          setState(() => FamilyMembersScreen.members.removeAt(index));
                          showAppSnack(
                            this.context,
                            message: '${current.name} removed',
                            icon: Icons.delete_outline_rounded,
                            iconColor: AppColors.error,
                          );
                        },
                        icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final members = FamilyMembersScreen.members;

    return Scaffold(
      backgroundColor: AppColors.bg,
      drawer: const AppNavigationDrawer(currentRoute: Routes.FAMILY),
      appBar: appBar(
        context,
        'Family Members',
        showBack: false,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => _openInviteSheet(),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    color: AppColors.blueSoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.share_outlined,
                    color: AppColors.blue,
                    size: 18,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.blue,
          onRefresh: _loadFromFirestore,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: appCardDecoration(),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.blueSoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.groups_rounded, color: AppColors.blue, size: 26),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${members.length} Connected Profile${members.length == 1 ? '' : 's'}',
                            style: const TextStyle(
                              color: AppColors.navy,
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          const Text(
                            'Manage caregiver access & shared dose alerts',
                            style: TextStyle(color: AppColors.grey, fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: _openAcceptInviteSheet,
                      child: const Text(
                        'Join',
                        style: TextStyle(color: AppColors.green, fontWeight: FontWeight.w700),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _openInviteSheet(),
                      child: const Text(
                        'Invite',
                        style: TextStyle(color: AppColors.blue, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (_isLoading && members.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 34),
                  child: Center(child: CircularProgressIndicator(color: AppColors.blue)),
                )
              else if (members.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
                  decoration: appCardDecoration(),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: AppColors.blueSoft,
                        child: const Icon(Icons.groups_outlined, color: AppColors.blue, size: 28),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'No family members added yet',
                        style: TextStyle(
                          color: AppColors.navy,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Add parents, children, or caregivers to share medicine reminders.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.grey, fontSize: 13),
                      ),
                    ],
                  ),
                )
              else
                for (var i = 0; i < members.length; i++) ...[
                  FamilyMemberCard(
                    member: members[i],
                    onTap: () => _openMemberManagementSheet(members[i], i),
                  ),
                  const SizedBox(height: 12),
                ],
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openMemberFormSheet(),
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: const StadiumBorder(),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Add Member', style: TextStyle(fontWeight: FontWeight.w600)),
      ),
      bottomNavigationBar: appBottomNav(context, 3),
    );
  }
}

class FamilyMemberCard extends StatelessWidget {
  final FamilyMember member;
  final VoidCallback? onTap;

  const FamilyMemberCard({super.key, required this.member, this.onTap});

  String _initials(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'FM';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  Color _roleFg(String role) {
    if (role == 'Full Access') return AppColors.green;
    if (role == 'View Only') return AppColors.warning;
    return AppColors.blue;
  }

  Color _roleBg(String role) {
    if (role == 'Full Access') return AppColors.greenSoft;
    if (role == 'View Only') return AppColors.warningSoft;
    return AppColors.blueSoft;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: appCardDecoration(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap ?? () {},
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 23,
                  backgroundColor: member.color.withValues(alpha: 0.14),
                  child: Text(
                    _initials(member.name),
                    style: TextStyle(
                      color: member.color,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            member.name,
                            style: const TextStyle(
                              color: AppColors.navy,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: _roleBg(member.accessRole),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              member.accessRole,
                              style: TextStyle(
                                color: _roleFg(member.accessRole),
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${member.relation} • ${member.sharedReminders ? 'Shared reminders on' : 'Alerts muted'}',
                              style: const TextStyle(
                                color: AppColors.grey,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                          if (member.isConnected)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.greenSoft,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Text(
                                'Synced',
                                style: TextStyle(
                                  color: AppColors.green,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.more_vert_rounded,
                  color: AppColors.grey,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
