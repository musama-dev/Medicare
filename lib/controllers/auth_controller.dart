
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_model.dart';
import '../services/firebase_auth_service.dart';
import '../services/firestore_service.dart';
import '../services/onesignal_service.dart';

class AuthController extends GetxController {
  final FirebaseAuthService _authService = FirebaseAuthService();
  final GetStorage _storage = GetStorage();

  final isLoading = false.obs;

  final Rxn<UserModel> user = Rxn<UserModel>();

  static const String _rememberedEmailKey = 'remembered_email';

  String get rememberedEmail => (_storage.read(_rememberedEmailKey) as String?) ?? '';

  Future<void> setRememberedEmail(String email, bool remember) async {
    if (remember && email.trim().isNotEmpty) {
      await _storage.write(_rememberedEmailKey, email.trim());
    } else {
      await _storage.remove(_rememberedEmailKey);
    }
  }

  bool get isLoggedIn => _authService.currentUser != null;

  String? validateRegistration({
    required String fullName,
    required String email,
    required String password,
    required String confirmPassword,
  }) {
    if (fullName.trim().isEmpty) {
      return 'Please enter your full name';
    }

    if (!GetUtils.isEmail(email.trim())) {
      return 'Please enter a valid email';
    }

    if (password.length < 8) {
      return 'Password must be at least 8 characters';
    }

    if (!RegExp(r'[0-9]').hasMatch(password)) {
      return 'Password must include at least one number';
    }

    if (!RegExp(r'[^A-Za-z0-9]').hasMatch(password)) {
      return 'Password must include at least one symbol';
    }

    if (password != confirmPassword) {
      return 'Passwords do not match';
    }

    return null;
  }

  String? validateLogin({
    required String email,
    required String password,
  }) {
    if (!GetUtils.isEmail(email.trim())) {
      return 'Please enter a valid email';
    }

    if (password.isEmpty) {
      return 'Please enter your password';
    }

    return null;
  }

  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    final error = validateRegistration(
      fullName: fullName,
      email: email,
      password: password,
      confirmPassword: confirmPassword,
    );

    if (error != null) {
      Get.snackbar('Validation Error', error);
      return false;
    }

    try {
      isLoading.value = true;

      await _authService.register(
        fullName: fullName.trim(),
        email: email.trim(),
        password: password,
      );

      Get.snackbar(
        'Success',
        'Verification email sent. Please verify your email.',
      );

      return true;
    } on FirebaseAuthException catch (e) {
      Get.snackbar('Registration Failed', e.message ?? 'Something went wrong');
      return false;
    } catch (e) {
      Get.snackbar('Error', 'Something went wrong');
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    final error = validateLogin(
      email: email,
      password: password,
    );

    if (error != null) {
      Get.snackbar('Validation Error', error);
      return false;
    }

    try {
      isLoading.value = true;

      final credential = await _authService.login(
        email: email.trim(),
        password: password,
      );

      final firebaseUser = credential.user!;

      await firebaseUser.reload();

      final currentUser = _authService.currentUser!;

      if (!currentUser.emailVerified) {
        await _authService.logout();

        Get.snackbar(
          'Email Not Verified',
          'Please verify your email before logging in.',
        );

        return false;
      }

      String fullName = currentUser.displayName ?? '';
      String? photoBase64;
      try {
        final doc = await _authService.getUserFromFirestore(currentUser.uid);
        if (doc.exists && doc.data() != null) {
          fullName = doc.data()!['fullName'] ?? fullName;
          photoBase64 = doc.data()!['photoBase64'] as String?;
        }
      } catch (_) {}

      final userModel = UserModel(
        uid: currentUser.uid,
        fullName: fullName,
        email: currentUser.email ?? '',
        photoBase64: photoBase64,
      );

      await _storage.write('user', userModel.toMap());

      user.value = userModel;
      if (userModel.email.isNotEmpty) {
        await OneSignalService().setExternalUser(userModel.email);
      }

      return true;
    } on FirebaseAuthException catch (e) {
      Get.snackbar('Login Failed', e.message ?? 'Something went wrong');
      return false;
    } catch (e) {
      Get.snackbar('Error', 'Something went wrong');
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> forgotPassword(String email) async {
    if (!GetUtils.isEmail(email.trim())) {
      Get.snackbar('Error', 'Please enter a valid email');
      return false;
    }

    try {
      isLoading.value = true;

      await _authService.forgotPassword(email.trim());

      Get.snackbar(
        'Success',
        'Password reset email sent successfully',
      );

      return true;
    } on FirebaseAuthException catch (e) {
      Get.snackbar('Error', e.message ?? 'Password reset failed');
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> logout() async {
    try {
      await FirestoreService.instance.stopRealtimeMedicineSync();
      await OneSignalService().clearUser();
      await _authService.logout();

      await _storage.remove('user');
      await _storage.remove('privacy_lock_enabled');
      await _storage.remove('privacy_lock_pin');

      user.value = null;

      Get.offAllNamed('/login');
    } catch (e) {
      Get.snackbar('Error', 'Logout failed');
    }
  }

  Future<void> checkEmailVerification() async {
    try {
      isLoading.value = true;

      await _authService.reloadUser();

      final currentUser = _authService.currentUser;

      if (currentUser == null) {
        Get.snackbar('Error', 'Please login again');
        return;
      }

      if (currentUser.emailVerified) {
        String fullName = currentUser.displayName ?? '';
        String? photoBase64;
        try {
          final doc = await _authService.getUserFromFirestore(currentUser.uid);
          if (doc.exists && doc.data() != null) {
            fullName = doc.data()!['fullName'] ?? fullName;
            photoBase64 = doc.data()!['photoBase64'] as String?;
          }
        } catch (_) {}

        final userModel = UserModel(
          uid: currentUser.uid,
          fullName: fullName,
          email: currentUser.email ?? '',
          photoBase64: photoBase64,
        );

        await _storage.write('user', userModel.toMap());

        user.value = userModel;
        if (userModel.email.isNotEmpty) {
          await OneSignalService().setExternalUser(userModel.email);
        }

        Get.snackbar('Success', 'Email verified successfully');

        Get.offAllNamed('/dashboard');
      } else {
        Get.snackbar(
          'Not Verified',
          'Please verify your email first',
        );
      }
    } catch (e) {
      Get.snackbar('Error', 'Could not verify email');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> resendVerificationEmail() async {
    try {
      final currentUser = _authService.currentUser;

      if (currentUser == null) {
        Get.snackbar('Error', 'Please register again');
        return;
      }

      if (currentUser.emailVerified) {
        Get.snackbar('Info', 'Your email is already verified');
        return;
      }

      await currentUser.sendEmailVerification();

      Get.snackbar('Success', 'Verification email sent again');
    } on FirebaseAuthException catch (e) {
      Get.snackbar('Error', e.message ?? 'Could not send email');
    } catch (e) {
      Get.snackbar('Error', 'Something went wrong');
    }
  }

  Future<String> getInitialRoute() async {
    try {
      await _authService.reloadUser();

      final currentUser = _authService.currentUser;

      if (currentUser == null) {
        await _storage.remove('user');
      await _storage.remove('privacy_lock_enabled');
      await _storage.remove('privacy_lock_pin');
        user.value = null;
        return '/';
      }

      if (!currentUser.emailVerified) {
        return '/verify-email';
      }

      String fullName = currentUser.displayName ?? '';
      String? photoBase64;
      final cachedRaw = _storage.read('user');
      if (cachedRaw is Map && cachedRaw['uid'] == currentUser.uid) {
        photoBase64 = cachedRaw['photoBase64'] as String?;
        if (fullName.isEmpty) {
          fullName = (cachedRaw['fullName'] as String?) ?? '';
        }
      }
      try {
        final doc = await _authService.getUserFromFirestore(currentUser.uid);
        if (doc.exists && doc.data() != null) {
          fullName = doc.data()!['fullName'] ?? fullName;
          photoBase64 =
              (doc.data()!['photoBase64'] as String?) ?? photoBase64;
        }
      } catch (_) {}

      final userModel = UserModel(
        uid: currentUser.uid,
        fullName: fullName,
        email: currentUser.email ?? '',
        photoBase64: photoBase64,
      );

      await _storage.write('user', userModel.toMap());
      user.value = userModel;
      if (userModel.email.isNotEmpty) {
        OneSignalService().setExternalUser(userModel.email);
      }

      return '/dashboard';
    } catch (e) {
      await _authService.logout();
      await _storage.remove('user');
      await _storage.remove('privacy_lock_enabled');
      await _storage.remove('privacy_lock_pin');
      user.value = null;
      return '/';
    }
  }

  void loadLocalUser() {
    final data = _storage.read('user');

    if (data != null) {
      user.value = UserModel.fromMap(
        Map<String, dynamic>.from(data),
      );
    }
  }

  Future<void> updateProfilePhoto(String? photoBase64) async {
    final current = user.value;
    if (current != null) {
      final updated = current.copyWith(
        photoBase64: photoBase64,
        clearPhoto: photoBase64 == null || photoBase64.isEmpty,
      );
      user.value = updated;
      await _storage.write('user', updated.toMap());
    }
    await FirestoreService.instance.updateUserPhoto(photoBase64);
  }
}
