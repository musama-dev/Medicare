import 'dart:async';
import 'package:flutter/material.dart';
import '../models/medicine_models.dart';
import '../routes/app_routes.dart';
import '../services/firestore_service.dart';
import '../services/notification_service.dart';
import '../services/onesignal_service.dart';
import '../widgets/app_navigation_drawer.dart';
import 'add_medicine_screen.dart';
import 'app_widgets.dart';
import 'medicine_details_screen.dart';
import 'notification_settings_screen.dart';

class MedicineRemindersScreen extends StatefulWidget {
  static final List<MedicineReminder> reminders = [];

  static Future<void> saveReminderToFirestore(MedicineReminder item) async {
    try {
      await FirestoreService.instance.saveMedicine(item);
    } catch (e) {
      debugPrint('Error saving medicine to Firestore: $e');
    }
  }

  final FamilyMember? filterMember;

  const MedicineRemindersScreen({super.key, this.filterMember});

  @override
  State<MedicineRemindersScreen> createState() =>
      _MedicineRemindersScreenState();
}

class _MedicineRemindersScreenState extends State<MedicineRemindersScreen> {
  static const _filters = ['All', 'Upcoming', 'Taken', 'Shared'];

  final Map<String, Timer> _timers = {};
  final TextEditingController _searchCtrl = TextEditingController();
  String _selectedFilter = 'All';
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadFromFirestore();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    super.dispose();
  }

  Future<void> _loadFromFirestore() async {
    setState(() => _isLoading = true);
    try {
      final list = await FirestoreService.instance.getMedicines();
      if (!mounted) return;
      setState(() {
        MedicineRemindersScreen.reminders
          ..clear()
          ..addAll(list);
      });
      for (final item in list) {
        _scheduleReminder(item);
      }
    } catch (e) {
      debugPrint('Error loading medicines from Firestore: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _scheduleReminder(MedicineReminder item) {
    _timers.removeWhere((key, timer) {
      if (key.startsWith('${item.id}_')) {
        timer.cancel();
        return true;
      }
      return false;
    });

    final prefs = NotificationSettingsScreen.preferences;
    if (!prefs.medicine) return;

    final times =
        item.reminderTimes.isNotEmpty ? item.reminderTimes : [item.time];
    final leadMinutes = prefs.leadTimeMinutes;
    final now = DateTime.now();

    for (var i = 0; i < times.length; i++) {
      final parsed = MedicineReminder.parseTimeString(times[i]);
      var target = DateTime(
        now.year,
        now.month,
        now.day,
        parsed.hour,
        parsed.minute,
      ).subtract(Duration(minutes: leadMinutes));
      if (!target.isAfter(now)) {
        target = target.add(const Duration(days: 1));
      }

      _timers['${item.id}_$i'] = Timer(target.difference(now), () {
        if (!mounted || !NotificationSettingsScreen.preferences.medicine) {
          return;
        }
        NotificationSettingsScreen.showInAppNotification(
          context,
          message: 'Time to take ${item.name} (${item.dosage})',
        );

        // Trigger OneSignal Push Notification & Caretaker Email Alert
        OneSignalService().triggerMedicineTimeAlerts(item: item);
      });

      final notifId = ('${item.id}_$i').hashCode.abs() % 100000;
      NotificationService().scheduleNotification(
        id: notifId,
        title: 'MediCare Reminder',
        body: 'Time to take ${item.name} (${item.dosage}) • ${times[i]}',
        scheduledDate: target,
      );
    }
  }

  Future<void> _addOrEdit({MedicineReminder? existing, int? index}) async {
    final saved = await Navigator.push<MedicineReminder>(
      context,
      MaterialPageRoute(
        builder: (_) => AddMedicineScreen(
          existing: existing,
          initialMember: existing == null ? widget.filterMember : null,
        ),
      ),
    );
    if (saved == null) return;

    await MedicineRemindersScreen.saveReminderToFirestore(saved);
    if (!mounted) return;

    setState(() {
      if (index != null) {
        MedicineRemindersScreen.reminders[index] = saved;
      } else {
        MedicineRemindersScreen.reminders.add(saved);
      }
    });
    _scheduleReminder(saved);
    showAppSnack(
      context,
      message: index != null
          ? '${saved.name} updated'
          : '${saved.name} scheduled (${saved.doses.length} doses)',
    );
  }

  Future<void> _toggleTaken(MedicineReminder current) async {
    final index =
        MedicineRemindersScreen.reminders.indexWhere((m) => m.id == current.id);
    if (index == -1) return;

    final nextTaken = current.status != 'Taken';
    final updated = current.copyWith(status: nextTaken ? 'Taken' : 'Upcoming');

    setState(() => MedicineRemindersScreen.reminders[index] = updated);
    await MedicineRemindersScreen.saveReminderToFirestore(updated);

    if (nextTaken) {
      await FirestoreService.instance.logMedicineHistory(
        medicine: updated,
        status: 'Taken',
      );
    }
    if (!mounted) return;
    showAppSnack(
      context,
      message: nextTaken
          ? '${updated.name} marked as taken'
          : '${updated.name} marked as upcoming',
      iconColor: nextTaken ? AppColors.green : AppColors.blue,
    );
  }

  Future<void> _deleteReminder(MedicineReminder removed) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Delete Medicine',
          style: TextStyle(color: AppColors.navy, fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Remove ${removed.name} from your medicines?',
          style: const TextStyle(color: AppColors.grey, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel', style: TextStyle(color: AppColors.grey)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    _timers.remove(removed.id)?.cancel();
    await FirestoreService.instance.deleteMedicine(removed.id);
    if (!mounted) return;
    setState(() {
      MedicineRemindersScreen.reminders.removeWhere((m) => m.id == removed.id);
    });
    showAppSnack(
      context,
      message: '${removed.name} removed',
      icon: Icons.delete_outline_rounded,
      iconColor: AppColors.error,
    );
  }

  List<MedicineReminder> get _filteredItems {
    final q = _searchCtrl.text.trim().toLowerCase();
    return MedicineRemindersScreen.reminders.where((item) {
      if (widget.filterMember != null &&
          item.familyMemberId != widget.filterMember!.id) {
        return false;
      }
      final matchesSearch = q.isEmpty ||
          item.name.toLowerCase().contains(q) ||
          item.dosage.toLowerCase().contains(q);
      if (!matchesSearch) return false;
      if (_selectedFilter == 'Taken') return item.status == 'Taken';
      if (_selectedFilter == 'Upcoming') return item.status != 'Taken';
      if (_selectedFilter == 'Shared') return item.familyMemberName != null;
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredItems;

    return Scaffold(
      backgroundColor: AppColors.bg,
      drawer: const AppNavigationDrawer(currentRoute: Routes.MEDICINES),
      appBar: appBar(
        context,
        widget.filterMember != null
            ? "${widget.filterMember!.name}'s Medicines"
            : 'My Medicines',
        showBack: widget.filterMember != null,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => _addOrEdit(),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(
                    color: AppColors.blueSoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.add_rounded,
                    color: AppColors.blue,
                    size: 20,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.blue,
          onRefresh: _loadFromFirestore,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: appInputDecoration(
                  'Search medicines or dosage...',
                  Icons.search_rounded,
                  suffix: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(
                            Icons.close_rounded,
                            color: AppColors.grey,
                            size: 18,
                          ),
                          onPressed: () => setState(() => _searchCtrl.clear()),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final filter in _filters) ...[
                      ChoiceChip(
                        label: Text(filter),
                        selected: _selectedFilter == filter,
                        onSelected: (_) =>
                            setState(() => _selectedFilter = filter),
                        selectedColor: AppColors.blue,
                        backgroundColor: AppColors.card,
                        side: BorderSide(
                          color: _selectedFilter == filter
                              ? AppColors.blue
                              : AppColors.border,
                        ),
                        labelStyle: TextStyle(
                          color: _selectedFilter == filter
                              ? Colors.white
                              : AppColors.navy,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                        showCheckmark: false,
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (_isLoading && items.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.blue),
                  ),
                )
              else if (items.isEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
                  decoration: appCardDecoration(),
                  child: Column(
                    children: [
                      const CircleAvatar(
                        radius: 28,
                        backgroundColor: AppColors.blueSoft,
                        child: Icon(
                          Icons.medication_outlined,
                          color: AppColors.blue,
                          size: 28,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'No medicines found',
                        style: TextStyle(
                          color: AppColors.navy,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Add a prescription to configure Daily, Weekly, or Custom reminders.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.grey, fontSize: 13),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: () => _addOrEdit(),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Add Medicine'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.blue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                for (final item in items) ...[
                  _MedicineCard(
                    item: item,
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => MedicineDetailsScreen(medicine: item),
                        ),
                      );
                      _loadFromFirestore();
                    },
                    onToggleTaken: () => _toggleTaken(item),
                    onEdit: () {
                      final idx = MedicineRemindersScreen.reminders
                          .indexWhere((m) => m.id == item.id);
                      _addOrEdit(existing: item, index: idx == -1 ? null : idx);
                    },
                    onDelete: () => _deleteReminder(item),
                  ),
                  const SizedBox(height: 12),
                ],
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addOrEdit(),
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: const StadiumBorder(),
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Add Medicine',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      bottomNavigationBar: appBottomNav(context, 1),
    );
  }
}

class _MedicineCard extends StatelessWidget {
  final MedicineReminder item;
  final VoidCallback onTap;
  final VoidCallback onToggleTaken;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _MedicineCard({
    required this.item,
    required this.onTap,
    required this.onToggleTaken,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isTaken = item.status == 'Taken';

    return Container(
      decoration: appCardDecoration(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 14, 6, 14),
            child: Row(
              children: [
                IconButton(
                  onPressed: onToggleTaken,
                  tooltip: isTaken ? 'Mark as upcoming' : 'Mark as taken',
                  icon: Icon(
                    isTaken
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: isTaken ? AppColors.green : AppColors.muted,
                    size: 25,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            item.name,
                            style: TextStyle(
                              color: isTaken ? AppColors.grey : AppColors.navy,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              decoration: isTaken
                                  ? TextDecoration.lineThrough
                                  : TextDecoration.none,
                              decorationColor: AppColors.grey,
                              decorationThickness: 2,
                            ),
                          ),
                          StatusPill(status: item.status),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${item.dosage} • ${item.dosesPerDay}x ${item.frequency} • Next: ${item.time}',
                        style: const TextStyle(
                          color: AppColors.grey,
                          fontSize: 12.5,
                        ),
                      ),
                      if (item.familyMemberName != null) ...[
                        const SizedBox(height: 7),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.blueSoft,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.groups_outlined,
                                size: 13,
                                color: AppColors.blue,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Shared with ${item.familyMemberName}',
                                style: const TextStyle(
                                  color: AppColors.blue,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(
                    Icons.more_vert_rounded,
                    color: AppColors.grey,
                  ),
                  color: AppColors.card,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  onSelected: (value) {
                    if (value == 'details') onTap();
                    if (value == 'toggle') onToggleTaken();
                    if (value == 'edit') onEdit();
                    if (value == 'delete') onDelete();
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'details',
                      child: Text('Schedule & Details'),
                    ),
                    PopupMenuItem(
                      value: 'toggle',
                      child: Text(
                        isTaken ? 'Mark as Upcoming' : 'Mark as Taken',
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'edit',
                      child: Text('Edit Schedule'),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text(
                        'Delete',
                        style: TextStyle(color: AppColors.error),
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
