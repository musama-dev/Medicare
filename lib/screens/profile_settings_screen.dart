import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:local_auth/local_auth.dart';
import '../controllers/auth_controller.dart';
import '../routes/app_routes.dart';
import '../services/firestore_service.dart';
import '../widgets/app_navigation_drawer.dart';
import 'app_widgets.dart';
import 'change_password_screen.dart';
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
  static const String _shareCaregiversKey = 'share_with_caregivers';
  static const String _privacyLockKey = 'privacy_lock_enabled';
  static const String _privacyPinKey = 'privacy_lock_pin';
  static const String _biometricKey = 'privacy_biometric_enabled';

  final GetStorage _storage = GetStorage();
  final LocalAuthentication _localAuth = LocalAuthentication();
  bool _shareWithCaregivers = true;
  bool _appLock = false;
  bool _biometricEnabled = true;

  NotificationPreferences get _prefs => NotificationSettingsScreen.preferences;

  @override
  void initState() {
    super.initState();
    _prefs.load();
    _shareWithCaregivers =
        (_storage.read(_shareCaregiversKey) as bool?) ?? true;
    _appLock = (_storage.read(_privacyLockKey) as bool?) ?? false;
    _biometricEnabled = (_storage.read(_biometricKey) as bool?) ?? true;
  }

  final ImagePicker _picker = ImagePicker();

  Future<void> _pickAndUploadPhoto(
    AuthController controller,
    ImageSource source,
  ) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 400,
        maxHeight: 400,
        imageQuality: 65,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final b64 = base64Encode(bytes);
      await controller.updateProfilePhoto(b64);
      if (!mounted) return;
      showAppSnack(context, message: 'Profile picture updated');
    } catch (e) {
      if (!mounted) return;
      showAppSnack(
        context,
        message: 'Could not update profile picture',
        backgroundColor: AppColors.error,
        icon: Icons.error_outline_rounded,
        iconColor: Colors.white,
      );
    }
  }

  void _openPhotoOptionsSheet(AuthController controller) {
    final hasPhoto =
        controller.user.value?.photoBase64?.isNotEmpty == true;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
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
                'Profile Picture',
                style: TextStyle(
                  color: AppColors.navy,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.blueSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.photo_library_outlined,
                    color: AppColors.blue,
                  ),
                ),
                title: const Text(
                  'Choose from Gallery',
                  style: TextStyle(
                    color: AppColors.navy,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  _pickAndUploadPhoto(controller, ImageSource.gallery);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.greenSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.camera_alt_outlined,
                    color: AppColors.green,
                  ),
                ),
                title: const Text(
                  'Take Photo',
                  style: TextStyle(
                    color: AppColors.navy,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  _pickAndUploadPhoto(controller, ImageSource.camera);
                },
              ),
              if (hasPhoto)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.errorSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.error,
                    ),
                  ),
                  title: const Text(
                    'Remove Photo',
                    style: TextStyle(
                      color: AppColors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () async {
                    Navigator.pop(sheetCtx);
                    await controller.updateProfilePhoto(null);
                    if (mounted) {
                      showAppSnack(context, message: 'Profile picture removed');
                    }
                  },
                ),
            ],
          ),
        ),
      ),
    );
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
                style: TextStyle(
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
              const SizedBox(height: 18),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: () async {
                    if (!formKey.currentState!.validate()) return;
                    final trimmed = nameCtrl.text.trim();
                    await FirestoreService.instance.updateUserName(trimmed);
                    if (currentUser != null) {
                      final updatedUser = currentUser.copyWith(fullName: trimmed);
                      controller.user.value = updatedUser;
                      await _storage.write('user', updatedUser.toMap());
                    }
                    if (!mounted || !sheetCtx.mounted) return;
                    Navigator.pop(sheetCtx);
                    showAppSnack(context, message: 'Profile updated');
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.blue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Save Changes',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handlePrivacyLockToggle(bool enable) async {
    if (enable) {
      final formKey = GlobalKey<FormState>();
      final pinCtrl = TextEditingController();
      final confirmCtrl = TextEditingController();
      final saved = await showModalBottomSheet<bool>(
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
                  'Set 4-Digit Privacy PIN',
                  style: TextStyle(
                    color: AppColors.navy,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'This PIN will be required to unlock MediCare on startup.',
                  style: TextStyle(color: AppColors.grey, fontSize: 13),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: pinCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  obscureText: true,
                  decoration: appInputDecoration(
                    'Enter 4-digit PIN',
                    Icons.lock_outline_rounded,
                  ),
                  validator: (v) {
                    if (v == null || !RegExp(r'^\d{4}$').hasMatch(v)) {
                      return 'Enter a valid 4-digit PIN';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: confirmCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  obscureText: true,
                  decoration: appInputDecoration(
                    'Confirm 4-digit PIN',
                    Icons.check_circle_outline_rounded,
                  ),
                  validator: (v) =>
                      v != pinCtrl.text ? 'PINs do not match' : null,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;
                      await _storage.write(_privacyPinKey, pinCtrl.text);
                      await _storage.write(_privacyLockKey, true);
                      await FirestoreService.instance.saveUserSettings({
                        'privacyLockEnabled': true,
                      });
                      if (sheetCtx.mounted) Navigator.pop(sheetCtx, true);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.blue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Enable Privacy Lock',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      if (saved == true && mounted) {
        setState(() => _appLock = true);
        showAppSnack(context, message: 'Privacy Lock enabled');
      }
    } else {
      final savedPin = (_storage.read(_privacyPinKey) as String?) ?? '';
      if (savedPin.isEmpty) {
        await _storage.write(_privacyLockKey, false);
        setState(() => _appLock = false);
        return;
      }
      final formKey = GlobalKey<FormState>();
      final pinCtrl = TextEditingController();
      final verified = await showModalBottomSheet<bool>(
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
                  'Verify Privacy PIN',
                  style: TextStyle(
                    color: AppColors.navy,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Enter your current 4-digit PIN to disable Privacy Lock.',
                  style: TextStyle(color: AppColors.grey, fontSize: 13),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: pinCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  obscureText: true,
                  decoration: appInputDecoration(
                    'Current 4-digit PIN',
                    Icons.lock_open_rounded,
                  ),
                  validator: (v) =>
                      v != savedPin ? 'Incorrect PIN' : null,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;
                      await _storage.write(_privacyLockKey, false);
                      await _storage.remove(_privacyPinKey);
                      await FirestoreService.instance.saveUserSettings({
                        'privacyLockEnabled': false,
                      });
                      if (sheetCtx.mounted) Navigator.pop(sheetCtx, true);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.error,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Disable Privacy Lock',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      if (verified == true && mounted) {
        setState(() => _appLock = false);
        showAppSnack(context, message: 'Privacy Lock disabled');
      }
    }
  }

  Future<void> _openChangePinSheet() async {
    final savedPin = (_storage.read(_privacyPinKey) as String?) ?? '';
    final formKey = GlobalKey<FormState>();
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();

    final changed = await showModalBottomSheet<bool>(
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
                  'Change Privacy PIN',
                  style: TextStyle(
                    color: AppColors.navy,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Enter your current PIN and choose a new 4-digit PIN.',
                  style: TextStyle(color: AppColors.grey, fontSize: 13),
                ),
                const SizedBox(height: 16),
                if (savedPin.isNotEmpty) ...[
                  TextFormField(
                    controller: currentCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    obscureText: true,
                    decoration: appInputDecoration(
                      'Current 4-digit PIN',
                      Icons.lock_outline_rounded,
                    ),
                    validator: (v) =>
                        v != savedPin ? 'Current PIN is incorrect' : null,
                  ),
                  const SizedBox(height: 8),
                ],
                TextFormField(
                  controller: newCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  obscureText: true,
                  decoration: appInputDecoration(
                    'New 4-digit PIN',
                    Icons.pin_outlined,
                  ),
                  validator: (v) {
                    if (v == null || !RegExp(r'^\d{4}$').hasMatch(v)) {
                      return 'Enter a valid 4-digit PIN';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: confirmCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  obscureText: true,
                  decoration: appInputDecoration(
                    'Confirm new 4-digit PIN',
                    Icons.check_circle_outline_rounded,
                  ),
                  validator: (v) =>
                      v != newCtrl.text ? 'PINs do not match' : null,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;
                      await _storage.write(_privacyPinKey, newCtrl.text);
                      if (sheetCtx.mounted) Navigator.pop(sheetCtx, true);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.blue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Save New PIN',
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
    if (changed == true && mounted) {
      showAppSnack(context, message: 'Privacy PIN updated');
    }
  }

  Future<void> _toggleBiometric(bool enable) async {
    if (enable) {
      try {
        final supported = await _localAuth.isDeviceSupported();
        final canCheck = await _localAuth.canCheckBiometrics;
        if (!supported && !canCheck) {
          if (mounted) {
            showAppSnack(
              context,
              message: 'Biometrics / Fingerprint not available on this device',
              backgroundColor: AppColors.warning,
              icon: Icons.fingerprint_rounded,
              iconColor: Colors.white,
            );
          }
          return;
        }
        final ok = await _localAuth.authenticate(
          localizedReason: 'Verify your fingerprint to enable biometric unlock',
        );
        if (!ok) return;
      } catch (_) {
        if (mounted) {
          showAppSnack(
            context,
            message: 'Could not verify biometrics on this device',
            backgroundColor: AppColors.warning,
            icon: Icons.fingerprint_rounded,
            iconColor: Colors.white,
          );
        }
        return;
      }
    }
    setState(() => _biometricEnabled = enable);
    await _storage.write(_biometricKey, enable);
    await FirestoreService.instance.saveUserSettings({
      'biometricLockEnabled': enable,
    });
    if (mounted) {
      showAppSnack(
        context,
        message: enable
            ? 'Fingerprint / Biometric unlock enabled'
            : 'Fingerprint / Biometric unlock disabled',
      );
    }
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
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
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
            // User Profile Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: appCardDecoration(),
              child: Obx(() {
                final user = controller.user.value;
                final fullName = user?.fullName.isNotEmpty == true
                    ? user!.fullName
                    : (FirebaseAuth.instance.currentUser?.displayName ??
                        'MediCare User');
                final email = user?.email ??
                    FirebaseAuth.instance.currentUser?.email ??
                    '';

                return Row(
                  children: [
                    GestureDetector(
                      onTap: () => _openPhotoOptionsSheet(controller),
                      child: Stack(
                        children: [
                          UserAvatar(
                            name: fullName,
                            photoBase64: user?.photoBase64,
                            radius: 28,
                            fontSize: 18,
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: AppColors.blue,
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 2),
                              ),
                              child: const Icon(
                                Icons.camera_alt_rounded,
                                color: Colors.white,
                                size: 11,
                              ),
                            ),
                          ),
                        ],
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
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            email,
                            style: const TextStyle(
                              color: AppColors.grey,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.greenSoft,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.cloud_done_outlined,
                                  size: 13,
                                  color: AppColors.green,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Synced with Cloud',
                                  style: TextStyle(
                                    color: AppColors.green,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.bg,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.border),
                      ),
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        onPressed: () => _openEditProfileSheet(controller),
                        tooltip: 'Edit Profile',
                        icon: const Icon(
                          Icons.edit_outlined,
                          color: AppColors.navy,
                          size: 17,
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ),
            const SizedBox(height: 18),

            const _SectionLabel('NOTIFICATION PREFERENCES'),
            const SizedBox(height: 8),
            Container(
              decoration: appCardDecoration(),
              child: Column(
                children: [
                  _SwitchRow(
                    title: 'OneSignal Push Alerts',
                    value: _prefs.oneSignalPush,
                    onChanged: (v) => setState(() {
                      _prefs.oneSignalPush = v;
                      _prefs.save();
                    }),
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  _SwitchRow(
                    title: 'Medicine Reminders',
                    value: _prefs.medicine,
                    onChanged: (v) => setState(() {
                      _prefs.medicine = v;
                      _prefs.save();
                    }),
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  _SwitchRow(
                    title: 'Missed Dose Alerts',
                    value: _prefs.missedAlerts,
                    onChanged: (v) => setState(() {
                      _prefs.missedAlerts = v;
                      _prefs.save();
                    }),
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  SettingsOptionTile(
                    title: 'Open Notification Center',
                    titleColor: AppColors.blue,
                    onTap: widget.onNotificationTap ??
                        () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const NotificationsScreen(),
                              ),
                            ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),
            const _SectionLabel('PRIVACY & ACCOUNT'),
            const SizedBox(height: 8),
            Container(
              decoration: appCardDecoration(),
              child: Column(
                children: [
                  _SwitchRow(
                    title: 'Share Adherence with Caregivers',
                    value: _shareWithCaregivers,
                    onChanged: (v) {
                      setState(() => _shareWithCaregivers = v);
                      _storage.write(_shareCaregiversKey, v);
                      FirestoreService.instance.saveUserSettings({
                        'shareWithCaregivers': v,
                      });
                    },
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  _SwitchRow(
                    title: 'Privacy Lock',
                    value: _appLock,
                    onChanged: (v) => _handlePrivacyLockToggle(v),
                  ),
                  if (_appLock) ...[
                    const Divider(height: 1, color: AppColors.border),
                    _SwitchRow(
                      title: 'Fingerprint / Biometric Unlock',
                      value: _biometricEnabled,
                      onChanged: (v) => _toggleBiometric(v),
                    ),
                    const Divider(height: 1, color: AppColors.border),
                    SettingsOptionTile(
                      title: 'Change Privacy PIN',
                      onTap: _openChangePinSheet,
                    ),
                  ],
                  const Divider(height: 1, color: AppColors.border),
                  SettingsOptionTile(
                    title: 'Change Password',
                    onTap: widget.onChangePasswordTap ??
                        () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const ChangePasswordScreen(),
                              ),
                            ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton.icon(
                onPressed: () => _confirmLogout(controller),
                icon: const Icon(
                  Icons.logout_rounded,
                  color: AppColors.error,
                  size: 19,
                ),
                label: const Text(
                  'Log Out',
                  style: TextStyle(
                    color: AppColors.error,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  backgroundColor: AppColors.errorSoft.withValues(alpha: 0.65),
                  side: BorderSide(
                    color: AppColors.error.withValues(alpha: 0.25),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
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
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchRow({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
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
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: Colors.white,
            activeTrackColor: AppColors.blue,
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: const Color(0xFFCBD5E1),
            trackOutlineColor:
                const WidgetStatePropertyAll(Colors.transparent),
          ),
        ],
      ),
    );
  }
}

class SettingsOptionTile extends StatelessWidget {
  final IconData? icon;
  final String title;
  final Color? titleColor;
  final VoidCallback? onTap;

  const SettingsOptionTile({
    super.key,
    this.icon,
    required this.title,
    this.titleColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap ?? () {},
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, color: AppColors.grey, size: 20),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: titleColor ?? AppColors.navy,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.grey,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
