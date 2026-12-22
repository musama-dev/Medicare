import 'package:get/get.dart';
import '../controllers/auth_controller.dart';
import '../services/firebase_auth_service.dart';
import '../services/firestore_service.dart';
import '../services/notification_service.dart';
import '../services/onesignal_service.dart';
import '../services/email_service.dart';

class InitialBinding extends Bindings {
  @override
  void dependencies() {
    Get.put<FirebaseAuthService>(FirebaseAuthService(), permanent: true);
    Get.put<FirestoreService>(FirestoreService.instance, permanent: true);
    Get.put<NotificationService>(NotificationService(), permanent: true);
    Get.put<OneSignalService>(OneSignalService(), permanent: true);
    Get.put<EmailService>(EmailService.instance, permanent: true);

    Get.put<AuthController>(AuthController(), permanent: true);
  }
}
