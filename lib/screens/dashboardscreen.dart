import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/auth_controller.dart';
import '../models/medicine_models.dart';
import '../routes/app_routes.dart';
import '../services/firestore_service.dart';
import '../widgets/app_navigation_drawer.dart';
import 'add_medicine_screen.dart';
import 'app_widgets.dart';
import 'family_members_screen.dart';
import 'history_screen.dart';
import 'medicine_details_screen.dart';
import 'medicine_reminders_screen.dart';
import 'notifications_screen.dart';
import 'profile_settings_screen.dart';

class Dashboard_screem extends StatefulWidget {
  const Dashboard_screem({super.key});

  @override
  State<Dashboard_screem> createState() => _Dashboard_screemState();
}

class _Dashboard_screemState extends State<Dashboard_screem> {
  final List<MedicineReminder> _medicines = [];
  int _unreadNotifications = 2;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        FirestoreService.instance.getMedicines(),
        FirestoreService.instance.getNotifications(),
      ]);
      final meds = results[0] as List<MedicineReminder>;
      final notifs = results[1] as List<AppNotificationItem>;
      if (!mounted) return;
      setState(() {
        _medicines
          ..clear()
          ..addAll(meds.isNotEmpty ? meds : MedicineRemindersScreen.reminders);
        if (meds.isNotEmpty) {
          MedicineRemindersScreen.reminders
            ..clear()
            ..addAll(meds);
        }
        _unreadNotifications =
            notifs.isNotEmpty ? notifs.where((n) => !n.isRead).length : meds.length;
      });
    } catch (_) {
      if (mounted && _medicines.isEmpty) {
        setState(() => _medicines.addAll(MedicineRemindersScreen.reminders));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning,';
    if (hour < 17) return 'Good Afternoon,';
    return 'Good Evening,';
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'MC';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  Future<void> _quickTakeMedicine(MedicineReminder med) async {
    final updated = med.copyWith(status: 'Taken');
    await FirestoreService.instance.saveMedicine(updated);
    await FirestoreService.instance.logMedicineHistory(
      medicine: updated,
      status: 'Taken',
    );
    if (!mounted) return;
    setState(() {
      final idx = _medicines.indexWhere((m) => m.id == med.id);
      if (idx != -1) _medicines[idx] = updated;
    });
    showAppSnack(context, message: '${med.name} marked as taken');
  }

  @override
  Widget build(BuildContext context) {
    final auth = Get.find<AuthController>();
    final takenCount = _medicines.where((m) => m.status == 'Taken').length;
    final missedCount = _medicines.where((m) => m.status == 'Missed').length;
    final upcomingList = _medicines.where((m) => m.status != 'Taken').toList();
    final progress = _medicines.isEmpty ? 0.0 : takenCount / _medicines.length;

    return Scaffold(
      backgroundColor: AppColors.bg,
      drawer: const AppNavigationDrawer(currentRoute: Routes.DASHBOARD),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.blue,
          onRefresh: _loadDashboardData,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Builder(
                      builder: (ctx) => IconButton(
                        icon: const Icon(Icons.menu_rounded, color: AppColors.navy, size: 26),
                        onPressed: () => Scaffold.of(ctx).openDrawer(),
                        tooltip: 'Open Menu Drawer',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Obx(() {
                        final rawName = auth.user.value?.fullName ?? '';
                        final displayName =
                            rawName.trim().isNotEmpty ? rawName.trim() : 'MediCare User';
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _greeting(),
                              style: const TextStyle(
                                color: AppColors.grey,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.navy,
                                fontSize: 23,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                            ),
                          ],
                        );
                      }),
                    ),
                    Stack(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: AppColors.card,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: IconButton(
                            onPressed: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const NotificationsScreen(),
                                ),
                              );
                              _loadDashboardData();
                            },
                            icon: const Icon(
                              Icons.notifications_none_rounded,
                              color: AppColors.navy,
                            ),
                          ),
                        ),
                        if (_unreadNotifications > 0)
                          Positioned(
                            right: 8,
                            top: 8,
                            child: Container(
                              width: 9,
                              height: 9,
                              decoration: const BoxDecoration(
                                color: AppColors.error,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 10),
                    Obx(() {
                      final name = auth.user.value?.fullName ?? 'MC';
                      return GestureDetector(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ProfileSettingsScreen(),
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 22,
                          backgroundColor: AppColors.blue,
                          child: Text(
                            _initials(name),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.blue,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.blue.withValues(alpha: 0.25),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            "Today's Medicine Summary",
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${(progress * 100).round()}% Done',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '$takenCount of ${_medicines.length} medicines completed today',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.88),
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 14),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 8,
                          backgroundColor: Colors.white.withValues(alpha: 0.24),
                          valueColor: const AlwaysStoppedAnimation<Color>(AppColors.green),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          _SummaryPill(label: 'Taken', value: '$takenCount'),
                          const SizedBox(width: 8),
                          _SummaryPill(label: 'Upcoming', value: '${upcomingList.length}'),
                          const SizedBox(width: 8),
                          _SummaryPill(label: 'Missed', value: '$missedCount'),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Upcoming Doses',
                      style: TextStyle(
                        color: AppColors.navy,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const MedicineRemindersScreen(),
                          ),
                        );
                        _loadDashboardData();
                      },
                      child: const Text(
                        'View all',
                        style: TextStyle(
                          color: AppColors.blue,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_isLoading && _medicines.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(child: CircularProgressIndicator(color: AppColors.blue)),
                  )
                else if (upcomingList.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: appCardDecoration(),
                    child: const Row(
                      children: [
                        Icon(Icons.verified_rounded, color: AppColors.green, size: 24),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'All scheduled medicines are completed for now.',
                            style: TextStyle(color: AppColors.navy, fontSize: 13.5, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  for (final med in upcomingList.take(2)) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: appCardDecoration(),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => MedicineDetailsScreen(medicine: med),
                              ),
                            );
                            _loadDashboardData();
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: AppColors.blueSoft,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(
                                    Icons.medication_rounded,
                                    color: AppColors.blue,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        med.name,
                                        style: const TextStyle(
                                          color: AppColors.navy,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${med.dosage} • ${med.time}${med.familyMemberName != null ? ' • ${med.familyMemberName}' : ''}',
                                        style: const TextStyle(
                                          color: AppColors.grey,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => _quickTakeMedicine(med),
                                  style: TextButton.styleFrom(
                                    backgroundColor: AppColors.greenSoft,
                                    foregroundColor: AppColors.green,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: const Text(
                                    'Take',
                                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                const SizedBox(height: 14),
                const Text(
                  'Quick Actions',
                  style: TextStyle(
                    color: AppColors.navy,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.08,
                  children: [
                    _dashboardCard(
                      icon: Icons.add_circle_outline_rounded,
                      title: 'Add Medicine',
                      subtitle: 'Smart schedule',
                      color: AppColors.green,
                      softColor: AppColors.greenSoft,
                      onTap: () async {
                        final added = await Navigator.push<MedicineReminder>(
                          context,
                          MaterialPageRoute(builder: (_) => const AddMedicineScreen()),
                        );
                        if (added != null) {
                          await MedicineRemindersScreen.saveReminderToFirestore(added);
                          MedicineRemindersScreen.reminders.add(added);
                          _loadDashboardData();
                        }
                      },
                    ),
                    _dashboardCard(
                      icon: Icons.medication_rounded,
                      title: 'My Medicines',
                      subtitle: '${_medicines.length} prescriptions',
                      color: AppColors.blue,
                      softColor: AppColors.blueSoft,
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const MedicineRemindersScreen(),
                          ),
                        );
                        _loadDashboardData();
                      },
                    ),
                    _dashboardCard(
                      icon: Icons.history_rounded,
                      title: 'History',
                      subtitle: 'Adherence log',
                      color: const Color(0xFF8B5CF6),
                      softColor: const Color(0xFFF3E8FF),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const HistoryScreen()),
                        );
                        _loadDashboardData();
                      },
                    ),
                    _dashboardCard(
                      icon: Icons.groups_rounded,
                      title: 'Family Members',
                      subtitle: 'Shared care',
                      color: const Color(0xFF0EA5E9),
                      softColor: const Color(0xFFE0F2FE),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const FamilyMembersScreen()),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: appBottomNav(context, 0),
    );
  }

  Widget _dashboardCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required Color softColor,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: appCardDecoration(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: softColor,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(icon, size: 24, color: color),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.navy,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.grey,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryPill extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryPill({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.9),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
