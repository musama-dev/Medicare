import 'package:get/get.dart';
import '../bindings/dashboard_binding.dart';
import '../bindings/family_binding.dart';
import '../bindings/history_binding.dart';
import '../bindings/medicine_binding.dart';
import '../bindings/notification_binding.dart';
import '../bindings/profile_binding.dart';
import '../screens/welcome_screen.dart';
import '../screens/add_family_member_screen.dart';
import '../screens/add_medicine_screen.dart';
import '../screens/change_password_screen.dart';
import '../screens/dashboardscreen.dart';
import '../screens/email_verification_screen.dart';
import '../screens/family_members_screen.dart';
import '../screens/history_screen.dart';
import '../screens/loginscreen.dart';
import '../screens/medicine_details_screen.dart';
import '../screens/medicine_reminders_screen.dart';
import '../screens/notification_settings_screen.dart';
import '../screens/notifications_screen.dart';
import '../screens/privacy_lock_screen.dart';
import '../screens/profile_settings_screen.dart';
import '../screens/register_screen.dart';
import '../screens/splash_screen.dart';
import 'app_routes.dart';

class AppPages {
  static final pages = [
    GetPage(
      name: Routes.SPLASH,
      page: () => const SplashScreen(),
    ),
    GetPage(
      name: Routes.WELCOME,
      page: () => const WelcomeScreen(),
    ),
    GetPage(
      name: Routes.LOGIN,
      page: () => const LoginScreen(),
    ),
    GetPage(
      name: Routes.REGISTER,
      page: () => const RegisterScreen(),
    ),
    GetPage(
      name: Routes.VERIFY_EMAIL,
      page: () => const EmailVerificationScreen(),
    ),
    GetPage(
      name: Routes.DASHBOARD,
      page: () => const DashboardScreen(),
      binding: DashboardBinding(),
    ),
    GetPage(
      name: Routes.MEDICINES,
      page: () => const MedicineRemindersScreen(),
      binding: MedicineBinding(),
    ),
    GetPage(
      name: Routes.ADD_MEDICINE,
      page: () => const AddMedicineScreen(),
      binding: MedicineBinding(),
    ),
    GetPage(
      name: Routes.MEDICINE_DETAILS,
      page: () => const MedicineDetailsScreen(),
      binding: MedicineBinding(),
    ),
    GetPage(
      name: Routes.FAMILY,
      page: () => const FamilyMembersScreen(),
      binding: FamilyBinding(),
    ),
    GetPage(
      name: Routes.ADD_FAMILY,
      page: () => const AddFamilyMemberScreen(),
      binding: FamilyBinding(),
    ),
    GetPage(
      name: Routes.HISTORY,
      page: () => const HistoryScreen(),
      binding: HistoryBinding(),
    ),
    GetPage(
      name: Routes.NOTIFICATIONS,
      page: () => const NotificationsScreen(),
      binding: NotificationBinding(),
    ),
    GetPage(
      name: Routes.PROFILE,
      page: () => const ProfileSettingsScreen(),
      binding: ProfileBinding(),
    ),
    GetPage(
      name: Routes.CHANGE_PASSWORD,
      page: () => const ChangePasswordScreen(),
    ),
    GetPage(
      name: Routes.NOTIFICATION_SETTINGS,
      page: () => const NotificationSettingsScreen(),
    ),
    GetPage(
      name: Routes.PRIVACY_LOCK,
      page: () => const PrivacyLockScreen(),
    ),
  ];
}
