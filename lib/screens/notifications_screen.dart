import 'package:flutter/material.dart';
import '../models/medicine_models.dart';
import '../routes/app_routes.dart';
import '../services/firestore_service.dart';
import '../services/onesignal_service.dart';
import '../widgets/app_navigation_drawer.dart';
import 'app_widgets.dart';
import 'medicine_details_screen.dart';
import 'notification_settings_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static const _categories = [
    'All',
    'Upcoming',
    'Missed',
    'Family',
    'Reminders',
  ];

  final List<AppNotificationItem> _items = [];
  final List<MedicineReminder> _medicines = [];
  String _selectedCategory = 'All';
  bool _isLoading = false;

  NotificationPreferences get _prefs => NotificationSettingsScreen.preferences;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        FirestoreService.instance.getNotifications(),
        FirestoreService.instance.getMedicines(),
      ]);
      final stored = results[0] as List<AppNotificationItem>;
      final medicines = results[1] as List<MedicineReminder>;

      if (!mounted) return;
      setState(() {
        _medicines
          ..clear()
          ..addAll(medicines);
        _items
          ..clear()
          ..addAll(stored);
      });
    } catch (e) {
      debugPrint('Error loading notifications: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _markAllRead() async {
    await FirestoreService.instance.markAllNotificationsRead(_items);
    if (!mounted) return;
    setState(() {
      for (var i = 0; i < _items.length; i++) {
        _items[i] = _items[i].copyWith(isRead: true);
      }
    });
    showAppSnack(context, message: 'All notifications marked as read');
  }

  Future<void> _onTapNotification(AppNotificationItem item, int index) async {
    if (!item.isRead && index >= 0) {
      final updated = item.copyWith(isRead: true);
      setState(() => _items[index] = updated);
      await FirestoreService.instance.saveNotification(updated);
    }
    if (!mounted) return;
    if (item.medicineId != null) {
      final med = _medicines.where((m) => m.id == item.medicineId).firstOrNull;
      if (med != null) {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => MedicineDetailsScreen(medicine: med),
          ),
        );
        _loadNotifications();
      }
    }
  }

  void _openChannelPreferencesSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setModalState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'OneSignal Push Channels',
                  style: TextStyle(
                    color: AppColors.navy,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Choose which healthcare alerts trigger push notifications.',
                  style: TextStyle(color: AppColors.grey, fontSize: 13),
                ),
                const SizedBox(height: 16),
                _SheetSwitch(
                  title: 'Upcoming & Medicine Reminders',
                  value: _prefs.medicine,
                  onChanged: (v) {
                    setModalState(() => _prefs.medicine = v);
                    _prefs.save();
                    setState(() {});
                  },
                ),
                _SheetSwitch(
                  title: 'Missed Dose Alerts',
                  value: _prefs.missedAlerts,
                  onChanged: (v) {
                    setModalState(() => _prefs.missedAlerts = v);
                    _prefs.save();
                    setState(() {});
                  },
                ),
                _SheetSwitch(
                  title: 'Family Care Notifications',
                  value: _prefs.family,
                  onChanged: (v) {
                    setModalState(() => _prefs.family = v);
                    _prefs.save();
                    setState(() {});
                  },
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: () => Navigator.pop(sheetCtx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.blue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Done',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<AppNotificationItem> get _filteredItems {
    if (_selectedCategory == 'All') return _items;
    return _items.where((e) => e.category == _selectedCategory).toList();
  }

  String _relativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d/$m/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredItems;
    final unreadCount = _items.where((e) => !e.isRead).length;

    return Scaffold(
      backgroundColor: AppColors.bg,
      drawer: const AppNavigationDrawer(currentRoute: Routes.NOTIFICATIONS),
      appBar: appBar(
        context,
        'Notifications',
        actions: [
          if (unreadCount > 0)
            TextButton(
              onPressed: _markAllRead,
              child: const Text(
                'Mark all read',
                style: TextStyle(
                  color: AppColors.blue,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
          IconButton(
            onPressed: _openChannelPreferencesSheet,
            tooltip: 'Push Preferences',
            icon: const Icon(Icons.tune_rounded, color: AppColors.navy),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.blue,
          onRefresh: _loadNotifications,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              // Notification & Push Status Summary Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: appCardDecoration(),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: _prefs.oneSignalPush
                                ? AppColors.blueSoft
                                : AppColors.warningSoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.notifications_active_outlined,
                            color: _prefs.oneSignalPush
                                ? AppColors.blue
                                : AppColors.warning,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Flexible(
                                    child: Text(
                                      'Push & Alarm Alerts',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: AppColors.navy,
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  StatusPill(
                                    status: _prefs.oneSignalPush
                                        ? 'Active'
                                        : 'Paused',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Real-time dose & family care updates',
                                style: TextStyle(
                                  color: AppColors.grey,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: _prefs.oneSignalPush,
                          onChanged: (v) {
                            setState(() => _prefs.oneSignalPush = v);
                            _prefs.save();
                            OneSignalService().setPushEnabled(v);
                          },
                          activeThumbColor: Colors.white,
                          activeTrackColor: AppColors.blue,
                          inactiveThumbColor: Colors.white,
                          inactiveTrackColor: const Color(0xFFCBD5E1),
                          trackOutlineColor:
                              const WidgetStatePropertyAll(Colors.transparent),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.bg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _MiniStat(
                              label: 'Unread',
                              value: '$unreadCount',
                              color: AppColors.blue,
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 24,
                            color: AppColors.border,
                          ),
                          Expanded(
                            child: _MiniStat(
                              label: 'Active Meds',
                              value:
                                  '${_medicines.where((m) => m.status != 'Taken').length}',
                              color: AppColors.green,
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 24,
                            color: AppColors.border,
                          ),
                          Expanded(
                            child: _MiniStat(
                              label: 'Lead Time',
                              value: '${_prefs.leadTimeMinutes}m',
                              color: AppColors.navy,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Category Filter Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final category in _categories) ...[
                      ChoiceChip(
                        label: Text(
                          category == 'All'
                              ? 'All (${_items.length})'
                              : '$category (${_items.where((e) => e.category == category).length})',
                        ),
                        selected: _selectedCategory == category,
                        onSelected: (_) =>
                            setState(() => _selectedCategory = category),
                        shape: const StadiumBorder(),
                        selectedColor: AppColors.blue,
                        backgroundColor: AppColors.card,
                        side: BorderSide(
                          color: _selectedCategory == category
                              ? AppColors.blue
                              : AppColors.border,
                        ),
                        labelStyle: TextStyle(
                          color: _selectedCategory == category
                              ? Colors.white
                              : AppColors.navy,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                        showCheckmark: false,
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),

              if (_isLoading && _items.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 36),
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.blue),
                  ),
                )
              else if (filtered.isEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
                  decoration: appCardDecoration(),
                  child: const Column(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: AppColors.blueSoft,
                        child: Icon(
                          Icons.notifications_none_rounded,
                          color: AppColors.blue,
                          size: 28,
                        ),
                      ),
                      SizedBox(height: 12),
                      Text(
                        'No notifications yet',
                        style: TextStyle(
                          color: AppColors.navy,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Upcoming reminders, missed doses, and family alerts will appear here.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.grey, fontSize: 13),
                      ),
                    ],
                  ),
                )
              else
                for (final item in filtered) ...[
                  _NotificationTile(
                    item: item,
                    timeLabel: _relativeTime(item.createdAt),
                    onTap: () => _onTapNotification(
                      item,
                      _items.indexWhere((e) => e.id == item.id),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final AppNotificationItem item;
  final String timeLabel;
  final VoidCallback onTap;

  const _NotificationTile({
    required this.item,
    required this.timeLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    late final IconData icon;
    late final Color fg;
    late final Color bg;

    switch (item.category) {
      case 'Missed':
        icon = Icons.warning_amber_rounded;
        fg = AppColors.error;
        bg = AppColors.errorSoft;
        break;
      case 'Family':
        icon = Icons.groups_rounded;
        fg = AppColors.blue;
        bg = AppColors.blueSoft;
        break;
      case 'Upcoming':
        icon = Icons.schedule_rounded;
        fg = AppColors.blue;
        bg = AppColors.blueSoft;
        break;
      default:
        icon = Icons.medication_rounded;
        fg = AppColors.blue;
        bg = AppColors.blueSoft;
    }

    return Container(
      decoration: appCardDecoration(
        borderColor: item.isRead
            ? AppColors.border
            : AppColors.blue.withValues(alpha: 0.35),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: fg, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    item.title,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: AppColors.navy,
                                      fontSize: 14.5,
                                      fontWeight: item.isRead
                                          ? FontWeight.w600
                                          : FontWeight.w700,
                                    ),
                                  ),
                                ),
                                if (!item.isRead)
                                  Container(
                                    width: 7,
                                    height: 7,
                                    margin: const EdgeInsets.only(left: 6),
                                    decoration: const BoxDecoration(
                                      color: AppColors.blue,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            timeLabel,
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.body,
                        style: const TextStyle(
                          color: AppColors.grey,
                          fontSize: 12.5,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          item.category,
                          style: TextStyle(
                            color: fg,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetSwitch extends StatelessWidget {
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SheetSwitch({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: AppColors.navy,
                fontSize: 14.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: Colors.white,
            activeTrackColor: AppColors.blue,
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: const Color(0xFFCBD5E1),
            trackOutlineColor:
                const WidgetStatePropertyAll(Colors.transparent),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MiniStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          label,
          style: const TextStyle(
            color: AppColors.grey,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
