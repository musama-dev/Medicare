import 'dart:async';
import 'package:get/get.dart';
import '../models/medicine_models.dart';
import '../services/firestore_service.dart';
import '../services/notification_service.dart';
import '../services/onesignal_service.dart';

class MedicineController extends GetxController {
  final isLoading = false.obs;
  final medicines = <MedicineReminder>[].obs;
  final searchQuery = ''.obs;
  final selectedFilter = 'All'.obs;

  final Map<String, Timer> _timers = {};

  @override
  void onInit() {
    super.onInit();
    fetchMedicines();
  }

  @override
  void onClose() {
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    super.onClose();
  }

  Future<void> fetchMedicines() async {
    try {
      isLoading.value = true;
      final list = await FirestoreService.instance.getMedicines();
      medicines.assignAll(list);
      _scheduleAllReminders();
    } catch (e) {
      Get.snackbar('Error', 'Could not fetch medicine reminders');
    } finally {
      isLoading.value = false;
    }
  }

  void _scheduleAllReminders() {
    for (final item in medicines) {
      scheduleReminder(item);
    }
  }

  void scheduleReminder(MedicineReminder item) {
    _timers[item.id]?.cancel();

    final now = DateTime.now();
    var target = DateTime(
      now.year,
      now.month,
      now.day,
      item.timeOfDay.hour,
      item.timeOfDay.minute,
    );
    if (!target.isAfter(now)) target = target.add(const Duration(days: 1));

    // 1. Local timer for in-app trigger
    _timers[item.id] = Timer(target.difference(now), () {
      Get.snackbar(
        'Medicine Reminder 💊',
        'Time to take ${item.name} (${item.dosage})',
        snackPosition: SnackPosition.TOP,
        duration: const Duration(seconds: 5),
      );

      // Trigger OneSignal Push & Caretaker Email Alert
      OneSignalService().triggerMedicineTimeAlerts(item: item);
    });

    // 2. Local System Notification (works when screen locked/closed)
    final notifId = item.id.hashCode.abs() % 100000;
    NotificationService().scheduleNotification(
      id: notifId,
      title: 'MediCare Reminder',
      body: 'Time to take ${item.name} (${item.dosage})',
      scheduledDate: target,
    );
  }

  Future<void> saveMedicine(MedicineReminder item) async {
    try {
      isLoading.value = true;
      await FirestoreService.instance.saveMedicine(item);
      final index = medicines.indexWhere((m) => m.id == item.id);
      if (index >= 0) {
        medicines[index] = item;
      } else {
        medicines.add(item);
      }
      scheduleReminder(item);
      Get.snackbar('Success', '${item.name} saved successfully');
    } catch (e) {
      Get.snackbar('Error', 'Failed to save medicine');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> deleteMedicine(String id) async {
    try {
      _timers[id]?.cancel();
      final notifId = id.hashCode.abs() % 100000;
      NotificationService().cancelNotification(notifId);

      await FirestoreService.instance.deleteMedicine(id);
      medicines.removeWhere((m) => m.id == id);
      Get.snackbar('Deleted', 'Medicine reminder removed');
    } catch (e) {
      Get.snackbar('Error', 'Failed to delete medicine');
    }
  }

  List<MedicineReminder> get filteredMedicines {
    final q = searchQuery.value.trim().toLowerCase();
    return medicines.where((item) {
      final matchesQuery = q.isEmpty ||
          item.name.toLowerCase().contains(q) ||
          item.dosage.toLowerCase().contains(q);
      if (!matchesQuery) return false;
      if (selectedFilter.value == 'Taken') return item.status == 'Taken';
      if (selectedFilter.value == 'Upcoming') return item.status != 'Taken';
      if (selectedFilter.value == 'Shared') return item.familyMemberName != null;
      return true;
    }).toList();
  }
}
