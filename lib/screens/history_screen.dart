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

  final List<MedicineHistory> _entries = [];
  String _selectedStatus = 'All';
  DateTime? _selectedDate;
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
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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

  Future<void> _pickFilterDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  List<MedicineHistory> get _filteredEntries {
    return _entries.where((entry) {
      if (_selectedStatus != 'All' && entry.status != _selectedStatus) {
        return false;
      }
      if (_selectedDate != null) {
        final d = _selectedDate!;
        if (entry.takenAt.year != d.year ||
            entry.takenAt.month != d.month ||
            entry.takenAt.day != d.day) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  String _formatDateTime(DateTime dt) {
    final now = DateTime.now();
    final isToday =
        dt.year == now.year && dt.month == now.month && dt.day == now.day;
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final h = hour12.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    final timePart = '$h:$m $period';
    if (isToday) return 'Today, $timePart';
    final d = dt.day.toString().padLeft(2, '0');
    final mo = dt.month.toString().padLeft(2, '0');
    return '$d/$mo/${dt.year} • $timePart';
  }

  String _formatShortDate(DateTime d) {
    final day = d.day.toString().padLeft(2, '0');
    final mo = d.month.toString().padLeft(2, '0');
    return '$day/$mo/${d.year}';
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
          IconButton(
            onPressed: _pickFilterDate,
            tooltip: 'Filter by Date',
            icon: Icon(
              Icons.calendar_month_outlined,
              color: _selectedDate != null ? AppColors.blue : AppColors.navy,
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
              Container(
                padding: const EdgeInsets.all(18),
                decoration: appCardDecoration(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Adherence Overview',
                              style: TextStyle(
                                color: AppColors.navy,
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Your logged medication consistency',
                              style: TextStyle(color: AppColors.grey, fontSize: 12.5),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.greenSoft,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${(adherence * 100).round()}% Rate',
                            style: const TextStyle(
                              color: AppColors.green,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: adherence,
                        minHeight: 8,
                        backgroundColor: AppColors.border,
                        valueColor: const AlwaysStoppedAnimation<Color>(AppColors.green),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        _MiniStat(label: 'Taken', count: takenCount, color: AppColors.green),
                        const SizedBox(width: 8),
                        _MiniStat(label: 'Missed', count: missedCount, color: AppColors.error),
                        const SizedBox(width: 8),
                        _MiniStat(label: 'Upcoming', count: upcomingCount, color: AppColors.warning),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final status in _statusFilters) ...[
                      ChoiceChip(
                        label: Text(status),
                        selected: _selectedStatus == status,
                        onSelected: (_) => setState(() => _selectedStatus = status),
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
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                        showCheckmark: false,
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (_selectedDate != null)
                      InputChip(
                        label: Text(_formatShortDate(_selectedDate!)),
                        onDeleted: () => setState(() => _selectedDate = null),
                        deleteIconColor: AppColors.blue,
                        backgroundColor: AppColors.blueSoft,
                        side: BorderSide(color: AppColors.blue.withValues(alpha: 0.3)),
                        labelStyle: const TextStyle(
                          color: AppColors.blue,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (_isLoading && _entries.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 34),
                  child: Center(child: CircularProgressIndicator(color: AppColors.blue)),
                )
              else if (filtered.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
                  decoration: appCardDecoration(),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: AppColors.blueSoft,
                        child: const Icon(Icons.history_rounded, color: AppColors.blue, size: 28),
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
                        'Mark a dose as taken in My Medicines or Schedule Details to view your timeline.',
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
                for (var i = 0; i < filtered.length; i++)
                  _TimelineHistoryCard(
                    entry: filtered[i],
                    formattedTime: _formatDateTime(filtered[i].takenAt),
                    isLast: i == filtered.length - 1,
                    onToggleTaken: () => _setStatus(
                      filtered[i],
                      filtered[i].status == 'Taken' ? 'Upcoming' : 'Taken',
                    ),
                    onSetStatus: (s) => _setStatus(filtered[i], s),
                    onDelete: () => _deleteEntry(filtered[i]),
                  ),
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

  const _MiniStat({required this.label, required this.count, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(color: color, fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                color: AppColors.grey,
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

class _TimelineHistoryCard extends StatelessWidget {
  final MedicineHistory entry;
  final String formattedTime;
  final bool isLast;
  final VoidCallback onToggleTaken;
  final ValueChanged<String> onSetStatus;
  final VoidCallback onDelete;

  const _TimelineHistoryCard({
    required this.entry,
    required this.formattedTime,
    required this.isLast,
    required this.onToggleTaken,
    required this.onSetStatus,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isTaken = entry.status == 'Taken';
    final isMissed = entry.status == 'Missed';
    final dotColor =
        isTaken ? AppColors.green : (isMissed ? AppColors.error : AppColors.warning);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 26,
            child: Column(
              children: [
                Container(
                  width: 14,
                  height: 14,
                  margin: const EdgeInsets.only(top: 18),
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: AppColors.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.fromLTRB(8, 13, 6, 13),
              decoration: appCardDecoration(),
              child: Row(
                children: [
                  IconButton(
                    onPressed: onToggleTaken,
                    tooltip: isTaken ? 'Mark as Upcoming' : 'Mark as Taken',
                    icon: Icon(
                      isTaken
                          ? Icons.check_circle_rounded
                          : (isMissed
                              ? Icons.cancel_rounded
                              : Icons.radio_button_unchecked_rounded),
                      color: dotColor,
                      size: 25,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.name,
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
                        const SizedBox(height: 3),
                        Text(
                          '${entry.dosage}${entry.scheduledTime.isNotEmpty ? ' • ${entry.scheduledTime}' : ''}',
                          style: const TextStyle(color: AppColors.grey, fontSize: 12.5),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            StatusPill(status: entry.status),
                            Text(
                              formattedTime,
                              style: const TextStyle(color: AppColors.muted, fontSize: 11.5),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert_rounded, color: AppColors.grey, size: 20),
                    color: AppColors.card,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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
                      PopupMenuItem(value: 'Upcoming', child: Text('Mark as Upcoming')),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('Delete', style: TextStyle(color: AppColors.error)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
