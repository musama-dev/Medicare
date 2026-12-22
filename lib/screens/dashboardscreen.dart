import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import '../controllers/auth_controller.dart';
import '../models/medicine_models.dart';
import '../routes/app_routes.dart';
import '../services/firestore_service.dart';
import '../services/notification_service.dart';
import '../services/onesignal_service.dart';
import '../widgets/app_navigation_drawer.dart';
import 'add_medicine_screen.dart';
import 'app_widgets.dart';
import 'family_members_screen.dart';
import 'history_screen.dart';
import 'medicine_details_screen.dart';
import 'medicine_reminders_screen.dart';
import 'notifications_screen.dart';
import 'profile_settings_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  final List<MedicineReminder> _medicines = [];
  final List<MedicineHistory> _history = [];
  int _familyCount = 0;
  int _unreadNotifications = 0;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService().ensurePermissions();
      final current = FirebaseAuth.instance.currentUser;
      if (current != null) {
        OneSignalService().setExternalUser(
          current.email ?? '',
          uid: current.uid,
        );
      }
    });
    _loadDashboardData();
    FirestoreService.instance.startRealtimeMedicineSync(
      onChanged: (meds) {
        if (!mounted) return;
        setState(() {
          _medicines
            ..clear()
            ..addAll(meds);
          MedicineRemindersScreen.reminders
            ..clear()
            ..addAll(meds);
        });
      },
    );
  }

  Future<void> _loadDashboardData() async {
    setState(() => _isLoading = true);
    try {
      final storage = GetStorage();
      final pendingCode = (storage.read('pending_invite_code') as String?) ?? '';
      if (pendingCode.isNotEmpty) {
        try {
          final ownerName =
              await FirestoreService.instance.acceptFamilyInvite(pendingCode);
          await storage.remove('pending_invite_code');
          if (mounted) {
            showAppSnack(
              context,
              message: 'Connected & synced with $ownerName',
            );
          }
        } catch (e) {
          await storage.remove('pending_invite_code');
        }
      }

      final results = await Future.wait([
        FirestoreService.instance.getMedicines(),
        FirestoreService.instance.getNotifications(),
        FirestoreService.instance.getHistory(),
        FirestoreService.instance.getFamilyMembers(),
      ]);
      final meds = results[0] as List<MedicineReminder>;
      final notifs = results[1] as List<AppNotificationItem>;
      final history = results[2] as List<MedicineHistory>;
      final family = results[3] as List<FamilyMember>;

      if (!mounted) return;
      setState(() {
        _medicines
          ..clear()
          ..addAll(meds);
        MedicineRemindersScreen.reminders
          ..clear()
          ..addAll(meds);
        _history
          ..clear()
          ..addAll(history);
        _familyCount = family.length;
        _unreadNotifications = notifs.where((n) => !n.isRead).length;
      });
      NotificationService().scheduleAllMedicines(meds);
      OneSignalService().syncCloudAlarmsIfNeeded(meds);
    } catch (e) {
      debugPrint('Error loading dashboard data: $e');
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

  String _todayLabel() {
    final now = DateTime.now();
    return '${_weekdays[now.weekday - 1]}, ${_months[now.month - 1]} ${now.day}';
  }

  Future<void> _quickTakeMedicine(MedicineReminder med) async {
    final updated = med.copyWith(status: 'Taken');
    await FirestoreService.instance.saveMedicine(updated);
    await NotificationService().cancelMedicineAlarms(updated.id);
    await FirestoreService.instance.logMedicineHistory(
      medicine: updated,
      status: 'Taken',
    );
    if (!mounted) return;
    await _loadDashboardData();
    if (!mounted) return;
    showAppSnack(context, message: '${med.name} marked as taken');
  }

  @override
  Widget build(BuildContext context) {
    final auth = Get.find<AuthController>();
    final takenCount = _medicines.where((m) => m.status == 'Taken').length;
    final missedCount = _medicines.where((m) => m.status == 'Missed').length;
    final upcomingList =
        _medicines.where((m) => m.status != 'Taken').toList();
    final progress = _medicines.isEmpty ? 0.0 : takenCount / _medicines.length;

    final histTaken = _history.where((h) => h.isTaken).length;
    final adherencePercent =
        _history.isEmpty ? 0 : ((histTaken / _history.length) * 100).round();

    return Scaffold(
      backgroundColor: AppColors.bg,
      drawer: const AppNavigationDrawer(currentRoute: Routes.DASHBOARD),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.blue,
          onRefresh: _loadDashboardData,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Header Row
                Row(
                  children: [
                    Builder(
                      builder: (ctx) => IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: const Icon(
                          Icons.menu_rounded,
                          color: AppColors.navy,
                          size: 25,
                        ),
                        onPressed: () => Scaffold.of(ctx).openDrawer(),
                        tooltip: 'Open Menu Drawer',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Obx(() {
                        final rawName = auth.user.value?.fullName ?? '';
                        final displayName = rawName.trim().isNotEmpty
                            ? rawName.trim()
                            : 'MediCare User';
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _greeting(),
                              style: const TextStyle(
                                color: AppColors.grey,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.navy,
                                fontSize: 20,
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
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.card,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: IconButton(
                            padding: EdgeInsets.zero,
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
                              size: 21,
                            ),
                          ),
                        ),
                        if (_unreadNotifications > 0)
                          Positioned(
                            right: 8,
                            top: 8,
                            child: Container(
                              width: 8,
                              height: 8,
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
                      final user = auth.user.value;
                      final name = user?.fullName ?? 'MC';
                      return GestureDetector(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ProfileSettingsScreen(),
                          ),
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.border),
                          ),
                          child: UserAvatar(
                            name: name,
                            photoBase64: user?.photoBase64,
                            radius: 20,
                            backgroundColor: AppColors.blueSoft,
                            textColor: AppColors.blue,
                            fontSize: 13.5,
                          ),
                        ),
                      );
                    }),
                  ],
                ),

                const SizedBox(height: 18),

                // Hero Summary Card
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
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  "Today's Medicine\nSummary",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 17,
                                    height: 1.25,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  '${_todayLabel()} • ${_medicines.length} dose${_medicines.length == 1 ? '' : 's'} scheduled',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.88),
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${(progress * 100).round()}% Done',
                              style: const TextStyle(
                                color: AppColors.blue,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 8,
                          backgroundColor: Colors.white.withValues(alpha: 0.25),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AppColors.green,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          _HeroStatCard(
                            icon: Icons.check_circle_rounded,
                            iconColor: AppColors.green,
                            label: 'Taken',
                            value: '$takenCount',
                          ),
                          const SizedBox(width: 8),
                          _HeroStatCard(
                            icon: Icons.schedule_rounded,
                            iconColor: AppColors.blue,
                            label: 'Upcoming',
                            value: '${upcomingList.length}',
                          ),
                          const SizedBox(width: 8),
                          _HeroStatCard(
                            icon: Icons.error_rounded,
                            iconColor: AppColors.error,
                            label: 'Missed',
                            value: '$missedCount',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Upcoming Doses Header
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
                const SizedBox(height: 6),

                if (_isLoading && _medicines.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: CircularProgressIndicator(color: AppColors.blue),
                    ),
                  )
                else if (upcomingList.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: appCardDecoration(),
                    child: Row(
                      children: [
                        Icon(
                          _medicines.isEmpty
                              ? Icons.medication_outlined
                              : Icons.verified_rounded,
                          color: _medicines.isEmpty
                              ? AppColors.blue
                              : AppColors.green,
                          size: 24,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _medicines.isEmpty
                                ? 'No medicines scheduled yet. Tap Add Medicine below to get started.'
                                : 'All scheduled medicines are completed for now.',
                            style: const TextStyle(
                              color: AppColors.navy,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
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
                                builder: (_) =>
                                    MedicineDetailsScreen(medicine: med),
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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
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
                                TextButton.icon(
                                  onPressed: () => _quickTakeMedicine(med),
                                  icon: const Icon(
                                    Icons.check_rounded,
                                    size: 16,
                                    color: AppColors.green,
                                  ),
                                  label: const Text(
                                    'Take',
                                    style: TextStyle(
                                      color: AppColors.green,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                  style: TextButton.styleFrom(
                                    backgroundColor: AppColors.greenSoft,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20),
                                    ),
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
                  childAspectRatio: 1.15,
                  children: [
                    _dashboardCard(
                      icon: Icons.add_circle_outline_rounded,
                      title: 'Add Medicine',
                      subtitle: 'New schedule',
                      color: AppColors.green,
                      softColor: AppColors.greenSoft,
                      onTap: () async {
                        final added = await Navigator.push<MedicineReminder>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AddMedicineScreen(),
                          ),
                        );
                        if (added != null) {
                          await MedicineRemindersScreen.saveReminderToFirestore(
                            added,
                          );
                          _loadDashboardData();
                        }
                      },
                    ),
                    _dashboardCard(
                      icon: Icons.medication_rounded,
                      title: 'My Medicines',
                      subtitle:
                          '${_medicines.length} active med${_medicines.length == 1 ? '' : 's'}',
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
                      subtitle: _history.isEmpty
                          ? 'No logs yet'
                          : '$adherencePercent% adherence',
                      color: const Color(0xFF8B5CF6),
                      softColor: const Color(0xFFF3E8FF),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const HistoryScreen(),
                          ),
                        );
                        _loadDashboardData();
                      },
                    ),
                    _dashboardCard(
                      icon: Icons.groups_rounded,
                      title: 'Family Care',
                      subtitle: '$_familyCount connected',
                      color: const Color(0xFF0EA5E9),
                      softColor: const Color(0xFFE0F2FE),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const FamilyMembersScreen(),
                          ),
                        );
                        _loadDashboardData();
                      },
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
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: softColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 22, color: color),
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

class _HeroStatCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  const _HeroStatCard({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 14, color: iconColor),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.grey,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(
                color: AppColors.navy,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
