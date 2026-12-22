import 'package:get/get.dart';
import '../models/medicine_models.dart';
import '../services/firestore_service.dart';

class HistoryController extends GetxController {
  final isLoading = false.obs;
  final historyEntries = <MedicineHistory>[].obs;
  final selectedFilter = 'All'.obs;

  @override
  void onInit() {
    super.onInit();
    fetchHistory();
  }

  Future<void> fetchHistory() async {
    try {
      isLoading.value = true;
      final list = await FirestoreService.instance.getHistory();
      historyEntries.assignAll(list);
    } catch (e) {
      Get.snackbar('Error', 'Could not load medicine history');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> deleteHistoryEntry(String id) async {
    try {
      await FirestoreService.instance.deleteHistoryEntry(id);
      historyEntries.removeWhere((h) => h.id == id);
      Get.snackbar('Deleted', 'History record removed');
    } catch (e) {
      Get.snackbar('Error', 'Could not delete history record');
    }
  }

  List<MedicineHistory> get filteredHistory {
    if (selectedFilter.value == 'Taken') {
      return historyEntries.where((h) => h.isTaken).toList();
    } else if (selectedFilter.value == 'Missed') {
      return historyEntries.where((h) => !h.isTaken).toList();
    }
    return historyEntries;
  }
}
