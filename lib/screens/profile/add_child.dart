import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../businesslogic/parent_provider.dart';

class AddChild extends StatefulWidget {
  final String chipDocId;

  const AddChild({
    super.key,
    required this.chipDocId,
  });

  @override
  State<AddChild> createState() => _AddChildState();
}

class _AddChildState extends State<AddChild> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _schoolCtrl = TextEditingController();

  DateTime? _dob;
  File? _image;
  bool _loading = false;

  String? _gender;
  bool _consentAccepted = false;

  final picker = ImagePicker();

  // ------------------ PICKERS ------------------

  Future<void> pickImage() async {
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 82,
    );

    if (picked != null) {
      setState(() => _image = File(picked.path));
    }
  }

  Future<void> pickDOB() async {
    final now = DateTime.now();

    final date = await showDatePicker(
      context: context,
      initialDate: DateTime(2018),
      firstDate: DateTime(2005),
      lastDate: now,
    );

    if (date != null) {
      setState(() => _dob = date);
    }
  }

  // ------------------ SAVE ------------------

  Future<void> saveChild() async {
    if (!_formKey.currentState!.validate() ||
        _dob == null ||
        _gender == null ||
        !_consentAccepted) {
      _toast("Complete all fields & consent");
      return;
    }

    if (_image == null) {
      _toast("Select profile photo");
      return;
    }

    try {
      setState(() => _loading = true);

      final parentId = FirebaseAuth.instance.currentUser!.uid;

      final db = FirebaseFirestore.instance;

      final childRef = db.collection('child_details').doc();

      final imgRef =
      FirebaseStorage.instance.ref('child_photos/${childRef.id}.jpg');

      await imgRef.putFile(_image!);
      final imageUrl = await imgRef.getDownloadURL();

      // ---------------- SAVE CHILD ----------------

      await childRef.set({
        "doc_id": childRef.id,
        "name": _nameCtrl.text.trim(),
        "gender": _gender,
        "dob": DateFormat('yyyy-MM-dd').format(_dob!),
        "school": _schoolCtrl.text.trim(),
        "photo_url": imageUrl,
        "parent_id": [parentId],
        "chip": [widget.chipDocId],
        "is_active": true,
        "created_at": FieldValue.serverTimestamp(),
      });

      // ---------------- UPDATE CHIP ----------------

      await db.collection('chip_details').doc(widget.chipDocId).update({
        "child_id": childRef.id,
        "is_attached": true,
        "parent_id": FieldValue.arrayUnion([parentId]),
      });

      // ---------------- UPDATE PARENT ----------------

      await db
          .collection('parent_details')
          .doc(parentId)
          .set({
        "children": FieldValue.arrayUnion([childRef.id])
      }, SetOptions(merge: true));

      if (!mounted) return;

      context.read<ParentProvider>().refresh();

      Navigator.pop(context);
    } catch (e) {
      _toast("Error: $e");
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }

  // ------------------ UI ------------------

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: Stack(
        children: [
          _headerGradient(scheme),

          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 60, 20, 30),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    _avatarPicker(scheme),

                    const SizedBox(height: 32),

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
                        ],
                      ),
                    ),

                    const SizedBox(height: 26),

                    _consentCard(),

                    const SizedBox(height: 32),

                    _ctaButton(),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ------------------ UI PIECES ------------------

  Widget _headerGradient(ColorScheme scheme) {
    return Container(
      height: 280,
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
    );
  }

  Widget _avatarPicker(ColorScheme scheme) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: scheme.primary.withOpacity(.45),
                blurRadius: 25,
              )
            ],
          ),
          child: CircleAvatar(
            radius: 70,
            backgroundImage:
            _image != null ? FileImage(_image!) : null,
            backgroundColor: scheme.surfaceContainerHighest,
            child: _image == null
                ? Icon(Icons.child_care,
                size: 56, color: scheme.primary)
                : null,
          ),
        ),
        Positioned(
          bottom: 4,
          right: 4,
          child: FloatingActionButton.small(
            onPressed: pickImage,
            backgroundColor: scheme.primary,
            child: const Icon(Icons.camera_alt),
          ),
        ),
      ],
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

  Widget _consentCard() {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              value: _consentAccepted,
              onChanged: (v) =>
                  setState(() => _consentAccepted = v!),
            ),
            Expanded(
              child: Text(
                "I consent to Loco collecting and securely processing my child’s profile and location data for safety, emergency alerts, and smart shoe tracking.",
                style: Theme.of(context).textTheme.bodySmall,
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _ctaButton() {
    final scheme = Theme.of(context).colorScheme;

    return SizedBox(
      width: double.infinity,
      height: 58,
      child: ElevatedButton.icon(
        icon: const Icon(Icons.qr_code_scanner),
        onPressed: _loading ? null : saveChild,
        label: _loading
            ? const CircularProgressIndicator()
            : const Text(
          "Create Profile",
          style: TextStyle(fontSize: 17),
        ),
        style: ElevatedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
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
      decoration: _inputDecoration(
        label: "Gender",
        icon: Icons.person_outline,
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
      title: Text(_dob == null
          ? "Date of Birth"
          : DateFormat.yMMMMd().format(_dob!)),
      subtitle: _dob == null
          ? const Text("Tap to select")
          : Text("Age: ${_age(_dob!)}"),
      onTap: pickDOB,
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
      decoration: _inputDecoration(label: label, icon: icon),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      filled: true,
      border:
      OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
    );
  }

  String _age(DateTime birthDate) {
    final now = DateTime.now();
    int age = now.year - birthDate.year;

    if (birthDate.month > now.month ||
        (birthDate.month == now.month &&
            birthDate.day > now.day)) {
      age--;
    }
    return age.toString();
  }
}
