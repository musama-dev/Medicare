import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:local_auth/local_auth.dart';
import '../controllers/auth_controller.dart';
import '../routes/app_routes.dart';
import 'app_widgets.dart';

class PrivacyLockScreen extends StatefulWidget {
  const PrivacyLockScreen({super.key});

  @override
  State<PrivacyLockScreen> createState() => _PrivacyLockScreenState();
}

class _PrivacyLockScreenState extends State<PrivacyLockScreen> {
  final GetStorage _storage = GetStorage();
  final LocalAuthentication _localAuth = LocalAuthentication();

  String _enteredPin = '';
  String? _errorText;
  bool _canUseBiometrics = false;

  String get _savedPin => (_storage.read('privacy_lock_pin') as String?) ?? '';
  bool get _biometricEnabled =>
      (_storage.read('privacy_biometric_enabled') as bool?) ?? true;

  @override
  void initState() {
    super.initState();
    _initBiometrics();
  }

  Future<void> _initBiometrics() async {
    if (kIsWeb || !_biometricEnabled) return;
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      final available = supported || canCheck;
      if (!mounted) return;
      setState(() => _canUseBiometrics = available);
      if (available) {
        await _authenticateWithBiometrics();
      }
    } catch (_) {}
  }

  Future<void> _authenticateWithBiometrics() async {
    if (kIsWeb) {
      setState(() {
        _errorText = 'Fingerprint unlock is only available on mobile devices.';
      });
      return;
    }
    try {
      final authenticated = await _localAuth.authenticate(
        localizedReason: 'Unlock MediCare with your fingerprint or biometrics',
      );
      if (authenticated && mounted) {
        Get.offAllNamed(Routes.DASHBOARD);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorText = 'Biometric check failed. Enter your 4-digit PIN.';
        });
      }
    }
  }

  void _onDigitTap(String digit) {
    if (_enteredPin.length >= 4) return;
    setState(() {
      _errorText = null;
      _enteredPin += digit;
    });

    if (_enteredPin.length == 4) {
      if (_enteredPin == _savedPin) {
        Get.offAllNamed(Routes.DASHBOARD);
      } else {
        setState(() {
          _errorText = 'Incorrect PIN. Please try again.';
          _enteredPin = '';
        });
      }
    }
  }

  void _onClear() {
    if (_enteredPin.isEmpty && _errorText == null) return;
    setState(() {
      _enteredPin = '';
      _errorText = null;
    });
  }

  void _onBackspace() {
    if (_enteredPin.isEmpty) return;
    setState(() {
      _errorText = null;
      _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
    });
  }

  Future<void> _forgotPin() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Reset Privacy Lock',
          style: TextStyle(color: AppColors.navy, fontWeight: FontWeight.w700),
        ),
        content: const Text(
          'To reset your Privacy PIN, sign out and log back in with your MediCare password.',
          style: TextStyle(color: AppColors.grey, fontSize: 13.5, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel', style: TextStyle(color: AppColors.grey)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.blue,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await Get.find<AuthController>().logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top Bar: Back + Privacy Protected Pill
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: AppColors.navy,
                        size: 20,
                      ),
                      onPressed: () {
                        if (Navigator.canPop(context)) {
                          Navigator.pop(context);
                        } else {
                          _forgotPin();
                        }
                      },
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.blueSoft,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.lock_rounded,
                          size: 13,
                          color: AppColors.blue,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'Privacy Protected',
                          style: TextStyle(
                            color: AppColors.blue,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // Brand Logo with Shield Badge
              Center(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 68,
                      height: 68,
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: AppColors.card,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.border),
                        boxShadow: [
                          BoxShadow(
                            color:
                                const Color(0xFF0F172A).withValues(alpha: 0.05),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Image.asset(
                          'assets/medicare_logo_png.png',
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.medication_rounded,
                            color: AppColors.blue,
                            size: 34,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: -4,
                      bottom: -4,
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: AppColors.blue,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(
                          Icons.shield_rounded,
                          color: Colors.white,
                          size: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'MediCare Locked',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.navy,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Enter your 4-digit privacy PIN to view\nmedication schedules and records.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.grey,
                  fontSize: 13.5,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 22),

              // 4-Dot PIN Indicator
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(4, (index) {
                  final filled = index < _enteredPin.length;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    width: 15,
                    height: 15,
                    decoration: BoxDecoration(
                      color: filled ? AppColors.blue : Colors.transparent,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _errorText != null
                            ? AppColors.error
                            : (filled ? AppColors.blue : AppColors.border),
                        width: 1.8,
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 10),
              Text(
                _errorText ?? 'Enter your 4-digit PIN',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _errorText != null ? AppColors.error : AppColors.grey,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 20),

              // Keypad Container Card
              Container(
                padding: const EdgeInsets.all(14),
                decoration: appCardDecoration(radius: 22),
                child: Column(
                  children: [
                    _buildRow(['1', '2', '3']),
                    const SizedBox(height: 10),
                    _buildRow(['4', '5', '6']),
                    const SizedBox(height: 10),
                    _buildRow(['7', '8', '9']),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _KeypadActionTile(
                            onTap: _onClear,
                            child: const Text(
                              'Clear',
                              style: TextStyle(
                                color: AppColors.grey,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _PinKey(
                            label: '0',
                            onTap: () => _onDigitTap('0'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _KeypadActionTile(
                            onTap: _onBackspace,
                            child: const Icon(
                              Icons.backspace_outlined,
                              color: AppColors.navy,
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              if (_biometricEnabled && (_canUseBiometrics || !kIsWeb)) ...[
                const SizedBox(height: 14),
                SizedBox(
                  height: 50,
                  child: OutlinedButton.icon(
                    onPressed: _authenticateWithBiometrics,
                    icon: const Icon(
                      Icons.fingerprint_rounded,
                      color: AppColors.blue,
                      size: 22,
                    ),
                    label: const Text(
                      'Unlock with Fingerprint',
                      style: TextStyle(
                        color: AppColors.blue,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppColors.card,
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    'Forgot your privacy PIN? ',
                    style: TextStyle(color: AppColors.grey, fontSize: 13),
                  ),
                  GestureDetector(
                    onTap: _forgotPin,
                    child: const Text(
                      'Sign In with Password',
                      style: TextStyle(
                        color: AppColors.blue,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRow(List<String> digits) {
    return Row(
      children: [
        for (var i = 0; i < digits.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: _PinKey(
              label: digits[i],
              onTap: () => _onDigitTap(digits[i]),
            ),
          ),
        ],
      ],
    );
  }
}

class _PinKey extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _PinKey({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(
          height: 54,
          child: Center(
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.navy,
                fontSize: 21,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _KeypadActionTile extends StatelessWidget {
  final VoidCallback onTap;
  final Widget child;

  const _KeypadActionTile({required this.onTap, required this.child});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(
          height: 54,
          child: Center(child: child),
        ),
      ),
    );
  }
}
