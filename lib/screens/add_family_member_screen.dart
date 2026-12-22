import 'package:flutter/material.dart';
import '../models/medicine_models.dart';
import 'app_widgets.dart';

class AddFamilyMemberScreen extends StatefulWidget {
  final FamilyMember? existing;

  const AddFamilyMemberScreen({super.key, this.existing});

  @override
  State<AddFamilyMemberScreen> createState() => _AddFamilyMemberScreenState();
}

class _AddFamilyMemberScreenState extends State<AddFamilyMemberScreen> {
  static const _relations = [
    'Mother',
    'Father',
    'Brother',
    'Sister',
    'Son',
    'Daughter',
    'Spouse',
    'Other',
  ];
  static const _genders = ['Male', 'Female', 'Other'];

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _relationController = TextEditingController();
  final _genderController = TextEditingController();
  final _dobController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final item = widget.existing;
    if (item != null) {
      _nameController.text = item.name;
      _relationController.text = item.relation;
      _genderController.text = item.gender ?? '';
      _dobController.text = item.dateOfBirth ?? '';
      _emailController.text = item.email ?? '';
      _phoneController.text = item.phone ?? '';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _relationController.dispose();
    _genderController.dispose();
    _dobController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(2000),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
    );
    if (picked == null) return;
    final d = picked.day.toString().padLeft(2, '0');
    final m = picked.month.toString().padLeft(2, '0');
    _dobController.text = '$d/$m/${picked.year}';
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final relation = _relationController.text;
    Navigator.pop(
      context,
      FamilyMember(
        _nameController.text.trim(),
        relation,
        FamilyMember.colorForRelation(relation),
        id: widget.existing?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        gender: _genderController.text,
        dateOfBirth: _dobController.text,
        email: _emailController.text.trim(),
        phone: _phoneController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: appBar(context, isEdit ? 'Edit Family Member' : 'Add Family Member'),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Column(
                    children: [
                      Stack(
                        children: [
                          CircleAvatar(
                            radius: 44,
                            backgroundColor: AppColors.blue.withValues(alpha: 0.14),
                            child: const Icon(Icons.person, color: AppColors.blue, size: 48),
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: AppColors.blue,
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 2),
                              ),
                              child: const Icon(Icons.camera_alt, color: Colors.white, size: 15),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Add Profile Photo',
                        style: TextStyle(
                          color: AppColors.grey,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                LabeledFormField(
                  label: 'Full Name',
                  child: TextFormField(
                    controller: _nameController,
                    style: const TextStyle(color: AppColors.navy, fontSize: 15),
                    decoration: appInputDecoration('Enter full name', Icons.person_outline),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Please enter full name' : null,
                  ),
                ),
                const SizedBox(height: 16),
                LabeledFormField(
                  label: 'Relationship',
                  child: DropdownPickerField(
                    controller: _relationController,
                    hint: 'Select relationship',
                    icon: Icons.people_outline,
                    options: _relations,
                    validator: (v) =>
                        v == null || v.isEmpty ? 'Please select relationship' : null,
                    onChanged: () => setState(() {}),
                  ),
                ),
                const SizedBox(height: 16),
                LabeledFormField(
                  label: 'Gender',
                  child: DropdownPickerField(
                    controller: _genderController,
                    hint: 'Select gender',
                    icon: Icons.wc_outlined,
                    options: _genders,
                    validator: (v) => v == null || v.isEmpty ? 'Please select gender' : null,
                    onChanged: () => setState(() {}),
                  ),
                ),
                const SizedBox(height: 16),
                LabeledFormField(
                  label: 'Date of Birth',
                  child: TextFormField(
                    controller: _dobController,
                    readOnly: true,
                    canRequestFocus: false,
                    onTap: _pickDate,
                    style: const TextStyle(color: AppColors.navy, fontSize: 15),
                    decoration: appInputDecoration('DD/MM/YYYY', Icons.calendar_today_outlined),
                    validator: (v) =>
                        v == null || v.isEmpty ? 'Please select date of birth' : null,
                  ),
                ),
                const SizedBox(height: 16),
                LabeledFormField(
                  label: 'Caretaker Email Address (For Email Alerts)',
                  child: TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    style: const TextStyle(color: AppColors.navy, fontSize: 15),
                    decoration: appInputDecoration('caretaker@example.com', Icons.email_outlined),
                  ),
                ),
                const SizedBox(height: 16),
                LabeledFormField(
                  label: 'Phone Number',
                  child: TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    style: const TextStyle(color: AppColors.navy, fontSize: 15),
                    decoration: appInputDecoration('+92 300 1234567', Icons.phone_outlined),
                  ),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.blue,
                      foregroundColor: Colors.white,
                      elevation: 3,
                      shadowColor: AppColors.blue.withValues(alpha: 0.35),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: Text(
                      isEdit ? 'Update Family Member' : 'Save Family Member',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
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
}
