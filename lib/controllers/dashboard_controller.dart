import 'package:get/get.dart';
import '../models/medicine_models.dart';
import '../services/firestore_service.dart';

class DashboardController extends GetxController {
  final isLoading = false.obs;
  final medicines = <MedicineReminder>[].obs;
  final history = <MedicineHistory>[].obs;
  final familyCount = 0.obs;

  @override
  void onInit() {
    super.onInit();
    loadDashboardData();
  }

  Future<void> loadDashboardData() async {
    try {
      isLoading.value = true;
      final medList = await FirestoreService.instance.getMedicines();
      medicines.assignAll(medList);

      final histList = await FirestoreService.instance.getHistory();
      history.assignAll(histList);

      final familyList = await FirestoreService.instance.getFamilyMembers();
      familyCount.value = familyList.length;
    } catch (e) {
      Get.snackbar('Error', 'Failed to load dashboard data');
    } finally {
      isLoading.value = false;
    }
  }

  int get pendingDosesCount {
    return medicines.where((m) => m.status == 'Upcoming').length;
  }

  int get completedDosesCount {
    return history.where((h) => h.isTaken).length;
  }
}
