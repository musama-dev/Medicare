import 'package:flutter/material.dart';
import 'app_widgets.dart';
import 'notification_settings_screen.dart';

class ChangePasswordScreen extends StatefulWidget {
  final Future<void> Function(String currentPassword, String newPassword)? onUpdatePassword;

  const ChangePasswordScreen({super.key, this.onUpdatePassword});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _hideCurrent = true;
  bool _hideNew = true;
  bool _hideConfirm = true;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  bool get _hasMinLength => _newController.text.length >= 8;
  bool get _hasUpper => RegExp(r'[A-Z]').hasMatch(_newController.text);
  bool get _hasNumber => RegExp(r'[0-9]').hasMatch(_newController.text);
  bool get _hasSpecial => RegExp(r'[^A-Za-z0-9]').hasMatch(_newController.text);

  Future<void> _submit() async {
    if (_isSubmitting || !_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);
    try {
      if (widget.onUpdatePassword != null) {
        await widget.onUpdatePassword!(_currentController.text, _newController.text);
      } else {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
      if (!mounted) return;
      NotificationSettingsScreen.showInAppNotification(
        context,
        message: 'Password updated successfully',
      );
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFFEF4444),
            content: Text('Failed to update password: $error'),
          ),
        );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Widget _passwordField({
    required TextEditingController controller,
    required String hint,
    required bool obscure,
    required VoidCallback onToggle,
    required FormFieldValidator<String> validator,
    ValueChanged<String>? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      onChanged: onChanged,
      style: const TextStyle(color: AppColors.navy, fontSize: 15),
      decoration: appInputDecoration(
        hint,
        Icons.lock_outline,
        suffix: IconButton(
          icon: Icon(
            obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
            color: AppColors.grey,
            size: 20,
          ),
          onPressed: onToggle,
        ),
      ),
      validator: validator,
    );
  }

  Widget _requirementRow(String label, bool met) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(
            met ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 16,
            color: met ? const Color(0xFF23A55A) : AppColors.grey,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: met ? AppColors.navy : AppColors.grey, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: appBar(context, 'Change Password'),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 34,
                        backgroundColor: AppColors.blue.withValues(alpha: 0.14),
                        child: const Icon(Icons.lock_outline, color: AppColors.blue, size: 32),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Change Your Password',
                        style: TextStyle(
                          color: AppColors.navy,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Create a strong password to keep your account secure.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.grey, fontSize: 14),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                LabeledFormField(
                  label: 'Current Password',
                  child: _passwordField(
                    controller: _currentController,
                    hint: 'Enter current password',
                    obscure: _hideCurrent,
                    onToggle: () => setState(() => _hideCurrent = !_hideCurrent),
                    validator: (v) =>
                        v == null || v.isEmpty ? 'Please enter current password' : null,
                  ),
                ),
                const SizedBox(height: 16),
                LabeledFormField(
                  label: 'New Password',
                  child: _passwordField(
                    controller: _newController,
                    hint: 'Enter new password',
                    obscure: _hideNew,
                    onToggle: () => setState(() => _hideNew = !_hideNew),
                    onChanged: (_) => setState(() {}),
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Please enter new password';
                      if (!_hasMinLength || !_hasUpper || !_hasNumber || !_hasSpecial) {
                        return 'Password does not meet all requirements';
                      }
                      if (v == _currentController.text) {
                        return 'New password must be different from current password';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(height: 16),
                LabeledFormField(
                  label: 'Confirm New Password',
                  child: _passwordField(
                    controller: _confirmController,
                    hint: 'Re-enter new password',
                    obscure: _hideConfirm,
                    onToggle: () => setState(() => _hideConfirm = !_hideConfirm),
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Please confirm new password';
                      if (v != _newController.text) return 'Passwords do not match';
                      return null;
                    },
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Password Requirements',
                        style: TextStyle(
                          color: AppColors.navy,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _requirementRow('At least 8 characters.', _hasMinLength),
                      _requirementRow('At least one uppercase letter.', _hasUpper),
                      _requirementRow('At least one number.', _hasNumber),
                      _requirementRow('At least one special character.', _hasSpecial),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.blue,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: AppColors.blue.withValues(alpha: 0.7),
                      elevation: 3,
                      shadowColor: AppColors.blue.withValues(alpha: 0.35),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                          )
                        : const Text(
                            'Update Password',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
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
}
