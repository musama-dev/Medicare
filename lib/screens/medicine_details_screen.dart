import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/auth_controller.dart';
import '../models/medicine_models.dart';
import '../services/firestore_service.dart';
import '../services/notification_service.dart';
import 'add_medicine_screen.dart';
import 'app_widgets.dart';

class MedicineDetailsScreen extends StatefulWidget {
  final MedicineReminder? medicine;

  const MedicineDetailsScreen({super.key, this.medicine});

  @override
  State<MedicineDetailsScreen> createState() => _MedicineDetailsScreenState();
}

class _MedicineDetailsScreenState extends State<MedicineDetailsScreen> {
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

  late MedicineReminder _medicine;
  bool _isUpdating = false;

  @override
  void initState() {
    super.initState();
    _medicine = widget.medicine ?? (Get.arguments as MedicineReminder);
  }

  String _relativeDateLabel(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(d.year, d.month, d.day);
    final diff = target.difference(today).inDays;
    if (diff == 0) return 'Today';
    if (diff == -1) return 'Yesterday';
    if (diff == 1) return 'Tomorrow';
    return '${_weekdays[d.weekday - 1]}, ${_months[d.month - 1]} ${d.day}';
  }

  String _shortDate(DateTime d) => '${_months[d.month - 1]} ${d.day}, ${d.year}';

  Future<void> _setDoseStatus(ScheduledDose dose, String nextStatus) async {
    if (_isUpdating) return;
    setState(() => _isUpdating = true);

    final updatedDoses = _medicine.doses
        .map((d) => d.id == dose.id ? d.copyWith(status: nextStatus) : d)
        .toList();
    final allTaken =
        updatedDoses.isNotEmpty && updatedDoses.every((d) => d.status == 'Taken');
    final anyMissed = updatedDoses.any((d) => d.status == 'Missed');
    final nextMedStatus =
        allTaken ? 'Taken' : (anyMissed ? 'Missed' : 'Upcoming');

    try {
      await FirestoreService.instance.updateDoseStatus(
        medicine: _medicine,
        doseId: dose.id,
        nextStatus: nextStatus,
      );
      if (!mounted) return;
      setState(() {
        _medicine = _medicine.copyWith(
          status: nextMedStatus,
          doses: updatedDoses,
        );
      });
      showAppSnack(
        context,
        message: 'Dose at ${dose.time} marked as $nextStatus',
        iconColor: nextStatus == 'Taken'
            ? AppColors.green
            : (nextStatus == 'Missed' ? AppColors.error : AppColors.blue),
      );
    } catch (e) {
      if (mounted) {
        showAppSnack(
          context,
          message: 'Failed to update dose status',
          backgroundColor: AppColors.error,
          icon: Icons.error_outline_rounded,
          iconColor: Colors.white,
        );
      }
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  Future<void> _editSchedule() async {
    final edited = await Navigator.push<MedicineReminder>(
      context,
      MaterialPageRoute(builder: (_) => AddMedicineScreen(existing: _medicine)),
    );
    if (edited == null) return;
    await FirestoreService.instance.saveMedicine(edited);
    await NotificationService().scheduleMedicineAlarms(edited);
    if (!mounted) return;
    setState(() => _medicine = edited);
    showAppSnack(context, message: '${edited.name} schedule updated');
  }

  Future<void> _deleteMedicine() async {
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
          'Remove ${_medicine.name} and all scheduled reminders?',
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
    await FirestoreService.instance.deleteMedicine(_medicine.id);
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final doses = _medicine.doses;
    final takenCount = doses.where((d) => d.status == 'Taken').length;
    final missedCount = doses.where((d) => d.status == 'Missed').length;
    final upcomingCount = doses.where((d) => d.status == 'Upcoming').length;
    final progress = doses.isEmpty ? 0.0 : takenCount / doses.length;

    final userName = Get.isRegistered<AuthController>()
        ? (Get.find<AuthController>().user.value?.fullName.trim() ?? '')
        : '';
    final assignedLabel = _medicine.familyMemberName ??
        (userName.isNotEmpty ? '$userName (Myself)' : 'Myself (Personal)');

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: appBar(
        context,
        'Schedule & Details',
        actions: [
          IconButton(
            onPressed: _editSchedule,
            tooltip: 'Edit Schedule',
            icon: const Icon(Icons.edit_outlined, color: AppColors.navy),
          ),
          IconButton(
            onPressed: _deleteMedicine,
            tooltip: 'Delete Medicine',
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: AppColors.error,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            // Card 1: Medicine Header & Metadata
            Container(
              padding: const EdgeInsets.all(16),
              decoration: appCardDecoration(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.blueSoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.medication_rounded,
                          color: AppColors.blue,
                          size: 25,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _medicine.name,
                              style: TextStyle(
                                color: _medicine.status == 'Taken'
                                    ? AppColors.grey
                                    : AppColors.navy,
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                decoration: _medicine.status == 'Taken'
                                    ? TextDecoration.lineThrough
                                    : TextDecoration.none,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${_medicine.dosage} • ${_medicine.type}',
                              style: const TextStyle(
                                color: AppColors.grey,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      StatusPill(status: _medicine.status),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Divider(height: 1, color: AppColors.border),
                  const SizedBox(height: 12),
                  _InfoRow(
                    label: 'Schedule Mode',
                    value:
                        '${_medicine.frequency} (${_medicine.dosesPerDay} ${_medicine.dosesPerDay == 1 ? 'dose' : 'doses'})',
                  ),
                  const SizedBox(height: 9),
                  _InfoRow(
                    label: 'Duration',
                    value:
                        '${_shortDate(_medicine.startDate)} – ${_shortDate(_medicine.endDate)}',
                  ),
                  if (_medicine.instructions != null &&
                      _medicine.instructions!.trim().isNotEmpty) ...[
                    const SizedBox(height: 9),
                    _InfoRow(
                      label: 'Instructions',
                      value: _medicine.instructions!.trim(),
                    ),
                  ],
                  const SizedBox(height: 9),
                  _InfoRow(
                    label: 'Assigned To',
                    value: assignedLabel,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Card 2: Course Adherence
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
                        'Course Adherence',
                        style: TextStyle(
                          color: AppColors.navy,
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
                          color: AppColors.greenSoft,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${(progress * 100).round()}%',
                          style: const TextStyle(
                            color: AppColors.green,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: progress,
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
                      _StatChip(
                        label: 'Taken',
                        count: takenCount,
                        color: AppColors.green,
                        bgColor: AppColors.greenSoft,
                      ),
                      const SizedBox(width: 8),
                      _StatChip(
                        label: 'Upcoming',
                        count: upcomingCount,
                        color: AppColors.blue,
                        bgColor: AppColors.blueSoft,
                      ),
                      const SizedBox(width: 8),
                      _StatChip(
                        label: 'Missed',
                        count: missedCount,
                        color: AppColors.error,
                        bgColor: AppColors.errorSoft,
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // Section: Schedule Timeline
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Schedule Timeline',
                  style: TextStyle(
                    color: AppColors.navy,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${doses.length} dose entries',
                  style: const TextStyle(color: AppColors.grey, fontSize: 12.5),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (doses.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: appCardDecoration(),
                child: const Center(
                  child: Text(
                    'No individual doses generated. Tap Edit to configure schedule.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.grey, fontSize: 13.5),
                  ),
                ),
              )
            else
              for (var i = 0; i < doses.length; i++) ...[
                _DoseTimelineCard(
                  dose: doses[i],
                  dateText: _relativeDateLabel(doses[i].date),
                  medicineName: _medicine.name,
                  isLast: i == doses.length - 1,
                  onMarkTaken: () => _setDoseStatus(doses[i], 'Taken'),
                  onMarkMissed: () => _setDoseStatus(doses[i], 'Missed'),
                  onResetUpcoming: () => _setDoseStatus(doses[i], 'Upcoming'),
                ),
              ],
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(color: AppColors.grey, fontSize: 13),
        ),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              color: AppColors.navy,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final Color bgColor;

  const _StatChip({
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

class _DoseTimelineCard extends StatelessWidget {
  final ScheduledDose dose;
  final String dateText;
  final String medicineName;
  final bool isLast;
  final VoidCallback onMarkTaken;
  final VoidCallback onMarkMissed;
  final VoidCallback onResetUpcoming;

  const _DoseTimelineCard({
    required this.dose,
    required this.dateText,
    required this.medicineName,
    required this.isLast,
    required this.onMarkTaken,
    required this.onMarkMissed,
    required this.onResetUpcoming,
  });

  @override
  Widget build(BuildContext context) {
    final isTaken = dose.status == 'Taken';
    final isMissed = dose.status == 'Missed';
    final isUpcoming = dose.status == 'Upcoming';
    final dotColor =
        isTaken ? AppColors.green : (isMissed ? AppColors.error : AppColors.blue);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  margin: const EdgeInsets.only(top: 20),
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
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
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              decoration: appCardDecoration(),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$medicineName • ${dose.dosage}',
                          style: TextStyle(
                            color: isTaken ? AppColors.grey : AppColors.navy,
                            fontSize: 14,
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
                          '$dateText • ${dose.time}',
                          style: const TextStyle(
                            color: AppColors.grey,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isUpcoming)
                    ElevatedButton(
                      onPressed: onMarkTaken,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.blue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: const StadiumBorder(),
                      ),
                      child: const Text(
                        'Mark Taken',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  else
                    StatusPill(status: dose.status),
                  PopupMenuButton<String>(
                    icon: const Icon(
                      Icons.more_vert_rounded,
                      color: AppColors.grey,
                      size: 18,
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    color: AppColors.card,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    onSelected: (v) {
                      if (v == 'taken') onMarkTaken();
                      if (v == 'missed') onMarkMissed();
                      if (v == 'upcoming') onResetUpcoming();
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'taken',
                        child: Text('Mark as Taken'),
                      ),
                      PopupMenuItem(
                        value: 'missed',
                        child: Text('Mark as Missed'),
                      ),
                      PopupMenuItem(
                        value: 'upcoming',
                        child: Text('Reset to Upcoming'),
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
