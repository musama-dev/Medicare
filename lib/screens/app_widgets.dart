import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'dashboardscreen.dart';
import 'family_members_screen.dart';
import 'history_screen.dart';
import 'medicine_reminders_screen.dart';
import 'profile_settings_screen.dart';

class AppColors {
  static const blue = Color(0xFF2563EB);
  static const blueSoft = Color(0xFFEFF6FF);
  static const green = Color(0xFF22C55E);
  static const greenSoft = Color(0xFFDCFCE7);
  static const bg = Color(0xFFF8FAFC);
  static const card = Color(0xFFFFFFFF);
  static const navy = Color(0xFF0F172A);
  static const grey = Color(0xFF64748B);
  static const muted = Color(0xFF94A3B8);
  static const border = Color(0xFFE2E8F0);
  static const warning = Color(0xFFF59E0B);
  static const warningSoft = Color(0xFFFEF3C7);
  static const error = Color(0xFFEF4444);
  static const errorSoft = Color(0xFFFEE2E2);
}

AppBar appBar(
  BuildContext context,
  String title, {
  List<Widget>? actions,
  bool showBack = true,
  bool showDrawer = true,
}) {
  return AppBar(
    backgroundColor: AppColors.card,
    elevation: 0,
    scrolledUnderElevation: 0,
    automaticallyImplyLeading: false,
    leading: showBack
        ? IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.navy, size: 20),
            onPressed: () => Navigator.maybePop(context),
          )
        : (showDrawer
            ? Builder(
                builder: (ctx) => IconButton(
                  icon: const Icon(Icons.menu_rounded, color: AppColors.navy, size: 24),
                  onPressed: () => Scaffold.of(ctx).openDrawer(),
                  tooltip: 'Open Navigation Drawer',
                ),
              )
            : null),
    title: Text(
      title,
      style: const TextStyle(
        color: AppColors.navy,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
    ),
    actions: actions,
    bottom: PreferredSize(
      preferredSize: const Size.fromHeight(1),
      child: Container(height: 1, color: AppColors.border),
    ),
  );
}

BoxDecoration appCardDecoration({
  Color? borderColor,
  Color color = AppColors.card,
  double radius = 18,
}) {
  return BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: borderColor ?? AppColors.border),
    boxShadow: [
      BoxShadow(
        color: const Color(0xFF0F172A).withValues(alpha: 0.04),
        blurRadius: 16,
        offset: const Offset(0, 4),
      ),
    ],
  );
}

InputDecoration appInputDecoration(String hint, IconData icon, {Widget? suffix}) {
  const shape = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(14)),
    borderSide: BorderSide(color: AppColors.border),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: AppColors.muted, fontSize: 14),
    prefixIcon: Icon(icon, color: AppColors.grey, size: 20),
    suffixIcon: suffix,
    filled: true,
    fillColor: AppColors.card,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
    border: shape,
    enabledBorder: shape,
    focusedBorder: const OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: AppColors.blue, width: 1.6),
    ),
    errorBorder: const OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: AppColors.error, width: 1.2),
    ),
    focusedErrorBorder: const OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: AppColors.error, width: 1.5),
    ),
  );
}

Widget appBottomNav(BuildContext context, int currentIndex) {
  return Container(
    decoration: BoxDecoration(
      color: AppColors.card,
      border: const Border(top: BorderSide(color: AppColors.border)),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF0F172A).withValues(alpha: 0.04),
          blurRadius: 12,
          offset: const Offset(0, -2),
        ),
      ],
    ),
    child: BottomNavigationBar(
      currentIndex: currentIndex,
      type: BottomNavigationBarType.fixed,
      backgroundColor: AppColors.card,
      elevation: 0,
      selectedItemColor: AppColors.blue,
      unselectedItemColor: AppColors.grey,
      selectedFontSize: 11.5,
      unselectedFontSize: 11.5,
      selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600),
      onTap: (index) {
        if (index == currentIndex) return;
        if (index == 0) {
          if (Navigator.canPop(context)) {
            Navigator.popUntil(context, (route) => route.isFirst);
          } else {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const DashboardScreen()),
            );
          }
          return;
        }
        late final Widget destination;
        switch (index) {
          case 1:
            destination = const MedicineRemindersScreen();
            break;
          case 2:
            destination = const HistoryScreen();
            break;
          case 3:
            destination = const FamilyMembersScreen();
            break;
          default:
            destination = const ProfileSettingsScreen();
        }
        final route = MaterialPageRoute(builder: (_) => destination);
        currentIndex == 0
            ? Navigator.push(context, route)
            : Navigator.pushReplacement(context, route);
      },
      items: const [
        BottomNavigationBarItem(
          icon: Icon(Icons.home_outlined),
          activeIcon: Icon(Icons.home_rounded),
          label: 'Home',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.medication_outlined),
          activeIcon: Icon(Icons.medication_rounded),
          label: 'Medicines',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.history_rounded),
          activeIcon: Icon(Icons.history_rounded),
          label: 'History',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.groups_outlined),
          activeIcon: Icon(Icons.groups_rounded),
          label: 'Family',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.person_outline_rounded),
          activeIcon: Icon(Icons.person_rounded),
          label: 'Profile',
        ),
      ],
    ),
  );
}

void showAppSnack(
  BuildContext context, {
  required String message,
  Color backgroundColor = AppColors.navy,
  IconData icon = Icons.check_circle_outline_rounded,
  Color iconColor = AppColors.green,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: backgroundColor,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        duration: const Duration(seconds: 2),
        content: Row(
          children: [
            Icon(icon, color: iconColor, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
      ),
    );
}

class StatusPill extends StatelessWidget {
  final String status;

  const StatusPill({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final normalized = status.toLowerCase();
    late final Color fg;
    late final Color bg;
    if (normalized == 'taken' || normalized == 'active' || normalized == 'completed') {
      fg = AppColors.green;
      bg = AppColors.greenSoft;
    } else if (normalized == 'missed' || normalized == 'overdue') {
      fg = AppColors.error;
      bg = AppColors.errorSoft;
    } else if (normalized == 'pending' || normalized == 'paused') {
      fg = AppColors.warning;
      bg = AppColors.warningSoft;
    } else {
      fg = AppColors.blue;
      bg = AppColors.blueSoft;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        style: TextStyle(color: fg, fontSize: 11.5, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class LabeledFormField extends StatelessWidget {
  final String label;
  final Widget child;

  const LabeledFormField({super.key, required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: AppColors.navy, fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}

class DropdownPickerField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final List<String> options;
  final FormFieldValidator<String> validator;
  final VoidCallback onChanged;

  const DropdownPickerField({
    super.key,
    required this.controller,
    required this.hint,
    required this.icon,
    required this.options,
    required this.validator,
    required this.onChanged,
  });

  Future<void> _openMenu(BuildContext context) async {
    final box = context.findRenderObject()! as RenderBox;
    final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
    final topLeft = box.localToGlobal(Offset.zero, ancestor: overlay);
    final position = RelativeRect.fromLTRB(
      topLeft.dx,
      topLeft.dy + box.size.height + 6,
      overlay.size.width - topLeft.dx - box.size.width,
      0,
    );
    final picked = await showMenu<String>(
      context: context,
      position: position,
      color: Colors.white,
      surfaceTintColor: Colors.white,
      elevation: 8,
      constraints: BoxConstraints(minWidth: box.size.width, maxWidth: box.size.width, maxHeight: 300),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      items: [
        for (final option in options)
          PopupMenuItem<String>(
            value: option,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    option,
                    style: TextStyle(
                      color: controller.text == option ? AppColors.blue : AppColors.navy,
                      fontSize: 15,
                      fontWeight: controller.text == option ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
                if (controller.text == option)
                  const Icon(Icons.check_rounded, color: AppColors.blue, size: 18),
              ],
            ),
          ),
      ],
    );
    if (picked != null) {
      controller.text = picked;
      onChanged();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (fieldContext) => InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openMenu(fieldContext),
        child: IgnorePointer(
          child: TextFormField(
            controller: controller,
            readOnly: true,
            canRequestFocus: false,
            style: const TextStyle(color: AppColors.navy, fontSize: 15),
            decoration: appInputDecoration(
              hint,
              icon,
              suffix: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.grey),
            ),
            validator: validator,
          ),
        ),
      ),
    );
  }
}

class UserAvatar extends StatelessWidget {
  final String name;
  final String? photoBase64;
  final double radius;
  final Color backgroundColor;
  final Color textColor;
  final double fontSize;

  const UserAvatar({
    super.key,
    required this.name,
    this.photoBase64,
    this.radius = 22,
    this.backgroundColor = AppColors.blue,
    this.textColor = Colors.white,
    this.fontSize = 15,
  });

  String _initials(String raw) {
    final parts =
        raw.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'MC';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  Uint8List? _decodePhoto() {
    final raw = photoBase64;
    if (raw == null || raw.isEmpty) return null;
    try {
      return base64Decode(raw);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _decodePhoto();
    if (bytes != null) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: backgroundColor,
        backgroundImage: MemoryImage(bytes),
      );
    }
    return CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor,
      child: Text(
        _initials(name),
        style: TextStyle(
          color: textColor,
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
