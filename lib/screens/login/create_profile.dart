import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

class CreateParentProfileScreen extends StatefulWidget {
  const CreateParentProfileScreen({super.key});

  @override
  State<CreateParentProfileScreen> createState() =>
      _CreateParentProfileScreenState();
}

class _CreateParentProfileScreenState
    extends State<CreateParentProfileScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emergencyController = TextEditingController();
  final _professionController = TextEditingController();
  final _cityController = TextEditingController();
  final _pincodeController = TextEditingController();

  String _relation = "Father";
  bool _acceptTerms = false;

  File? _imageFile;
  bool _loading = false;
  String? _error;

  final _picker = ImagePicker();

  // ---------------- IMAGE PICK ----------------
  Future<void> _pickImage() async {
    final picked =
    await _picker.pickImage(source: ImageSource.gallery, imageQuality: 70);

    if (picked != null) {
      setState(() => _imageFile = File(picked.path));
    }
  }

  // ---------------- UPLOAD IMAGE ----------------
  Future<String?> _uploadProfileImage(String uid) async {
    if (_imageFile == null) return null;

    final ref = FirebaseStorage.instance
        .ref()
        .child("parent_profiles")
        .child("$uid.jpg");

    await ref.putFile(_imageFile!);

    return await ref.getDownloadURL();
  }

  // ---------------- SAVE PROFILE ----------------
  Future<void> _saveParentProfile() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      setState(() => _error = "User not logged in");
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    if (!_acceptTerms) {
      setState(() => _error = "You must accept the privacy terms");
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final photoUrl = await _uploadProfileImage(user.uid);

      await FirebaseFirestore.instance
          .collection('parent_details')
          .doc(user.uid)
          .set({
        "uid": user.uid,
        "name": _nameController.text.trim(),
        "relation_to_child": _relation,
        "home_address": _addressController.text.trim(),
        "city": _cityController.text.trim(),
        "pincode": _pincodeController.text.trim(),
        "profession": _professionController.text.trim(),
        "phone": _phoneController.text.trim(),
        "emergency_contact": _emergencyController.text.trim(),
        "photo_url": photoUrl,
        "children": [],
        "is_active": true,
        "created_at": FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      setState(() {
        _error = "Failed to create profile";
        _loading = false;
      });
    }
  }

  // ---------------- UI ----------------
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Create Parent Profile"),
        elevation: 0,
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              _avatarPicker(scheme),
              const SizedBox(height: 28),

              _sectionCard(
                scheme,
                Column(
                  children: [
                    _dropdownRelation(),
                    _input(
                      controller: _nameController,
                      label: "Full Name",
                      icon: Icons.person_outline,
                      validator: _required,
                    ),
                    _input(
                      controller: _professionController,
                      label: "Profession",
                      icon: Icons.work_outline,
                      validator: _required,
                    ),
                    _input(
                      controller: _cityController,
                      label: "City",
                      icon: Icons.location_city_outlined,
                      validator: _required,
                    ),
                    _input(
                      controller: _pincodeController,
                      label: "Pin Code",
                      icon: Icons.pin_drop_outlined,
                      keyboardType: TextInputType.number,
                      validator: (v) {
                        if (v == null || v.isEmpty) return "Required";
                        if (v.length < 5) return "Invalid pin code";
                        return null;
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              _sectionCard(
                scheme,
                Column(
                  children: [
                    _input(
                      controller: _addressController,
                      label: "Home Address",
                      icon: Icons.home_outlined,
                      maxLines: 3,
                      validator: _required,
                    ),
                    _input(
                      controller: _phoneController,
                      label: "Phone Number",
                      icon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                      validator: (v) =>
                      v!.length < 8 ? "Invalid phone number" : null,
                    ),
                    _input(
                      controller: _emergencyController,
                      label: "Emergency Contact",
                      icon: Icons.warning_amber_outlined,
                      keyboardType: TextInputType.phone,
                      validator: (v) =>
                      v!.length < 8 ? "Invalid phone number" : null,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              _consentSection(),

              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: scheme.error)),
              ],

              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _loading ? null : _saveParentProfile,
                  child: _loading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text(
                    "Create Profile",
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------- COMPONENTS ----------------

  Widget _avatarPicker(ColorScheme scheme) {
    return GestureDetector(
      onTap: _pickImage,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircleAvatar(
            radius: 60,
            backgroundColor: scheme.primaryContainer,
            backgroundImage:
            _imageFile != null ? FileImage(_imageFile!) : null,
            child: _imageFile == null
                ? Icon(Icons.person, size: 50, color: scheme.primary)
                : null,
          ),
          if (_loading)
            const CircularProgressIndicator(),
          Positioned(
            bottom: 0,
            right: 4,
            child: CircleAvatar(
              radius: 18,
              backgroundColor: scheme.primary,
              child:
              const Icon(Icons.camera_alt, size: 16, color: Colors.white),
            ),
          )
        ],
      ),
    );
  }

  Widget _sectionCard(ColorScheme scheme, Widget child) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: child,
    );
  }

  Widget _dropdownRelation() {
    const options = [
      "Father",
      "Mother",
      "Guardian",
      "Brother",
      "Sister",
      "Other",
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: DropdownButtonFormField<String>(
        value: _relation,
        decoration: const InputDecoration(
          labelText: "Relation to Child",
          prefixIcon: Icon(Icons.family_restroom),
        ),
        items: options
            .map((e) => DropdownMenuItem(value: e, child: Text(e)))
            .toList(),
        onChanged: (v) => setState(() => _relation = v!),
      ),
    );
  }

  Widget _consentSection() {
    return Row(
      children: [
        Checkbox(
          value: _acceptTerms,
          onChanged: (v) => setState(() => _acceptTerms = v!),
        ),
        const Expanded(
          child: Text(
            "I agree to the Privacy Policy & Terms and consent to location tracking for child safety.",
            style: TextStyle(fontSize: 13),
          ),
        ),
      ],
    );
  }

  Widget _input({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required String? Function(String?) validator,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        maxLines: maxLines,
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }

  String? _required(String? value) =>
      value == null || value.isEmpty ? "Required field" : null;
}
