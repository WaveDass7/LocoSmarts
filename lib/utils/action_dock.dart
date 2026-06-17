import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../screens/home/AlertsScreen.dart';
import '../screens/profile/profile_screen.dart';

// ═════════════════════════════════════════════════════════════════════════════
//  ACTION DOCK  — rich vertical pill, theme-aware (dark navy / clean white)
// ═════════════════════════════════════════════════════════════════════════════

class ActionDock extends StatefulWidget {
  const ActionDock({super.key});

  @override
  State<ActionDock> createState() => _ActionDockState();
}

class _ActionDockState extends State<ActionDock>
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
  }

  @override
  void dispose() {
    _borderCtrl.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // ── Palette switches with system theme ────────────────────────────────
    final bg         = isDark ? const Color(0xFF080F1E) : Colors.white;
    const borderBlue = Color(0xFF003A8C);
    const borderCyan = Color(0xFF005BBB);
    const borderDeep = Color(0xFF040D2E);

    return AnimatedBuilder(
      animation: Listenable.merge([_borderCtrl, _pulse]),
      builder: (_, __) {
        final p     = _pulse.value;
        final angle = _borderCtrl.value * 2 * math.pi;
        final bx    = math.cos(angle);
        final by    = math.sin(angle);

        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin:  Alignment(bx,  by),
              end:    Alignment(-bx, -by),
              colors: const [borderBlue, borderCyan, borderDeep, borderBlue],
              stops:  const [0.0, 0.33, 0.66, 1.0],
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color:        borderBlue.withOpacity(
                    (isDark ? 0.30 : 0.18) + 0.12 * p),
                blurRadius:   18 + 6 * p,
                spreadRadius: 0.5,
              ),
              BoxShadow(
                color:        Colors.black.withOpacity(isDark ? 0.45 : 0.12),
                blurRadius:   14,
                offset:       const Offset(0, 6),
              ),
            ],
          ),
          padding: const EdgeInsets.all(1.5),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22.5),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                width:   64,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color:        bg,
                  borderRadius: const BorderRadius.all(Radius.circular(22.5)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _NavButton(
                      icon:  Icons.person_rounded,
                      label: 'You',
                      color: const Color(0xFF5A9BFF),
                      pulse: p,
                      onTap: () => Navigator.push(context,
                          MaterialPageRoute(
                              builder: (_) => ParentProfileScreen())),
                    ),
                    _GlowDivider(p: p),
                    _NavButton(
                      icon:  Icons.notifications_rounded,
                      label: 'Alerts',
                      color: const Color(0xFFFFB340),
                      pulse: p,
                      badge: true,
                      onTap: () => Navigator.push(context,
                          MaterialPageRoute(
                              builder: (_) => AlertsScreen())),
                    ),
                    _GlowDivider(p: p),
                    _SosButton(pulse: p),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ── Thin glowing horizontal divider ──────────────────────────────────────────
class _GlowDivider extends StatelessWidget {
  final double p;
  const _GlowDivider({required this.p});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Container(
        height: 1,
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [
            const Color(0xFF003A8C).withOpacity(0.0),
            const Color(0xFF005BBB).withOpacity(0.40 + 0.20 * p),
            const Color(0xFF003A8C).withOpacity(0.0),
          ]),
        ),
      ),
    );
  }
}

// ── Standard nav button with icon + label ─────────────────────────────────────
class _NavButton extends StatelessWidget {
  final IconData     icon;
  final String       label;
  final Color        color;
  final double       pulse;
  final VoidCallback onTap;
  final bool         badge;

  const _NavButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.pulse,
    required this.onTap,
    this.badge = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark    = Theme.of(context).brightness == Brightness.dark;
    final badgeBg   = isDark ? const Color(0xFF080F1E) : Colors.white;

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 64,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                // Glow halo
                Container(
                  width:  44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color:        color.withOpacity(
                            (isDark ? 0.18 : 0.10) + 0.10 * pulse),
                        blurRadius:   10 + 4 * pulse,
                        spreadRadius: 0,
                      ),
                    ],
                  ),
                ),
                // Icon pill
                Container(
                  width:  40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color:  color.withOpacity(isDark ? 0.14 : 0.10),
                    border: Border.all(
                        color: color.withOpacity(isDark ? 0.30 : 0.25), width: 1),
                  ),
                  child: Icon(icon, size: 20, color: color),
                ),
                // Notification badge dot
                if (badge)
                  Positioned(
                    top: 0, right: 0,
                    child: Container(
                      width:  9,
                      height: 9,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFFF3B30),
                        border: Border.all(color: badgeBg, width: 1.5),
                        boxShadow: [
                          BoxShadow(
                            color:      const Color(0xFFFF3B30)
                                .withOpacity(0.55 + 0.30 * pulse),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize:      8.5,
                fontWeight:    FontWeight.w600,
                color:         color.withOpacity(isDark ? 0.75 : 0.85),
                letterSpacing: 0.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── SOS button — animated danger red with expanding pulse ring ────────────────
class _SosButton extends StatelessWidget {
  final double pulse;
  const _SosButton({required this.pulse});

  static Future<void> _callEmergency() async {
    final uri = Uri.parse('tel:100');
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  @override
  Widget build(BuildContext context) {
    const red = Color(0xFFFF3B30);

    return GestureDetector(
      onTap: _callEmergency,
      child: SizedBox(
        width: 64,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                // Expanding pulse ring
                Container(
                  width:  40 + 14 * pulse,
                  height: 40 + 14 * pulse,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: red.withOpacity((1 - pulse) * 0.55),
                      width: 1.5,
                    ),
                  ),
                ),
                // Red glow halo
                Container(
                  width:  44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color:        red.withOpacity(0.35 + 0.20 * pulse),
                        blurRadius:   14 + 6 * pulse,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
                // Button face
                Container(
                  width:  40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [
                      red.withOpacity(0.35 + 0.15 * pulse),
                      red.withOpacity(0.18),
                    ]),
                    border: Border.all(color: red.withOpacity(0.65), width: 1),
                  ),
                  child: const Icon(Icons.sos_rounded, size: 22, color: red),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'SOS',
              style: TextStyle(
                fontSize:      8.5,
                fontWeight:    FontWeight.w700,
                color:         red.withOpacity(0.80 + 0.15 * pulse),
                letterSpacing: 1.0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}