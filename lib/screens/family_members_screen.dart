import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/medicine_models.dart';
import '../routes/app_routes.dart';
import '../services/firestore_service.dart';
import '../widgets/app_navigation_drawer.dart';
import 'app_widgets.dart';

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
    bool saving = false;

    await showModalBottomSheet<void>(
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
                  const SizedBox(height: 16),
                  Text(
                    existing != null ? 'Edit Family Member' : 'Add Family Member',
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 16),
                  LabeledFormField(
                    label: 'Full Name',
                    child: TextFormField(
                      controller: nameCtrl,
                      decoration: appInputDecoration(
                        'Enter full name',
                        Icons.person_outline_rounded,
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Name is required' : null,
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
                      validator: (v) =>
                          v == null || v.isEmpty ? 'Relationship is required' : null,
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
                              final m = picked.month.toString().padLeft(2, '0');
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
                    label: 'Caretaker Email (For Email Alerts)',
                    child: TextFormField(
                      controller: emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: appInputDecoration(
                        'caretaker@example.com',
                        Icons.email_outlined,
                      ),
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
                          selectedColor: AppColors.blue,
                          backgroundColor: AppColors.bg,
                          side: BorderSide(
                            color: role == r ? AppColors.blue : AppColors.border,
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
                      'Send OneSignal alerts for shared doses',
                      style: TextStyle(color: AppColors.grey, fontSize: 12),
                    ),
                    value: shared,
                    onChanged: (v) => setModalState(() => shared = v),
                    activeThumbColor: Colors.white,
                    activeTrackColor: AppColors.blue,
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
                              );
                              try {
                                final saved = await FirestoreService.instance
                                    .saveFamilyMember(member);
                                if (!mounted || !sheetCtx.mounted) return;
                                setState(() {
                                  if (index != null) {
                                    FamilyMembersScreen.members[index] = saved;
                                  } else {
                                    FamilyMembersScreen.members.add(saved);
                                  }
                                });
                                Navigator.pop(sheetCtx);
                                showAppSnack(
                                  this.context,
                                  message: existing != null
                                      ? '${saved.name} updated'
                                      : '${saved.name} added to family care',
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
    );
  }

  void _openInviteSheet({FamilyMember? member}) {
    final code = member?.inviteCode.isNotEmpty == true
        ? member!.inviteCode
        : 'MC-CARE-${DateTime.now().millisecond.toString().padLeft(3, '0')}';
    final inviteLink = 'https://medicare.app/invite/$code';

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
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
                          'Share this link to connect reminders & adherence alerts',
                          style: TextStyle(color: AppColors.grey, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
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
              const SizedBox(height: 16),
              SizedBox(
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: inviteLink));
                    Navigator.pop(sheetCtx);
                    showAppSnack(context, message: 'Invitation link copied to clipboard');
                  },
                  icon: const Icon(Icons.share_rounded, size: 18),
                  label: const Text('Copy & Share Invite Link'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.blue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ],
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
                      Text(
                        '${member.relation} • ${member.sharedReminders ? 'Shared reminders on' : 'Alerts muted'}',
                        style: const TextStyle(
                          color: AppColors.grey,
                          fontSize: 12.5,
                        ),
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
