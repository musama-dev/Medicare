import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import '../services/firestore_service.dart';
import 'auth_controller.dart';

class ProfileController extends GetxController {
  final isLoading = false.obs;
  final AuthController authController = Get.find<AuthController>();
  final GetStorage _storage = GetStorage();

  Future<bool> updateUserName(String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) {
      Get.snackbar('Validation Error', 'Name cannot be empty');
      return false;
    }
    try {
      isLoading.value = true;
      await FirestoreService.instance.updateUserName(trimmed);
      final current = authController.user.value;
      if (current != null) {
        final updated = current.copyWith(fullName: trimmed);
        authController.user.value = updated;
        await _storage.write('user', updated.toMap());
      } else {
        authController.loadLocalUser();
      }
      Get.snackbar('Success', 'Profile name updated');
      return true;
    } catch (e) {
      Get.snackbar('Error', 'Failed to update name');
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> logout() async {
    await authController.logout();
  }
}
