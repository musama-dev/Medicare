import 'package:get/get.dart';
import '../models/medicine_models.dart';
import '../services/firestore_service.dart';

class FamilyController extends GetxController {
  final isLoading = false.obs;
  final familyMembers = <FamilyMember>[].obs;

  @override
  void onInit() {
    super.onInit();
    fetchFamilyMembers();
  }

  Future<void> fetchFamilyMembers() async {
    try {
      isLoading.value = true;
      final list = await FirestoreService.instance.getFamilyMembers();
      familyMembers.assignAll(list);
    } catch (e) {
      Get.snackbar('Error', 'Could not load family members');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> saveFamilyMember(FamilyMember member) async {
    try {
      isLoading.value = true;
      final saved = await FirestoreService.instance.saveFamilyMember(member);
      final index = familyMembers.indexWhere((m) => m.id == saved.id);
      if (index >= 0) {
        familyMembers[index] = saved;
      } else {
        familyMembers.add(saved);
      }
      Get.snackbar('Success', '${saved.name} saved');
    } catch (e) {
      Get.snackbar('Error', 'Failed to save family member');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> deleteFamilyMember(String id) async {
    try {
      await FirestoreService.instance.deleteFamilyMember(id);
      familyMembers.removeWhere((m) => m.id == id);
      Get.snackbar('Removed', 'Family member removed');
    } catch (e) {
      Get.snackbar('Error', 'Failed to delete member');
    }
  }
}
