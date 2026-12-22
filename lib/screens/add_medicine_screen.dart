import 'package:flutter/material.dart';
import '../models/medicine_models.dart';
import '../services/firestore_service.dart';
import 'app_widgets.dart';

class AddMedicineScreen extends StatefulWidget {
  final MedicineReminder? existing;
  final FamilyMember? initialMember;

  const AddMedicineScreen({super.key, this.existing, this.initialMember});

  @override
  State<AddMedicineScreen> createState() => _AddMedicineScreenState();
}

class _AddMedicineScreenState extends State<AddMedicineScreen> {
  static const _types = [
    'Tablet',
    'Capsule',
    'Syrup',
    'Drops',
    'Injection',
    'Other',
  ];
  static const _modes = ['Daily', 'Weekly', 'Custom'];
  static const _dayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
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
  static const _defaultTimes = [
    '08:00 AM',
    '08:00 PM',
    '02:00 PM',
    '10:00 PM',
    '06:00 AM',
    '12:00 PM',
  ];

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _dosageController = TextEditingController();
  final _typeController = TextEditingController(text: 'Tablet');
  final _startController = TextEditingController();
  final _endController = TextEditingController();
  final _instructionsController = TextEditingController();

  DateTime _startDate = DateTime.now();
  DateTime _endDate = DateTime.now().add(const Duration(days: 6));
  String _mode = 'Daily';
  int _dosesPerDay = 2;
  List<String> _reminderTimes = ['08:00 AM', '08:00 PM'];
  List<int> _selectedWeekdays = [1, 2, 3, 4, 5, 6, 7];
  final Map<int, CustomDaySchedule> _customSchedules = {};

  List<FamilyMember> _familyMembers = [];
  String? _selectedMemberId;
  String? _selectedMemberName;
  bool _showAllPreview = false;

  @override
  void initState() {
    super.initState();
    final item = widget.existing;
    if (item != null) {
      _nameController.text = item.name;
      _dosageController.text = item.dosage;
      _typeController.text = item.type;
      _instructionsController.text = item.instructions ?? '';
      _startDate = item.startDate;
      _endDate = item.endDate;
      _mode = _modes.contains(item.frequency) ? item.frequency : 'Daily';
      _dosesPerDay = item.dosesPerDay.clamp(1, 6);
      _reminderTimes = item.reminderTimes.isNotEmpty
          ? List.of(item.reminderTimes)
          : [item.time];
      _selectedWeekdays = item.selectedWeekdays.isNotEmpty
          ? List.of(item.selectedWeekdays)
          : [1, 2, 3, 4, 5, 6, 7];
      _customSchedules.addAll(item.customDaySchedules);
      _selectedMemberId = item.familyMemberId;
      _selectedMemberName = item.familyMemberName;
    } else {
      _dosageController.text = '1 Tablet';
      _selectedMemberId = widget.initialMember?.id;
      _selectedMemberName = widget.initialMember?.name;
      _syncCustomDefaults();
    }
    _startController.text = _formatDate(_startDate);
    _endController.text = _formatDate(_endDate);
    _loadFamilyMembers();
  }

  Future<void> _loadFamilyMembers() async {
    try {
      final members = await FirestoreService.instance.getFamilyMembers();
      if (!mounted) return;
      setState(() => _familyMembers = members);
    } catch (_) {}
  }

  @override
  void dispose() {
    _nameController.dispose();
    _dosageController.dispose();
    _typeController.dispose();
    _startController.dispose();
    _endController.dispose();
    _instructionsController.dispose();
    super.dispose();
  }

  void _syncCustomDefaults() {
    for (final day in _selectedWeekdays) {
      _customSchedules.putIfAbsent(
        day,
        () => CustomDaySchedule(
          weekday: day,
          doses: 2,
          times: const ['08:00 AM', '08:00 PM'],
        ),
      );
    }
  }

  String _formatDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$m/$d/${date.year}';
  }

  String _shortPreviewDate(DateTime date) =>
      '${_dayLabels[date.weekday - 1]}, ${_months[date.month - 1]} ${date.day}';

  void _updateDosesPerDay(int next) {
    final clamped = next.clamp(1, 6);
    setState(() {
      _dosesPerDay = clamped;
      while (_reminderTimes.length < clamped) {
        _reminderTimes
            .add(_defaultTimes[_reminderTimes.length % _defaultTimes.length]);
      }
      if (_reminderTimes.length > clamped) {
        _reminderTimes = _reminderTimes.sublist(0, clamped);
      }
    });
  }

  Future<void> _pickDoseTime(int index) async {
    final initial = MedicineReminder.parseTimeString(_reminderTimes[index]);
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    setState(
      () => _reminderTimes[index] = MedicineReminder.formatTimeOfDay(picked),
    );
  }

  Future<void> _pickCustomDayTime(int weekday, int timeIndex) async {
    final schedule = _customSchedules[weekday];
    if (schedule == null) return;
    final initial = MedicineReminder.parseTimeString(schedule.times[timeIndex]);
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    final nextTimes = List<String>.from(schedule.times);
    nextTimes[timeIndex] = MedicineReminder.formatTimeOfDay(picked);
    setState(() {
      _customSchedules[weekday] = CustomDaySchedule(
        weekday: weekday,
        doses: schedule.doses,
        times: nextTimes,
      );
    });
  }

  void _updateCustomDayCount(int weekday, int nextCount) {
    final clamped = nextCount.clamp(1, 4);
    final current = _customSchedules[weekday] ??
        CustomDaySchedule(weekday: weekday, doses: 1, times: const ['08:00 AM']);
    final nextTimes = List<String>.from(current.times);
    while (nextTimes.length < clamped) {
      nextTimes.add(_defaultTimes[nextTimes.length % _defaultTimes.length]);
    }
    if (nextTimes.length > clamped) {
      nextTimes.removeRange(clamped, nextTimes.length);
    }
    setState(() {
      _customSchedules[weekday] = CustomDaySchedule(
        weekday: weekday,
        doses: clamped,
        times: nextTimes,
      );
    });
  }

  Future<void> _pickDate({required bool isStart}) async {
    final now = DateTime.now();
    final initial = isStart ? _startDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
        _startController.text = _formatDate(picked);
        if (_endDate.isBefore(_startDate)) {
          _endDate = _startDate.add(const Duration(days: 6));
          _endController.text = _formatDate(_endDate);
        }
      } else {
        _endDate = picked;
        _endController.text = _formatDate(picked);
      }
    });
  }

  List<ScheduledDose> get _previewDoses {
    final id = widget.existing?.id ?? 'preview';
    return MedicineReminder.generateSchedule(
      medicineId: id,
      startDate: _startDate,
      endDate: _endDate,
      frequency: _mode,
      dosage: _dosageController.text.trim().isEmpty
          ? '1 Tablet'
          : _dosageController.text.trim(),
      reminderTimes: _reminderTimes,
      selectedWeekdays: _mode == 'Daily'
          ? const [1, 2, 3, 4, 5, 6, 7]
          : _selectedWeekdays,
      customDaySchedules: _customSchedules,
      maxEntries: 120,
    );
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    if (_mode != 'Daily' && _selectedWeekdays.isEmpty) {
      showAppSnack(
        context,
        message: 'Please select at least one weekday',
        backgroundColor: AppColors.warning,
        icon: Icons.warning_amber_rounded,
        iconColor: Colors.white,
      );
      return;
    }

    final id =
        widget.existing?.id ?? DateTime.now().microsecondsSinceEpoch.toString();
    final primaryTime = _mode == 'Custom' && _selectedWeekdays.isNotEmpty
        ? (_customSchedules[_selectedWeekdays.first]?.times.firstOrNull ??
            '08:00 AM')
        : (_reminderTimes.firstOrNull ?? '08:00 AM');
    final generated = MedicineReminder.generateSchedule(
      medicineId: id,
      startDate: _startDate,
      endDate: _endDate,
      frequency: _mode,
      dosage: _dosageController.text.trim(),
      reminderTimes: _reminderTimes,
      selectedWeekdays:
          _mode == 'Daily' ? const [1, 2, 3, 4, 5, 6, 7] : _selectedWeekdays,
      customDaySchedules: _customSchedules,
      maxEntries: 120,
    );
    final instructions = _instructionsController.text.trim();
    final effectiveReminderTimes = _mode == 'Custom'
        ? {
            for (final d in _selectedWeekdays)
              ...(_customSchedules[d]?.times ?? const <String>[]),
          }.toList()
        : _reminderTimes;

    Navigator.pop(
      context,
      MedicineReminder(
        id: id,
        name: _nameController.text.trim(),
        dosage: _dosageController.text.trim(),
        type: _typeController.text,
        time: primaryTime,
        timeOfDay: MedicineReminder.parseTimeString(primaryTime),
        startDate: _startDate,
        endDate: _endDate,
        frequency: _mode,
        status: widget.existing?.status ?? 'Upcoming',
        dosesPerDay: _mode == 'Custom'
            ? (_customSchedules[_selectedWeekdays.firstOrNull ?? 1]?.doses ?? 1)
            : _dosesPerDay,
        reminderTimes: effectiveReminderTimes.isEmpty
            ? _reminderTimes
            : effectiveReminderTimes,
        selectedWeekdays:
            _mode == 'Daily' ? const [1, 2, 3, 4, 5, 6, 7] : _selectedWeekdays,
        customDaySchedules: _customSchedules,
        familyMemberId: _selectedMemberId,
        familyMemberName: _selectedMemberName,
        instructions: instructions.isEmpty ? null : instructions,
        doses: generated,
      ),
    );
  }

  InputDecoration _compactInput(String hint, {Widget? suffix}) {
    const border = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: AppColors.border),
    );
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: AppColors.muted, fontSize: 14),
      suffixIcon: suffix,
      filled: true,
      fillColor: AppColors.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: border,
      enabledBorder: border,
      focusedBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: AppColors.blue, width: 1.5),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: AppColors.error, width: 1.2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    final preview = _previewDoses;
    final shownPreview = _showAllPreview ? preview : preview.take(3).toList();
    final medNamePreview = _nameController.text.trim().isEmpty
        ? 'Medicine'
        : _nameController.text.trim();

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: appBar(context, isEdit ? 'Edit Medicine' : 'Add Medicine'),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Card 1: Medication Details
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: appCardDecoration(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Medication Details',
                        style: TextStyle(
                          color: AppColors.navy,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 14),
                      LabeledFormField(
                        label: 'Medicine Name',
                        child: TextFormField(
                          controller: _nameController,
                          onChanged: (_) => setState(() {}),
                          style: const TextStyle(
                            color: AppColors.navy,
                            fontSize: 14.5,
                          ),
                          decoration: _compactInput('e.g. Metformin'),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'Please enter medicine name'
                              : null,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: LabeledFormField(
                              label: 'Dosage',
                              child: TextFormField(
                                controller: _dosageController,
                                onChanged: (_) => setState(() {}),
                                style: const TextStyle(
                                  color: AppColors.navy,
                                  fontSize: 14.5,
                                ),
                                decoration: _compactInput('e.g. 500mg'),
                                validator: (v) => v == null || v.trim().isEmpty
                                    ? 'Required'
                                    : null,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: LabeledFormField(
                              label: 'Type',
                              child: DropdownPickerField(
                                controller: _typeController,
                                hint: 'Type',
                                icon: Icons.category_outlined,
                                options: _types,
                                validator: (v) => v == null || v.isEmpty
                                    ? 'Required'
                                    : null,
                                onChanged: () => setState(() {}),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: LabeledFormField(
                              label: 'Start Date',
                              child: TextFormField(
                                controller: _startController,
                                readOnly: true,
                                canRequestFocus: false,
                                onTap: () => _pickDate(isStart: true),
                                style: const TextStyle(
                                  color: AppColors.navy,
                                  fontSize: 13.5,
                                ),
                                decoration: _compactInput(
                                  'MM/DD/YYYY',
                                  suffix: const Icon(
                                    Icons.calendar_today_outlined,
                                    color: AppColors.grey,
                                    size: 18,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: LabeledFormField(
                              label: 'End Date',
                              child: TextFormField(
                                controller: _endController,
                                readOnly: true,
                                canRequestFocus: false,
                                onTap: () => _pickDate(isStart: false),
                                style: const TextStyle(
                                  color: AppColors.navy,
                                  fontSize: 13.5,
                                ),
                                decoration: _compactInput(
                                  'MM/DD/YYYY',
                                  suffix: const Icon(
                                    Icons.calendar_today_outlined,
                                    color: AppColors.grey,
                                    size: 18,
                                  ),
                                ),
                                validator: (_) {
                                  if (_endDate.isBefore(_startDate)) {
                                    return 'Invalid date';
                                  }
                                  return null;
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Quick Duration',
                        style: TextStyle(
                          color: AppColors.grey,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final preset in const [
                            ('3 Days', 3),
                            ('1 Week', 7),
                            ('2 Weeks', 14),
                            ('1 Month', 30),
                          ])
                            Builder(
                              builder: (_) {
                                final activeDays =
                                    _endDate.difference(_startDate).inDays + 1;
                                final selected = activeDays == preset.$2;
                                return ChoiceChip(
                                  label: Text(preset.$1),
                                  selected: selected,
                                  onSelected: (_) {
                                    setState(() {
                                      _endDate = _startDate.add(
                                        Duration(days: preset.$2 - 1),
                                      );
                                      _endController.text =
                                          _formatDate(_endDate);
                                    });
                                  },
                                  shape: const StadiumBorder(),
                                  selectedColor: AppColors.blue,
                                  backgroundColor: AppColors.bg,
                                  side: BorderSide(
                                    color: selected
                                        ? AppColors.blue
                                        : AppColors.border,
                                  ),
                                  labelStyle: TextStyle(
                                    color: selected
                                        ? Colors.white
                                        : AppColors.navy,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  showCheckmark: false,
                                );
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      LabeledFormField(
                        label: 'Instructions (Optional)',
                        child: TextFormField(
                          controller: _instructionsController,
                          style: const TextStyle(
                            color: AppColors.navy,
                            fontSize: 14,
                          ),
                          decoration: _compactInput('e.g. Take with food'),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // Card 2: Assign to Family Member
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: appCardDecoration(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Assign to Family Member',
                        style: TextStyle(
                          color: AppColors.navy,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ChoiceChip(
                            label: const Text('Myself'),
                            selected: _selectedMemberId == null,
                            onSelected: (_) => setState(() {
                              _selectedMemberId = null;
                              _selectedMemberName = null;
                            }),
                            shape: const StadiumBorder(),
                            selectedColor: AppColors.blue,
                            backgroundColor: AppColors.card,
                            side: BorderSide(
                              color: _selectedMemberId == null
                                  ? AppColors.blue
                                  : AppColors.border,
                            ),
                            labelStyle: TextStyle(
                              color: _selectedMemberId == null
                                  ? Colors.white
                                  : AppColors.navy,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                            showCheckmark: false,
                          ),
                          for (final member in _familyMembers)
                            ChoiceChip(
                              label: Text(member.name),
                              selected: _selectedMemberId == member.id,
                              onSelected: (_) => setState(() {
                                _selectedMemberId = member.id;
                                _selectedMemberName = member.name;
                              }),
                              shape: const StadiumBorder(),
                              selectedColor: AppColors.blue,
                              backgroundColor: AppColors.card,
                              side: BorderSide(
                                color: _selectedMemberId == member.id
                                    ? AppColors.blue
                                    : AppColors.border,
                              ),
                              labelStyle: TextStyle(
                                color: _selectedMemberId == member.id
                                    ? Colors.white
                                    : AppColors.navy,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                              showCheckmark: false,
                            ),
                        ],
                      ),
                      if (_familyMembers.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Text(
                            'Add family members in the Family tab to assign reminders to them.',
                            style: TextStyle(
                              color: AppColors.grey,
                              fontSize: 12,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // Card 3: Scheduling Mode
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: appCardDecoration(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Scheduling Mode',
                        style: TextStyle(
                          color: AppColors.navy,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppColors.bg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            for (final mode in _modes)
                              Expanded(
                                child: GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _mode = mode;
                                      if (mode == 'Custom') {
                                        _syncCustomDefaults();
                                      }
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 9,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _mode == mode
                                          ? AppColors.blue
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      mode,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: _mode == mode
                                            ? Colors.white
                                            : AppColors.grey,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Days of Week',
                        style: TextStyle(
                          color: AppColors.grey,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildWeekdaySelector(),
                      const SizedBox(height: 14),
                      if (_mode == 'Daily' || _mode == 'Weekly') ...[
                        const Text(
                          'Quick Dose Presets',
                          style: TextStyle(
                            color: AppColors.grey,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            for (final preset in const [
                              ('1x Morning', ['08:00 AM']),
                              ('2x (M / N)', ['08:00 AM', '08:00 PM']),
                              (
                                '3x (M / A / N)',
                                ['08:00 AM', '02:00 PM', '08:00 PM']
                              ),
                              (
                                '4x (Every 6h)',
                                ['06:00 AM', '12:00 PM', '06:00 PM', '10:00 PM']
                              ),
                            ])
                              ChoiceChip(
                                label: Text(preset.$1),
                                selected: _dosesPerDay == preset.$2.length,
                                onSelected: (_) {
                                  setState(() {
                                    _dosesPerDay = preset.$2.length;
                                    _reminderTimes = List<String>.from(preset.$2);
                                  });
                                },
                                shape: const StadiumBorder(),
                                selectedColor: AppColors.blueSoft,
                                backgroundColor: AppColors.bg,
                                side: BorderSide(
                                  color: _dosesPerDay == preset.$2.length
                                      ? AppColors.blue
                                      : AppColors.border,
                                ),
                                labelStyle: TextStyle(
                                  color: _dosesPerDay == preset.$2.length
                                      ? AppColors.blue
                                      : AppColors.navy,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                                showCheckmark: false,
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Doses per Day',
                              style: TextStyle(
                                color: AppColors.navy,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            _StepperControl(
                              value: _dosesPerDay,
                              onDecrement: () =>
                                  _updateDosesPerDay(_dosesPerDay - 1),
                              onIncrement: () =>
                                  _updateDosesPerDay(_dosesPerDay + 1),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (var i = 0; i < _reminderTimes.length; i++)
                              InkWell(
                                borderRadius: BorderRadius.circular(20),
                                onTap: () => _pickDoseTime(i),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.blueSoft,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color:
                                          AppColors.blue.withValues(alpha: 0.2),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.access_time_rounded,
                                        size: 15,
                                        color: AppColors.blue,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        'Dose ${i + 1}: ${_reminderTimes[i]}',
                                        style: const TextStyle(
                                          color: AppColors.blue,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ] else ...[
                        for (final day in _selectedWeekdays) ...[
                          _buildCustomDayCard(day),
                          const SizedBox(height: 10),
                        ],
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // Card 4: Schedule Preview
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
                            'Schedule Preview',
                            style: TextStyle(
                              color: AppColors.navy,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${preview.length} doses total',
                            style: const TextStyle(
                              color: AppColors.blue,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (preview.isEmpty)
                        const Text(
                          'Select a valid date range to preview generated doses.',
                          style: TextStyle(color: AppColors.grey, fontSize: 13),
                        )
                      else ...[
                        for (final dose in shownPreview) ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: 8),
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
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${_shortPreviewDate(dose.date)} • ${dose.time}',
                                        style: const TextStyle(
                                          color: AppColors.navy,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '$medNamePreview • ${dose.dosage.toLowerCase().contains(_typeController.text.trim().toLowerCase()) ? dose.dosage : '${dose.dosage} ${_typeController.text}'}',
                                        style: const TextStyle(
                                          color: AppColors.grey,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                StatusPill(status: dose.status),
                              ],
                            ),
                          ),
                        ],
                        if (preview.length > 3)
                          Align(
                            alignment: Alignment.center,
                            child: TextButton(
                              onPressed: () => setState(
                                () => _showAllPreview = !_showAllPreview,
                              ),
                              child: Text(
                                _showAllPreview
                                    ? 'Show fewer'
                                    : 'View all ${preview.length} doses',
                                style: const TextStyle(
                                  color: AppColors.blue,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 20),
                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.blue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      isEdit
                          ? 'Update Medicine Schedule'
                          : 'Save Medicine Schedule',
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWeekdaySelector() {
    final isDaily = _mode == 'Daily';
    return Row(
      children: [
        for (var d = 1; d <= 7; d++) ...[
          Expanded(
            child: GestureDetector(
              onTap: isDaily
                  ? null
                  : () {
                      setState(() {
                        if (_selectedWeekdays.contains(d)) {
                          if (_selectedWeekdays.length > 1) {
                            _selectedWeekdays = _selectedWeekdays
                                .where((e) => e != d)
                                .toList();
                          }
                        } else {
                          _selectedWeekdays = [..._selectedWeekdays, d]..sort();
                          _syncCustomDefaults();
                        }
                      });
                    },
              child: Container(
                margin: EdgeInsets.only(right: d == 7 ? 0 : 4),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: (isDaily || _selectedWeekdays.contains(d))
                      ? AppColors.blueSoft
                      : AppColors.bg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: (isDaily || _selectedWeekdays.contains(d))
                        ? AppColors.blue.withValues(alpha: 0.35)
                        : AppColors.border,
                  ),
                ),
                child: Text(
                  _dayLabels[d - 1],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: (isDaily || _selectedWeekdays.contains(d))
                        ? AppColors.blue
                        : AppColors.grey,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCustomDayCard(int weekday) {
    final schedule = _customSchedules[weekday] ??
        CustomDaySchedule(
          weekday: weekday,
          doses: 1,
          times: const ['08:00 AM'],
        );

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _dayLabels[weekday - 1],
                style: const TextStyle(
                  color: AppColors.navy,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              _StepperControl(
                value: schedule.doses,
                onDecrement: () =>
                    _updateCustomDayCount(weekday, schedule.doses - 1),
                onIncrement: () =>
                    _updateCustomDayCount(weekday, schedule.doses + 1),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (var i = 0; i < schedule.times.length; i++)
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _pickCustomDayTime(weekday, i),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      schedule.times[i],
                      style: const TextStyle(
                        color: AppColors.blue,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepperControl extends StatelessWidget {
  final int value;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  const _StepperControl({
    required this.value,
    required this.onDecrement,
    required this.onIncrement,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: onDecrement,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            padding: EdgeInsets.zero,
            icon: const Icon(
              Icons.remove_rounded,
              size: 16,
              color: AppColors.navy,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              '$value',
              style: const TextStyle(
                color: AppColors.navy,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            onPressed: onIncrement,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            padding: EdgeInsets.zero,
            icon: const Icon(
              Icons.add_rounded,
              size: 16,
              color: AppColors.blue,
            ),
          ),
        ],
      ),
    );
  }
}
