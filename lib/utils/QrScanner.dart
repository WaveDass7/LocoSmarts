import 'dart:ui';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // For Haptic Feedback
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../businesslogic/parent_provider.dart';
import '../screens/profile/add_child.dart';

class ChipQRScannerAttachScreen extends StatefulWidget {
  const ChipQRScannerAttachScreen({super.key});

  @override
  State<ChipQRScannerAttachScreen> createState() =>
      _ChipQRScannerAttachScreenState();
}

class _ChipQRScannerAttachScreenState extends State<ChipQRScannerAttachScreen>
    with TickerProviderStateMixin {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    returnImage: false,
  );

  bool _processing = false;
  bool _flashOn = false;

  late final AnimationController _laserController;
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _laserController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _laserController.dispose();
    _pulseController.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleScannedChip(String chipId) async {
    if (_processing) return;

    HapticFeedback.heavyImpact(); // Gives that "premium" physical feel
    setState(() => _processing = true);
    _controller.stop();

    try {
      final db = FirebaseFirestore.instance;
      final parentProvider = context.read<ParentProvider>();
      final String parentId =
          parentProvider.parentData?['uid'] ?? parentProvider.parentData?['id'];

      final chipRef = db.collection('chip_details').doc(chipId);
      final snapshot = await chipRef.get();

      if (!snapshot.exists) throw Exception("Invalid QR Code");

      final data = snapshot.data() as Map<String, dynamic>;
      final String? childId = data['child_id'];

      // Logic for New Shoe vs Existing Shoe
      if (childId == null || childId.trim().isEmpty) {
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => AddChild(chipDocId: chipId)),
        );
        return;
      }

      await chipRef.update({
        'parent_id': FieldValue.arrayUnion([parentId]),
      });

      if (!mounted) return;
      context.read<ParentProvider>().refresh();
      Navigator.pop(context);
    } catch (e) {
      setState(() => _processing = false);
      _controller.start();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll("Exception:", ""))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: Icon(
              _flashOn ? Icons.flash_on : Icons.flash_off,
              color: Colors.white,
            ),
            onPressed: () {
              _controller.toggleTorch();
              setState(() => _flashOn = !_flashOn);
            },
          )
        ],
      ),
      body: Stack(
        children: [
          // 1. The Camera
          MobileScanner(
            controller: _controller,
            onDetect: (capture) {
              for (final barcode in capture.barcodes) {
                if (barcode.rawValue != null) {
                  _handleScannedChip(barcode.rawValue!);
                  break;
                }
              }
            },
          ),

          // 2. The GPay-Style Cutout Overlay
          _buildScannerOverlay(context),

          // 3. The Scanning Laser
          if (!_processing) _buildLaserEffect(),

          // 4. Bottom Text Panel
          _buildInstructionPanel(scheme),

          // 5. "Linking Shoe" Fullscreen Crazy Animation
          if (_processing) _buildLinkingOverlay(scheme),
        ],
      ),
    );
  }

  Widget _buildScannerOverlay(BuildContext context) {
    return ColorFiltered(
      colorFilter: ColorFilter.mode(
        Colors.black.withOpacity(0.7), // The darkness level
        BlendMode.srcOut,
      ),
      child: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              color: Colors.black,
              backgroundBlendMode: BlendMode.dstOut,
            ),
          ),
          Align(
            alignment: Alignment.center,
            child: Container(
              height: 260,
              width: 260,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(30),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLaserEffect() {
    return AnimatedBuilder(
      animation: _laserController,
      builder: (context, child) {
        return Positioned(
          top: (MediaQuery.of(context).size.height / 2 - 130) +
              (_laserController.value * 260),
          left: MediaQuery.of(context).size.width / 2 - 130,
          child: Container(
            width: 260,
            height: 2,
            decoration: BoxDecoration(
              boxShadow: [
                BoxShadow(
                  color: Colors.blueAccent.withOpacity(0.8),
                  blurRadius: 10,
                  spreadRadius: 2,
                )
              ],
              gradient: const LinearGradient(
                colors: [Colors.transparent, Colors.blueAccent, Colors.transparent],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildInstructionPanel(ColorScheme scheme) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 60.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              "Place QR code inside the frame",
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Scanning will start automatically",
              style: TextStyle(
                color: Colors.white.withOpacity(0.6),
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLinkingOverlay(ColorScheme scheme) {
    return Container(
      color: Colors.black.withOpacity(0.9),
      width: double.infinity,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedBuilder(
            animation: _pulseController,
            builder: (context, child) {
              return Transform.scale(
                scale: 1.0 + (_pulseController.value * 0.1),
                child: Container(
                  padding: const EdgeInsets.all(30),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.blueAccent.withOpacity(0.1),
                    border: Border.all(color: Colors.blueAccent, width: 2),
                  ),
                  child: const Icon(
                    Icons.directions_run_rounded, // Best "Shoe/Step" icon
                    size: 80,
                    color: Colors.blueAccent,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 40),
          const Text(
            "Linking Shoe",
            style: TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: 200,
            child: LinearProgressIndicator(
              backgroundColor: Colors.white10,
              color: Colors.blueAccent,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            "Securing your connection...",
            style: TextStyle(color: Colors.white.withOpacity(0.5)),
          )
        ],
      ),
    );
  }
}