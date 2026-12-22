import 'package:get/get.dart';
import '../services/firestore_service.dart';
import 'auth_controller.dart';

class ProfileController extends GetxController {
  final isLoading = false.obs;
  final AuthController authController = Get.find<AuthController>();

  Future<bool> updateUserName(String newName) async {
    if (newName.trim().isEmpty) {
      Get.snackbar('Validation Error', 'Name cannot be empty');
      return false;
    }
    try {
      isLoading.value = true;
      await FirestoreService.instance.updateUserName(newName.trim());
      authController.loadLocalUser();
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
