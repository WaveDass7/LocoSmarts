import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../home/HomeShell.dart';
// Adjust this path as per your project

class ParentProfileFormScreen extends StatefulWidget {
  const ParentProfileFormScreen({super.key});

  @override
  State<ParentProfileFormScreen> createState() => _ParentProfileFormScreenState();
}

class _ParentProfileFormScreenState extends State<ParentProfileFormScreen> {
  final _formKey = GlobalKey<FormState>();

  // Controllers
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _emergency = TextEditingController();
  final _city = TextEditingController();
  final _address = TextEditingController();
  final _profession = TextEditingController();

  String _relation = "Father";
  bool _loading = true;
  bool _saving = false;
  bool _isEditMode = false;

  File? _imageFile;
  String? _photoUrl;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadExistingData();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _emergency.dispose();
    _city.dispose();
    _address.dispose();
    _profession.dispose();
    super.dispose();
  }

  Future<void> _loadExistingData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final doc = await FirebaseFirestore.instance
          .collection("parent_details")
          .doc(user.uid)
          .get();

      if (doc.exists) {
        final data = doc.data()!;
        _isEditMode = true;
        _name.text = data["name"] ?? "";
        _phone.text = data["phone"] ?? "";
        _emergency.text = data["emergency_contact"] ?? "";
        _city.text = data["city"] ?? "";
        _address.text = data["home_address"] ?? "";
        _profession.text = data["profession"] ?? "";
        _relation = data["relation_to_child"] ?? "Father";
        _photoUrl = data["photo_url"];
      }
    } catch (e) {
      debugPrint("Error loading data: $e");
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickImage() async {
    final picked = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (picked != null) {
      setState(() => _imageFile = File(picked.path));
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    setState(() => _saving = true);
    HapticFeedback.lightImpact();

    try {
      // NOTE: You would typically upload _imageFile to Firebase Storage here
      // and get a new URL before saving to Firestore.

      await FirebaseFirestore.instance
          .collection("parent_details")
          .doc(user.uid)
          .set({
        "uid": user.uid,
        "name": _name.text.trim(),
        "phone": _phone.text.trim(),
        "emergency_contact": _emergency.text.trim(),
        "city": _city.text.trim(),
        "home_address": _address.text.trim(),
        "profession": _profession.text.trim(),
        "relation_to_child": _relation,
        "photo_url": _photoUrl,
        "is_active": true,
        "updated_at": FieldValue.serverTimestamp(),
        if (!_isEditMode) "created_at": FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const HomeShell()),
      );
    } catch (e) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: ${e.toString()}")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        title: Text(_isEditMode ? "Edit Profile" : "Create Profile"),
        elevation: 0,
        scrolledUnderElevation: 2,
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              const SizedBox(height: 24),

              // --- AVATAR PICKER ---
              Center(
                child: Stack(
                  children: [
                    CircleAvatar(
                      radius: 60,
                      backgroundColor: colorScheme.primaryContainer,
                      backgroundImage: _imageFile != null
                          ? FileImage(_imageFile!)
                          : (_photoUrl != null ? NetworkImage(_photoUrl!) : null) as ImageProvider?,
                      child: (_imageFile == null && _photoUrl == null)
                          ? Icon(Icons.person_outline, size: 48, color: colorScheme.onPrimaryContainer)
                          : null,
                    ),
                    Positioned(
                      bottom: 0,
                      right: 4,
                      child: GestureDetector(
                        onTap: _pickImage,
                        child: CircleAvatar(
                          radius: 18,
                          backgroundColor: colorScheme.primary,
                          child: Icon(Icons.edit, size: 18, color: colorScheme.onPrimary),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),

              // --- FORM FIELDS ---
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionHeader(context, "Identity"),
                    _buildField(
                      controller: _name,
                      label: "Full Name",
                      icon: Icons.badge_outlined,
                    ),
                    _buildDropdown(colorScheme),
                    _buildField(
                      controller: _profession,
                      label: "Profession",
                      icon: Icons.work_outline_rounded,
                    ),

                    const SizedBox(height: 24),
                    _sectionHeader(context, "Contact Details"),
                    _buildField(
                      controller: _phone,
                      label: "Phone Number",
                      icon: Icons.phone_android_outlined,
                      keyboard: TextInputType.phone,
                    ),
                    _buildField(
                      controller: _emergency,
                      label: "Emergency Contact",
                      icon: Icons.contact_emergency_outlined,
                      keyboard: TextInputType.phone,
                    ),

                    const SizedBox(height: 24),
                    _sectionHeader(context, "Location"),
                    _buildField(
                      controller: _city,
                      label: "City",
                      icon: Icons.location_city_outlined,
                    ),
                    _buildField(
                      controller: _address,
                      label: "Home Address",
                      icon: Icons.map_outlined,
                      maxLines: 2,
                    ),

                    const SizedBox(height: 40),

                    // --- SAVE BUTTON ---
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: FilledButton(
                        onPressed: _saving ? null : _saveProfile,
                        style: FilledButton.styleFrom(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        child: _saving
                            ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                            : Text(_isEditMode ? "Update Profile" : "Save & Continue"),
                      ),
                    ),
                    const SizedBox(height: 48),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, left: 4),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType keyboard = TextInputType.text,
    int maxLines = 1,
  }) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboard,
        maxLines: maxLines,
        validator: (val) => (val == null || val.trim().isEmpty) ? "Field required" : null,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: colorScheme.onSurfaceVariant),
          filled: true,
          fillColor: colorScheme.surfaceVariant.withOpacity(0.3),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: colorScheme.primary, width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        ),
      ),
    );
  }

  Widget _buildDropdown(ColorScheme colorScheme) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DropdownButtonFormField<String>(
        value: _relation,
        decoration: InputDecoration(
          labelText: "Relation to Child",
          prefixIcon: Icon(Icons.family_restroom_outlined, color: colorScheme.onSurfaceVariant),
          filled: true,
          fillColor: colorScheme.surfaceVariant.withOpacity(0.3),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
        ),
        items: ["Father", "Mother", "Guardian", "Brother", "Sister", "Other"]
            .map((e) => DropdownMenuItem(value: e, child: Text(e)))
            .toList(),
        onChanged: (val) => setState(() => _relation = val!),
      ),
    );
  }
}