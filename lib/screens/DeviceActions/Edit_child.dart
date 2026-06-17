import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

class ChildSettingsScreen extends StatefulWidget {
  final String childId;

  const ChildSettingsScreen({
    super.key,
    required this.childId,
  });

  @override
  State<ChildSettingsScreen> createState() => _ChildSettingsScreenState();
}

class _ChildSettingsScreenState extends State<ChildSettingsScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameCtrl = TextEditingController();
  final _schoolCtrl = TextEditingController();

  DateTime? _dob;
  String? _gender;

  File? _image;
  bool _loading = false;
  bool _isActive = true;

  final _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadChild();
  }

  // --------------------------------------------------
  // 📥 LOAD CHILD DATA
  // --------------------------------------------------

  Future<void> _loadChild() async {
    final snap = await FirebaseFirestore.instance
        .collection('child_details')
        .doc(widget.childId)
        .get();

    final data = snap.data()!;

    _nameCtrl.text = data['name'] ?? '';
    _schoolCtrl.text = data['school'] ?? '';
    _gender = data['gender'];
    _dob = DateFormat('yyyy-MM-dd').parse(data['dob']);
    _isActive = data['is_active'] ?? true;

    setState(() {});
  }

  // --------------------------------------------------
  // 🖼 IMAGE PICK
  // --------------------------------------------------

  Future<void> _pickImage() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );

    if (picked != null) {
      setState(() => _image = File(picked.path));
    }
  }

  // --------------------------------------------------
  // 💾 SAVE
  // --------------------------------------------------

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    try {
      setState(() => _loading = true);

      final ref = FirebaseFirestore.instance
          .collection('child_details')
          .doc(widget.childId);

      String? photoUrl;

      if (_image != null) {
        final imgRef = FirebaseStorage.instance
            .ref('child_photos/${widget.childId}.jpg');

        await imgRef.putFile(_image!);
        photoUrl = await imgRef.getDownloadURL();
      }

      final payload = {
        "name": _nameCtrl.text.trim(),
        "school": _schoolCtrl.text.trim(),
        "gender": _gender,
        "dob": DateFormat('yyyy-MM-dd').format(_dob!),
        "is_active": _isActive,
      };

      if (photoUrl != null) {
        payload["photo_url"] = photoUrl;
      }

      await ref.update(payload);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Profile updated")),
      );

      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e")),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // --------------------------------------------------
  // UI
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          _sliverHeader(scheme),

          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    _sectionCard(
                      child: Column(
                        children: [
                          _field(
                            controller: _nameCtrl,
                            label: "Child Name",
                            icon: Icons.face_rounded,
                          ),
                          const SizedBox(height: 18),
                          _genderDropdown(),
                          const SizedBox(height: 18),
                          _field(
                            controller: _schoolCtrl,
                            label: "School",
                            icon: Icons.school_rounded,
                          ),
                          const SizedBox(height: 18),
                          _dobTile(),
                          const SizedBox(height: 18),
                          _activeSwitch(),
                        ],
                      ),
                    ),

                    const SizedBox(height: 30),

                    _saveButton(),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // 🧱 COMPONENTS
  // --------------------------------------------------

  Widget _sliverHeader(ColorScheme scheme) {
    return SliverAppBar(
      expandedHeight: 200,
      pinned: true,
      stretch: true,
      title: const Text("Child Settings"),
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                scheme.primary,
                scheme.primaryContainer,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: GestureDetector(
                onTap: _pickImage,
                child: Stack(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: scheme.primary.withOpacity(.45),
                            blurRadius: 28,
                          )
                        ],
                      ),
                      child: CircleAvatar(
                        radius: 64,
                        backgroundImage:
                        _image != null ? FileImage(_image!) : null,
                        backgroundColor:
                        scheme.surfaceContainerHighest,
                        child: _image == null
                            ? const Icon(Icons.camera_alt,
                            size: 36)
                            : null,
                      ),
                    ),
                    const Positioned(
                      bottom: 0,
                      right: 0,
                      child: CircleAvatar(
                        radius: 18,
                        child: Icon(Icons.edit, size: 16),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionCard({required Widget child}) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(26),
      ),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: child,
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
  }) {
    return TextFormField(
      controller: controller,
      validator: (v) => v!.isEmpty ? "Required" : null,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border:
        OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  Widget _genderDropdown() {
    return DropdownButtonFormField<String>(
      value: _gender,
      validator: (v) => v == null ? "Select gender" : null,
      items: const [
        DropdownMenuItem(value: "male", child: Text("Male")),
        DropdownMenuItem(value: "female", child: Text("Female")),
        DropdownMenuItem(value: "other", child: Text("Other")),
      ],
      onChanged: (v) => setState(() => _gender = v),
      decoration: InputDecoration(
        labelText: "Gender",
        prefixIcon: const Icon(Icons.person_outline),
        border:
        OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  Widget _dobTile() {
    return ListTile(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      tileColor:
      Theme.of(context).colorScheme.surfaceContainerHighest,
      leading: const Icon(Icons.cake),
      title: Text(
        _dob == null
            ? "Date of Birth"
            : DateFormat.yMMMMd().format(_dob!),
      ),
      onTap: _pickDOB,
    );
  }

  Widget _activeSwitch() {
    return SwitchListTile(
      value: _isActive,
      onChanged: (v) => setState(() => _isActive = v),
      title: const Text("Tracking Enabled"),
      subtitle:
      const Text("Disable temporarily without deleting child"),
    );
  }

  Widget _saveButton() {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton.icon(
        icon: const Icon(Icons.save),
        onPressed: _loading ? null : _save,
        label: _loading
            ? const CircularProgressIndicator()
            : const Text(
          "Save Changes",
          style: TextStyle(fontSize: 17),
        ),
      ),
    );
  }

  Future<void> _pickDOB() async {
    final now = DateTime.now();

    final date = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(2018),
      firstDate: DateTime(2005),
      lastDate: now,
    );

    if (date != null) setState(() => _dob = date);
  }
}
