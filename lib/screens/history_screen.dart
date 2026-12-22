import 'package:flutter/material.dart';
import '../models/medicine_models.dart';
import '../routes/app_routes.dart';
import '../services/firestore_service.dart';
import '../widgets/app_navigation_drawer.dart';
import 'app_widgets.dart';
import 'medicine_reminders_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  static const _statusFilters = ['All', 'Taken', 'Missed', 'Upcoming'];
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

  final List<MedicineHistory> _entries = [];
  String _selectedStatus = 'All';
  DateTimeRange? _selectedRange;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    setState(() => _isLoading = true);
    try {
      final list = await FirestoreService.instance.getHistory();
      if (!mounted) return;
      setState(() {
        _entries
          ..clear()
          ..addAll(list);
      });
    } catch (e) {
      debugPrint('Error loading medicine history from Firestore: $e');
      if (mounted) {
        showAppSnack(
          context,
          message: 'Failed to load medicine history',
          backgroundColor: AppColors.error,
          icon: Icons.error_outline_rounded,
          iconColor: Colors.white,
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _setStatus(MedicineHistory entry, String nextStatus) async {
    final nextTaken = nextStatus == 'Taken';
    final updated = entry.copyWith(
      isTaken: nextTaken,
      status: nextStatus,
      takenAt: nextTaken ? DateTime.now() : entry.takenAt,
    );

    try {
      await FirestoreService.instance.saveHistoryEntry(updated);
      if (!mounted) return;
      setState(() {
        final idx = _entries.indexWhere((e) => e.id == entry.id);
        if (idx != -1) _entries[idx] = updated;
      });
      showAppSnack(
        context,
        message: '${entry.name} marked as $nextStatus',
        iconColor: nextTaken
            ? AppColors.green
            : (nextStatus == 'Missed' ? AppColors.error : AppColors.blue),
      );
    } catch (e) {
      if (mounted) {
        showAppSnack(
          context,
          message: 'Failed to update status',
          backgroundColor: AppColors.error,
          icon: Icons.error_outline_rounded,
          iconColor: Colors.white,
        );
      }
    }
  }

  Future<void> _deleteEntry(MedicineHistory entry) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Delete History Record',
          style: TextStyle(color: AppColors.navy, fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Remove ${entry.name} from medication history?',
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

    await FirestoreService.instance.deleteHistoryEntry(entry.id);
    if (!mounted) return;
    setState(() => _entries.removeWhere((e) => e.id == entry.id));
  }

  Future<void> _pickFilterRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: _selectedRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 6)),
            end: now,
          ),
      firstDate: DateTime(2024),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _selectedRange = picked);
    }
  }

  List<MedicineHistory> get _filteredEntries {
    return _entries.where((entry) {
      if (_selectedStatus != 'All' && entry.status != _selectedStatus) {
        return false;
      }
      if (_selectedRange != null) {
        final start = DateTime(
          _selectedRange!.start.year,
          _selectedRange!.start.month,
          _selectedRange!.start.day,
        );
        final end = DateTime(
          _selectedRange!.end.year,
          _selectedRange!.end.month,
          _selectedRange!.end.day,
          23,
          59,
          59,
        );
        if (entry.takenAt.isBefore(start) || entry.takenAt.isAfter(end)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  String _formatDateTime(MedicineHistory entry) {
    final dt = entry.takenAt;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(dt.year, dt.month, dt.day);
    final diff = today.difference(target).inDays;

    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final h = hour12.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    final timePart = '$h:$m $period';

    if (diff == 0) {
      return entry.status == 'Taken'
          ? 'Logged today at $timePart'
          : 'Today, ${_months[dt.month - 1]} ${dt.day}';
    }
    if (diff == 1) {
      return 'Yesterday, ${_months[dt.month - 1]} ${dt.day}';
    }
    return '${_months[dt.month - 1]} ${dt.day}, ${dt.year} • $timePart';
  }

  String _formatRangeChip(DateTimeRange r) {
    final s = '${_months[r.start.month - 1]} ${r.start.day}';
    final e = '${_months[r.end.month - 1]} ${r.end.day}';
    return '$s – $e';
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredEntries;
    final takenCount = _entries.where((e) => e.status == 'Taken').length;
    final missedCount = _entries.where((e) => e.status == 'Missed').length;
    final upcomingCount = _entries.where((e) => e.status == 'Upcoming').length;
    final adherence = _entries.isEmpty ? 0.0 : takenCount / _entries.length;

    return Scaffold(
      backgroundColor: AppColors.bg,
      drawer: const AppNavigationDrawer(currentRoute: Routes.HISTORY),
      appBar: appBar(
        context,
        'Medicine History',
        showBack: false,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: _pickFilterRange,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: _selectedRange != null
                        ? AppColors.blue
                        : AppColors.blueSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.calendar_month_outlined,
                    size: 18,
                    color:
                        _selectedRange != null ? Colors.white : AppColors.blue,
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
          onRefresh: _loadHistory,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              // Adherence Overview Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: appCardDecoration(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Adherence Overview',
                          style: TextStyle(
                            color: AppColors.navy,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.greenSoft,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${(adherence * 100).round()}% Rate',
                            style: const TextStyle(
                              color: AppColors.green,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: adherence,
                        minHeight: 8,
                        backgroundColor: AppColors.border,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AppColors.green,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        _MiniStat(
                          label: 'Taken',
                          count: takenCount,
                          color: AppColors.green,
                          bgColor: AppColors.greenSoft,
                        ),
                        const SizedBox(width: 8),
                        _MiniStat(
                          label: 'Missed',
                          count: missedCount,
                          color: AppColors.error,
                          bgColor: AppColors.errorSoft,
                        ),
                        const SizedBox(width: 8),
                        _MiniStat(
                          label: 'Upcoming',
                          count: upcomingCount,
                          color: AppColors.blue,
                          bgColor: AppColors.blueSoft,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Status Filter Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final status in _statusFilters) ...[
                      ChoiceChip(
                        label: Text(status),
                        selected: _selectedStatus == status,
                        onSelected: (_) =>
                            setState(() => _selectedStatus = status),
                        shape: const StadiumBorder(),
                        selectedColor: AppColors.blue,
                        backgroundColor: AppColors.card,
                        side: BorderSide(
                          color: _selectedStatus == status
                              ? AppColors.blue
                              : AppColors.border,
                        ),
                        labelStyle: TextStyle(
                          color: _selectedStatus == status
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

              if (_selectedRange != null) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: InputChip(
                    avatar: const Icon(
                      Icons.date_range_rounded,
                      size: 15,
                      color: AppColors.blue,
                    ),
                    label: Text(_formatRangeChip(_selectedRange!)),
                    onDeleted: () => setState(() => _selectedRange = null),
                    deleteIconColor: AppColors.blue,
                    backgroundColor: AppColors.blueSoft,
                    side: BorderSide(
                      color: AppColors.blue.withValues(alpha: 0.25),
                    ),
                    labelStyle: const TextStyle(
                      color: AppColors.blue,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 14),

              if (_isLoading && _entries.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 34),
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.blue),
                  ),
                )
              else if (filtered.isEmpty)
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
                          Icons.history_rounded,
                          color: AppColors.blue,
                          size: 28,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'No medication history yet',
                        style: TextStyle(
                          color: AppColors.navy,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Mark a dose as taken in My Medicines or Schedule Details to view your adherence log.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.grey, fontSize: 13),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const MedicineRemindersScreen(),
                            ),
                          );
                          _loadHistory();
                        },
                        icon: const Icon(Icons.medication_rounded, size: 18),
                        label: const Text('Go to My Medicines'),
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
                for (final entry in filtered) ...[
                  _HistoryCard(
                    entry: entry,
                    formattedTime: _formatDateTime(entry),
                    onToggleTaken: () => _setStatus(
                      entry,
                      entry.status == 'Taken' ? 'Upcoming' : 'Taken',
                    ),
                    onSetStatus: (s) => _setStatus(entry, s),
                    onDelete: () => _deleteEntry(entry),
                  ),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: appBottomNav(context, 2),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final Color bgColor;

  const _MiniStat({
    required this.label,
    required this.count,
    required this.color,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: bgColor.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                color: color,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                color: AppColors.navy,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  final MedicineHistory entry;
  final String formattedTime;
  final VoidCallback onToggleTaken;
  final ValueChanged<String> onSetStatus;
  final VoidCallback onDelete;

  const _HistoryCard({
    required this.entry,
    required this.formattedTime,
    required this.onToggleTaken,
    required this.onSetStatus,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isTaken = entry.status == 'Taken';
    final isMissed = entry.status == 'Missed';
    final fgColor =
        isTaken ? AppColors.green : (isMissed ? AppColors.error : AppColors.blue);
    final bgColor = isTaken
        ? AppColors.greenSoft
        : (isMissed ? AppColors.errorSoft : AppColors.blueSoft);
    final iconData = isTaken
        ? Icons.check_circle_rounded
        : (isMissed ? Icons.cancel_rounded : Icons.schedule_rounded);

    return Container(
      decoration: appCardDecoration(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 13, 6, 13),
        child: Row(
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: onToggleTaken,
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: bgColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(iconData, color: fgColor, size: 20),
              ),
            ),
            const SizedBox(width: 12),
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
                        entry.name,
                        style: const TextStyle(
                          color: AppColors.navy,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      StatusPill(status: entry.status),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${entry.dosage} ${entry.type}${entry.scheduledTime.isNotEmpty ? ' • Scheduled ${entry.scheduledTime}' : ''}',
                    style: const TextStyle(
                      color: AppColors.grey,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formattedTime,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              icon: const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.grey,
                size: 22,
              ),
              color: AppColors.card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              onSelected: (v) {
                if (v == 'delete') {
                  onDelete();
                } else {
                  onSetStatus(v);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'Taken', child: Text('Mark as Taken')),
                PopupMenuItem(value: 'Missed', child: Text('Mark as Missed')),
                PopupMenuItem(
                  value: 'Upcoming',
                  child: Text('Mark as Upcoming'),
                ),
                PopupMenuItem(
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
    );
  }
}
