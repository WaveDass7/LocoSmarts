import 'dart:math' as math;
import 'dart:ui';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../businesslogic/parent_provider.dart';
import '../../utils/QrScanner.dart';
import 'DeviceScreen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell>
    with TickerProviderStateMixin {

  late final AnimationController _borderCtrl;
  late final AnimationController _pulseCtrl;
  late final Animation<double>   _pulse;

  @override
  void initState() {
    super.initState();

    _borderCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..repeat();

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);

    _pulse = CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ParentProvider>().loadParent();
      _saveDeviceToken();
    });
  }

  @override
  void dispose() {
    _borderCtrl.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  // ── Logic unchanged ────────────────────────────────────────────────────────

  Future<void> _saveDeviceToken() async {
    try {
      String? uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return;
      String? token = await FirebaseMessaging.instance.getToken();
      if (token != null) {
        await FirebaseFirestore.instance
            .collection('user_tokens')
            .doc(uid)
            .set({
          'token': token,
          'createdAt': FieldValue.serverTimestamp(),
          'platform': Theme.of(context).platform.toString(),
        }, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint("Error saving token: $e");
    }
  }

  void _openAddDevice() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ChipQRScannerAttachScreen()),
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark       = Theme.of(context).brightness == Brightness.dark;
    final bottomInset  = MediaQuery.of(context).padding.bottom;

    // ── Palette switches with system theme ────────────────────────────────
    final scaffoldBg  = isDark ? const Color(0xFF080F1E) : Colors.white;
    final navBg       = isDark ? const Color(0xFF080F1E) : Colors.white;
    final innerFill   = isDark ? const Color(0xFF0B1628) : const Color(0xFFF0F5FF);
    final labelColor  = isDark ? const Color(0xFFE2EEFF) : const Color(0xFF0B1628);
    final borderTopColor = isDark
        ? const Color(0xFF005BBB)
        : const Color(0xFFB8CEF0);

    const borderBlue = Color(0xFF003A8C);
    const borderCyan = Color(0xFF005BBB);
    const borderDeep = Color(0xFF040D2E);

    return Scaffold(
      extendBody: true,
      backgroundColor: scaffoldBg,
      body: const DevicesScreen(),
      bottomNavigationBar: AnimatedBuilder(
        animation: Listenable.merge([_borderCtrl, _pulse]),
        builder: (_, __) {
          final p     = _pulse.value;
          final angle = _borderCtrl.value * 2 * math.pi;
          final bx    = math.cos(angle);
          final by    = math.sin(angle);

          return ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                decoration: BoxDecoration(
                  color: navBg,
                  border: Border(
                    top: BorderSide(
                      color: borderTopColor.withOpacity(
                          isDark ? 0.40 + 0.20 * p : 0.60),
                      width: 1.5,
                    ),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color:        borderBlue.withOpacity(
                          (isDark ? 0.35 : 0.12) + 0.12 * p),
                      blurRadius:   22 + 8 * p,
                      spreadRadius: 0,
                      offset:       const Offset(0, -4),
                    ),
                    BoxShadow(
                      color:        Colors.black
                          .withOpacity(isDark ? 0.50 : 0.08),
                      blurRadius:   14,
                      offset:       const Offset(0, -2),
                    ),
                  ],
                ),
                padding: EdgeInsets.fromLTRB(20, 14, 20, 14 + bottomInset),
                child: SizedBox(
                  height: 52,
                  child: GestureDetector(
                    onTap: _openAddDevice,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin:  Alignment(bx,  by),
                          end:    Alignment(-bx, -by),
                          colors: const [
                            borderBlue,
                            borderCyan,
                            borderDeep,
                            borderBlue,
                          ],
                          stops: const [0.0, 0.33, 0.66, 1.0],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color:        borderBlue.withOpacity(
                                (isDark ? 0.45 : 0.25) + 0.15 * p),
                            blurRadius:   16 + 6 * p,
                            spreadRadius: 0,
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.all(1.5),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14.5),
                        child: Container(
                          decoration: BoxDecoration(
                            color:        innerFill,
                            borderRadius:
                            const BorderRadius.all(Radius.circular(14.5)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width:  32,
                                height: 32,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: borderCyan.withOpacity(
                                      isDark ? 0.14 : 0.10),
                                  boxShadow: [
                                    BoxShadow(
                                      color:      borderCyan.withOpacity(
                                          (isDark ? 0.25 : 0.15) + 0.12 * p),
                                      blurRadius: 8 + 4 * p,
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  Icons.add_rounded,
                                  size:  18,
                                  color: isDark
                                      ? const Color(0xFFB8D4FF)
                                      : const Color(0xFF005BBB),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'Add / Link Shoe',
                                style: TextStyle(
                                  color:         labelColor,
                                  fontSize:      15,
                                  fontWeight:    FontWeight.w700,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}