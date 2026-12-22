import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/auth_controller.dart';
import '../routes/app_routes.dart';
import '../theme/app_theme.dart';

class AppNavigationDrawer extends StatelessWidget {
  final String currentRoute;

  const AppNavigationDrawer({
    super.key,
    this.currentRoute = Routes.DASHBOARD,
  });

  @override
  Widget build(BuildContext context) {
    final authController = Get.find<AuthController>();

    return Drawer(
      backgroundColor: AppColors.card,
      child: Column(
        children: [
          // Header Section
          Obx(() {
            final user = authController.user.value;
            final fullName = user?.fullName.isNotEmpty == true ? user!.fullName : 'MediCare User';
            final email = user?.email.isNotEmpty == true ? user!.email : 'user@medicare.com';
            final initial = fullName.isNotEmpty ? fullName[0].toUpperCase() : 'M';

            return UserAccountsDrawerHeader(
              decoration: const BoxDecoration(
                color: AppColors.blue,
                image: DecorationImage(
                  image: AssetImage('assets/medicare_logo_png.png'),
                  fit: BoxFit.cover,
                  opacity: 0.08,
                ),
              ),
              currentAccountPicture: CircleAvatar(
                radius: 36,
                backgroundColor: Colors.white,
                child: Text(
                  initial,
                  style: const TextStyle(
                    color: AppColors.blue,
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              accountName: Text(
                fullName,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              accountEmail: Row(
                children: [
                  const Icon(Icons.verified_user_rounded, color: Colors.white70, size: 14),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      email,
                      style: const TextStyle(color: Colors.white, fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            );
          }),

          // Navigation List Items
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                _DrawerSectionHeader(title: 'MAIN MENU'),
                _DrawerItem(
                  icon: Icons.dashboard_outlined,
                  activeIcon: Icons.dashboard_rounded,
                  title: 'Dashboard',
                  route: Routes.DASHBOARD,
                  currentRoute: currentRoute,
                ),
                _DrawerItem(
                  icon: Icons.medication_outlined,
                  activeIcon: Icons.medication_rounded,
                  title: 'Medicine Reminders',
                  route: Routes.MEDICINES,
                  currentRoute: currentRoute,
                ),
                _DrawerItem(
                  icon: Icons.history_rounded,
                  activeIcon: Icons.history_toggle_off_rounded,
                  title: 'Adherence History',
                  route: Routes.HISTORY,
                  currentRoute: currentRoute,
                ),
                _DrawerItem(
                  icon: Icons.groups_outlined,
                  activeIcon: Icons.groups_rounded,
                  title: 'Family & Caregivers',
                  route: Routes.FAMILY,
                  currentRoute: currentRoute,
                ),
                const Divider(height: 24, indent: 16, endIndent: 16, color: AppColors.border),

                _DrawerSectionHeader(title: 'PREFERENCES & ACCOUNT'),
                _DrawerItem(
                  icon: Icons.notifications_none_rounded,
                  activeIcon: Icons.notifications_rounded,
                  title: 'Notification Center',
                  route: Routes.NOTIFICATIONS,
                  currentRoute: currentRoute,
                ),
                _DrawerItem(
                  icon: Icons.tune_rounded,
                  activeIcon: Icons.tune_rounded,
                  title: 'Notification Settings',
                  route: Routes.NOTIFICATION_SETTINGS,
                  currentRoute: currentRoute,
                ),
                _DrawerItem(
                  icon: Icons.person_outline_rounded,
                  activeIcon: Icons.person_rounded,
                  title: 'Profile Settings',
                  route: Routes.PROFILE,
                  currentRoute: currentRoute,
                ),
                _DrawerItem(
                  icon: Icons.lock_outline_rounded,
                  activeIcon: Icons.lock_rounded,
                  title: 'Change Password',
                  route: Routes.CHANGE_PASSWORD,
                  currentRoute: currentRoute,
                ),
              ],
            ),
          ),

          // Footer Action Section
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      authController.logout();
                    },
                    icon: const Icon(Icons.logout_rounded, color: AppColors.error, size: 18),
                    label: const Text(
                      'Logout',
                      style: TextStyle(color: AppColors.error, fontWeight: FontWeight.w600),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.errorSoft),
                      backgroundColor: AppColors.errorSoft.withValues(alpha: 0.3),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DrawerSectionHeader extends StatelessWidget {
  final String title;

  const _DrawerSectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
      child: Text(
        title,
        style: const TextStyle(
          color: AppColors.muted,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String title;
  final String route;
  final String currentRoute;

  const _DrawerItem({
    required this.icon,
    required this.activeIcon,
    required this.title,
    required this.route,
    required this.currentRoute,
  });

  @override
  Widget build(BuildContext context) {
    final isActive = currentRoute == route;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        tileColor: isActive ? AppColors.blueSoft : Colors.transparent,
        leading: Icon(
          isActive ? activeIcon : icon,
          color: isActive ? AppColors.blue : AppColors.grey,
          size: 22,
        ),
        title: Text(
          title,
          style: TextStyle(
            color: isActive ? AppColors.blue : AppColors.navy,
            fontSize: 14,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        onTap: () {
          Navigator.pop(context); // Close Drawer
          if (!isActive) {
            Get.toNamed(route);
          }
        },
      ),
    );
  }
}
