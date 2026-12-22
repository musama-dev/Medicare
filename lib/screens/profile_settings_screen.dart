import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/auth_controller.dart';
import '../models/user_model.dart';
import '../routes/app_routes.dart';
import '../services/firestore_service.dart';
import '../widgets/app_navigation_drawer.dart';
import 'app_widgets.dart';
import 'notification_settings_screen.dart';
import 'notifications_screen.dart';

class ProfileSettingsScreen extends StatefulWidget {
  final VoidCallback? onNotificationTap;
  final VoidCallback? onRemindersTap;
  final VoidCallback? onChangePasswordTap;
  final VoidCallback? onLogout;

  const ProfileSettingsScreen({
    super.key,
    this.onNotificationTap,
    this.onRemindersTap,
    this.onChangePasswordTap,
    this.onLogout,
  });

  @override
  State<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends State<ProfileSettingsScreen> {
  bool _shareWithCaregivers = true;
  bool _appLock = false;

  NotificationPreferences get _prefs => NotificationSettingsScreen.preferences;

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'MC';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  void _openEditProfileSheet(AuthController controller) {
    final currentUser = controller.user.value;
    final nameCtrl = TextEditingController(text: currentUser?.fullName ?? '');
    final formKey = GlobalKey<FormState>();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => Padding(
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
                'Edit Profile',
                style: TextStyle(color: AppColors.navy, fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              LabeledFormField(
                label: 'Full Name',
                child: TextFormField(
                  controller: nameCtrl,
                  decoration: appInputDecoration('Enter full name', Icons.person_outline_rounded),
                  validator: (v) => v == null || v.trim().isEmpty ? 'Name is required' : null,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: () async {
                    if (!formKey.currentState!.validate()) return;
                    final trimmed = nameCtrl.text.trim();
                    await FirestoreService.instance.updateUserName(trimmed);
                    if (currentUser != null) {
                      controller.user.value = UserModel(
                        uid: currentUser.uid,
                        fullName: trimmed,
                        email: currentUser.email,
                      );
                    }
                    if (!mounted || !sheetCtx.mounted) return;
                    Navigator.pop(sheetCtx);
                    showAppSnack(context, message: 'Profile updated');
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.blue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('Save Changes', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openChangePasswordSheet() {
    final formKey = GlobalKey<FormState>();
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    bool hideCurrent = true;
    bool hideNew = true;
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
                  const Text(
                    'Change Password',
                    style: TextStyle(
                      color: AppColors.navy,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Update your MediCare account password securely.',
                    style: TextStyle(color: AppColors.grey, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: currentCtrl,
                    obscureText: hideCurrent,
                    decoration: appInputDecoration(
                      'Current password',
                      Icons.lock_outline_rounded,
                      suffix: IconButton(
                        icon: Icon(
                          hideCurrent
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: AppColors.grey,
                        ),
                        onPressed: () => setModalState(() => hideCurrent = !hideCurrent),
                      ),
                    ),
                    validator: (v) =>
                        v == null || v.isEmpty ? 'Enter current password' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: newCtrl,
                    obscureText: hideNew,
                    decoration: appInputDecoration(
                      'New password (min 6 chars)',
                      Icons.lock_reset_rounded,
                      suffix: IconButton(
                        icon: Icon(
                          hideNew ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                          color: AppColors.grey,
                        ),
                        onPressed: () => setModalState(() => hideNew = !hideNew),
                      ),
                    ),
                    validator: (v) =>
                        v == null || v.length < 6 ? 'Minimum 6 characters required' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: confirmCtrl,
                    obscureText: hideNew,
                    decoration: appInputDecoration(
                      'Confirm new password',
                      Icons.check_circle_outline_rounded,
                    ),
                    validator: (v) =>
                        v != newCtrl.text ? 'Passwords do not match' : null,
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
                                final user = FirebaseAuth.instance.currentUser;
                                if (user != null && user.email != null) {
                                  final cred = EmailAuthProvider.credential(
                                    email: user.email!,
                                    password: currentCtrl.text,
                                  );
                                  await user.reauthenticateWithCredential(cred);
                                  await user.updatePassword(newCtrl.text);
                                }
                                if (!sheetCtx.mounted || !mounted) return;
                                Navigator.pop(sheetCtx);
                                showAppSnack(this.context, message: 'Password updated successfully');
                              } on FirebaseAuthException catch (e) {
                                if (mounted) {
                                  showAppSnack(
                                    this.context,
                                    message: e.message ?? 'Could not update password',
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
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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
                          : const Text('Update Password', style: TextStyle(fontWeight: FontWeight.w600)),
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

  Future<void> _confirmLogout(AuthController controller) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Log Out',
          style: TextStyle(color: AppColors.navy, fontWeight: FontWeight.w700),
        ),
        content: const Text(
          'Are you sure you want to sign out of MediCare?',
          style: TextStyle(color: AppColors.grey, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel', style: TextStyle(color: AppColors.grey)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      if (widget.onLogout != null) {
        widget.onLogout!();
      } else {
        await controller.logout();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthController controller = Get.find<AuthController>();

    return Scaffold(
      backgroundColor: AppColors.bg,
      drawer: const AppNavigationDrawer(currentRoute: Routes.PROFILE),
      appBar: appBar(context, 'Profile & Settings', showBack: false),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: appCardDecoration(),
              child: Obx(() {
                final user = controller.user.value;
                final fullName = user?.fullName.isNotEmpty == true ? user!.fullName : 'MediCare User';
                final email = user?.email ?? FirebaseAuth.instance.currentUser?.email ?? '';

                return Row(
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: AppColors.blueSoft,
                      child: Text(
                        _initials(fullName),
                        style: const TextStyle(
                          color: AppColors.blue,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            fullName,
                            style: const TextStyle(
                              color: AppColors.navy,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            email,
                            style: const TextStyle(color: AppColors.grey, fontSize: 13),
                          ),
                          const SizedBox(height: 6),
                          const StatusPill(status: 'Synced with Cloud'),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => _openEditProfileSheet(controller),
                      tooltip: 'Edit Profile',
                      icon: const Icon(Icons.edit_outlined, color: AppColors.blue),
                    ),
                  ],
                );
              }),
            ),
            const SizedBox(height: 20),
            const _SectionLabel('NOTIFICATION PREFERENCES'),
            const SizedBox(height: 8),
            Container(
              decoration: appCardDecoration(),
              child: Column(
                children: [
                  _SwitchRow(
                    icon: Icons.notifications_active_outlined,
                    title: 'OneSignal Push Alerts',
                    subtitle: 'Push notifications on this device',
                    value: _prefs.oneSignalPush,
                    onChanged: (v) => setState(() => _prefs.oneSignalPush = v),
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  _SwitchRow(
                    icon: Icons.medication_outlined,
                    title: 'Medicine Reminders',
                    subtitle: 'Scheduled dose reminders',
                    value: _prefs.medicine,
                    onChanged: (v) => setState(() => _prefs.medicine = v),
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  _SwitchRow(
                    icon: Icons.warning_amber_rounded,
                    title: 'Missed Dose Alerts',
                    subtitle: 'Follow-up alert if a dose is missed',
                    value: _prefs.missedAlerts,
                    onChanged: (v) => setState(() => _prefs.missedAlerts = v),
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  SettingsOptionTile(
                    icon: Icons.notifications_none_rounded,
                    title: 'Open Notification Center',
                    onTap: widget.onNotificationTap ??
                        () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
                            ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const _SectionLabel('PRIVACY & ACCOUNT'),
            const SizedBox(height: 8),
            Container(
              decoration: appCardDecoration(),
              child: Column(
                children: [
                  _SwitchRow(
                    icon: Icons.groups_outlined,
                    title: 'Share Adherence with Caregivers',
                    subtitle: 'Allow linked family members to view dose updates',
                    value: _shareWithCaregivers,
                    onChanged: (v) => setState(() => _shareWithCaregivers = v),
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  _SwitchRow(
                    icon: Icons.verified_user_outlined,
                    title: 'Privacy Lock',
                    subtitle: 'Require authentication for sensitive logs',
                    value: _appLock,
                    onChanged: (v) => setState(() => _appLock = v),
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  SettingsOptionTile(
                    icon: Icons.lock_outline_rounded,
                    title: 'Change Password',
                    onTap: widget.onChangePasswordTap ?? _openChangePasswordSheet,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: OutlinedButton.icon(
                onPressed: () => _confirmLogout(controller),
                icon: const Icon(Icons.logout_rounded, color: AppColors.error, size: 20),
                label: const Text(
                  'Log Out',
                  style: TextStyle(
                    color: AppColors.error,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  backgroundColor: AppColors.errorSoft.withValues(alpha: 0.55),
                  side: BorderSide(color: AppColors.error.withValues(alpha: 0.3)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: appBottomNav(context, 4),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.grey,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.7,
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Icon(icon, color: AppColors.grey, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: const TextStyle(color: AppColors.grey, fontSize: 12.5)),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: Colors.white,
            activeTrackColor: AppColors.blue,
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: const Color(0xFFCBD5E1),
            trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
          ),
        ],
      ),
    );
  }
}

class SettingsOptionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback? onTap;

  const SettingsOptionTile({
    super.key,
    required this.icon,
    required this.title,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap ?? () {},
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(
          children: [
            Icon(icon, color: AppColors.grey, size: 22),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: AppColors.navy,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.blue, size: 22),
          ],
        ),
      ),
    );
  }
}
