import 'package:get/get.dart';
import '../models/medicine_models.dart';
import '../services/firestore_service.dart';

class NotificationController extends GetxController {
  final isLoading = false.obs;
  final notifications = <AppNotificationItem>[].obs;
  final selectedCategory = 'All'.obs;

  @override
  void onInit() {
    super.onInit();
    fetchNotifications();
  }

  Future<void> fetchNotifications() async {
    try {
      isLoading.value = true;
      final list = await FirestoreService.instance.getNotifications();
      notifications.assignAll(list);
    } catch (e) {
      Get.snackbar('Error', 'Could not load notifications');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> markAllAsRead() async {
    try {
      await FirestoreService.instance.markAllNotificationsRead(notifications);
      final updated = notifications.map((n) => n.copyWith(isRead: true)).toList();
      notifications.assignAll(updated);
      Get.snackbar('Success', 'All notifications marked as read');
    } catch (e) {
      Get.snackbar('Error', 'Failed to mark as read');
    }
  }

  int get unreadCount {
    return notifications.where((n) => !n.isRead).length;
  }
}
