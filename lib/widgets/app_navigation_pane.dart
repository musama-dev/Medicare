import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../routes/app_routes.dart';
import '../theme/app_theme.dart';

class AppNavigationPane extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int>? onDestinationSelected;

  const AppNavigationPane({
    super.key,
    required this.selectedIndex,
    this.onDestinationSelected,
  });

  @override
  Widget build(BuildContext context) {
    return NavigationRail(
      selectedIndex: selectedIndex,
      onDestinationSelected: (index) {
        if (onDestinationSelected != null) {
          onDestinationSelected!(index);
        } else {
          switch (index) {
            case 0:
              Get.toNamed(Routes.DASHBOARD);
              break;
            case 1:
              Get.toNamed(Routes.MEDICINES);
              break;
            case 2:
              Get.toNamed(Routes.HISTORY);
              break;
            case 3:
              Get.toNamed(Routes.FAMILY);
              break;
            case 4:
              Get.toNamed(Routes.PROFILE);
              break;
          }
        }
      },
      labelType: NavigationRailLabelType.all,
      backgroundColor: AppColors.card,
      selectedIconTheme: const IconThemeData(color: AppColors.blue),
      unselectedIconTheme: const IconThemeData(color: AppColors.grey),
      selectedLabelTextStyle: const TextStyle(
        color: AppColors.blue,
        fontWeight: FontWeight.w700,
        fontSize: 12,
      ),
      unselectedLabelTextStyle: const TextStyle(
        color: AppColors.grey,
        fontWeight: FontWeight.w400,
        fontSize: 12,
      ),
      leading: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: CircleAvatar(
          radius: 20,
          backgroundColor: AppColors.blueSoft,
          child: const Icon(Icons.medication_rounded, color: AppColors.blue, size: 22),
        ),
      ),
      destinations: const [
        NavigationRailDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home_rounded),
          label: Text('Home'),
        ),
        NavigationRailDestination(
          icon: Icon(Icons.medication_outlined),
          selectedIcon: Icon(Icons.medication_rounded),
          label: Text('Medicines'),
        ),
        NavigationRailDestination(
          icon: Icon(Icons.history_rounded),
          selectedIcon: Icon(Icons.history_rounded),
          label: Text('History'),
        ),
        NavigationRailDestination(
          icon: Icon(Icons.groups_outlined),
          selectedIcon: Icon(Icons.groups_rounded),
          label: Text('Family'),
        ),
        NavigationRailDestination(
          icon: Icon(Icons.person_outline_rounded),
          selectedIcon: Icon(Icons.person_rounded),
          label: Text('Profile'),
        ),
      ],
    );
  }
}
