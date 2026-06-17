import 'dart:ui';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../businesslogic/parent_provider.dart';

class ChipQRScannerScreen extends StatefulWidget {
  final String targetDocId;

  const ChipQRScannerScreen({
    super.key,
    required this.targetDocId,
  });

  @override
  State<ChipQRScannerScreen> createState() => _ChipQRScannerScreenState();
}

class _ChipQRScannerScreenState extends State<ChipQRScannerScreen>
    with SingleTickerProviderStateMixin {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    returnImage: false,
  );

  bool _isProcessing = false;
  bool _flashOn = false;

  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// Core scan logic (ONLY parent_id stored as ARRAY)
  Future<void> _handleScannedCode(String scannedChipId) async {
    if (_isProcessing) return;

    setState(() => _isProcessing = true);

    _controller.stop();

    try {
      final db = FirebaseFirestore.instance;

      final parentProvider = context.read<ParentProvider>();
      final String parentId =
          parentProvider.parentData?['id'] ??
              parentProvider.parentData?['uid'];

      final chipRef = db.collection('chip_details').doc(scannedChipId);
      final targetRef =
      db.collection('child_details').doc(widget.targetDocId);

      await db.runTransaction((transaction) async {
        final chipSnapshot = await transaction.get(chipRef);

        if (!chipSnapshot.exists) {
          throw Exception("Loco shoe not found in database.");
        }

        final data = chipSnapshot.data() as Map<String, dynamic>?;
        final bool isAttached = data?['is_attached'] ?? false;

        if (isAttached == false) {
          transaction.update(targetRef, {
            'chip': FieldValue.arrayUnion([scannedChipId])
          });

          transaction.update(chipRef, {
            'is_attached': true,

            /// ✅ parent_id as ARRAY
            'parent_id': FieldValue.arrayUnion([parentId]),

            'child_id': widget.targetDocId,
          });
        } else {
          /// ✅ ALREADY ATTACHED → JUST ADD CURRENT UID TO PARENTS ARRAY
          transaction.update(chipRef, {
            'parent_id': FieldValue.arrayUnion([parentId]),
          });
        }
      });

      if (mounted) {
        final scheme = Theme.of(context).colorScheme;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Success! Loco Shoe Linked.'),
            backgroundColor: scheme.primary,
          ),
        );

        context.read<ParentProvider>().refresh();
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        final scheme = Theme.of(context).colorScheme;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Error: ${e.toString().replaceAll("Exception:", "")}'),
            backgroundColor: scheme.error,
          ),
        );

        _controller.start();

        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        title: const Text("Scan Loco Shoe"),
        centerTitle: true,
        backgroundColor: scheme.surface,
        actions: [
          IconButton(
            icon: Icon(
              _flashOn ? Icons.flash_on : Icons.flash_off,
              color: scheme.onSurface,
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
          MobileScanner(
            controller: _controller,
            onDetect: (capture) {
              for (final barcode in capture.barcodes) {
                if (barcode.rawValue != null) {
                  _handleScannedCode(barcode.rawValue!);
                  break;
                }
              }
            },
          ),

          _darkenOutside(context),

          _scannerFrame(context),

          _bottomPanel(context),

          if (_isProcessing) _loadingOverlay(context),
        ],
      ),
    );
  }

  Widget _darkenOutside(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
      child: Container(
        color: scheme.scrim.withOpacity(.55),
      ),
    );
  }

  /// 🎯 Theme aware scanner UI
  Widget _scannerFrame(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Center(
      child: AnimatedBuilder(
        animation: _pulseController,
        builder: (_, __) {
          final glow = 8 + (_pulseController.value * 12);

          return Container(
            width: 280,
            height: 280,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: scheme.primary.withOpacity(.45),
                  blurRadius: glow,
                  spreadRadius: 2,
                )
              ],
            ),
            child: CustomPaint(
              painter: _ScannerPainter(
                color: scheme.primary,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _bottomPanel(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        margin: const EdgeInsets.all(22),
        padding: const EdgeInsets.symmetric(
          horizontal: 22,
          vertical: 18,
        ),
        decoration: BoxDecoration(
          color: scheme.surface.withOpacity(.9),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: scheme.outline.withOpacity(.4),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.qr_code_scanner_rounded,
              color: scheme.onSurface,
              size: 36,
            ),
            const SizedBox(height: 12),
            Text(
              "Place Loco Shoe QR inside the frame",
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              "Hold steady while we link it",
              style: TextStyle(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _loadingOverlay(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      color: scheme.scrim.withOpacity(.75),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(
              color: scheme.primary,
            ),
            const SizedBox(height: 20),
            Text(
              "Linking Loco Shoe...",
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 18,
              ),
            )
          ],
        ),
      ),
    );
  }
}

/// 🎯 Corner-Bracket Scanner Frame Painter (Theme aware)
class _ScannerPainter extends CustomPainter {
  final Color color;

  _ScannerPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke;

    const corner = 32.0;

    // top left
    canvas.drawLine(Offset(0, corner), Offset(0, 0), paint);
    canvas.drawLine(Offset(0, 0), Offset(corner, 0), paint);

    // top right
    canvas.drawLine(
        Offset(size.width - corner, 0),
        Offset(size.width, 0),
        paint);
    canvas.drawLine(
        Offset(size.width, 0),
        Offset(size.width, corner),
        paint);

    // bottom left
    canvas.drawLine(
        Offset(0, size.height - corner),
        Offset(0, size.height),
        paint);
    canvas.drawLine(
        Offset(0, size.height),
        Offset(corner, size.height),
        paint);

    // bottom right
    canvas.drawLine(
        Offset(size.width - corner, size.height),
        Offset(size.width, size.height),
        paint);
    canvas.drawLine(
        Offset(size.width, size.height - corner),
        Offset(size.width, size.height),
        paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
