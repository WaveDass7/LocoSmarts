import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

class EmergencyMissingChildScreen extends StatefulWidget {
  const EmergencyMissingChildScreen({super.key});

  @override
  State<EmergencyMissingChildScreen> createState() =>
      _EmergencyMissingChildScreenState();
}

class _EmergencyMissingChildScreenState
    extends State<EmergencyMissingChildScreen>
    with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late AnimationController _shakeController;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..repeat();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _shakeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final dangerColor = Colors.redAccent;
    final bg = isDark ? const Color(0xFF0E0E11) : const Color(0xFFFFF4F4);

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Column(
          children: [
            _flashingHeader(),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  _siren(),

                  const SizedBox(height: 24),

                  _alertCard(),

                  const SizedBox(height: 20),

                  _locationCard(),

                  const SizedBox(height: 24),

                  _actionButtons(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ================= HEADER =================

  Widget _flashingHeader() {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (_, __) {
        return Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.red.withOpacity(0.9),
                Colors.redAccent.withOpacity(0.7),
              ],
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Icon(Icons.warning_rounded, color: Colors.white, size: 28),
              SizedBox(width: 10),
              Text(
                "EMERGENCY ALERT",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  letterSpacing: 1.3,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ================= SIREN =================

  Widget _siren() {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (_, __) {
        final scale = 1 + (_pulseController.value * 0.3);

        return Center(
          child: Transform.scale(
            scale: scale,
            child: Container(
              height: 150,
              width: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.red.withOpacity(0.6),
                    blurRadius: 50,
                    spreadRadius: 10,
                  ),
                ],
                gradient: const RadialGradient(
                  colors: [Colors.redAccent, Colors.red],
                ),
              ),
              child: const Icon(
                Icons.location_off_rounded,
                size: 70,
                color: Colors.white,
              ),
            ),
          ),
        );
      },
    );
  }

  // ================= ALERT CARD =================

  Widget _alertCard() {
    return _glassCard(
      child: Column(
        children: const [
          Text(
            "Child Outside Safe Zone",
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Colors.redAccent,
            ),
          ),
          SizedBox(height: 10),
          Text(
            "We lost location compliance. The child has moved outside the allowed geofence area.",
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // ================= LOCATION =================

  Widget _locationCard() {
    return _glassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Last Known Location",
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),

          Container(
            height: 160,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: LinearGradient(
                colors: [
                  Colors.blueGrey.shade200,
                  Colors.blueGrey.shade400,
                ],
              ),
            ),
            child: const Center(
              child: Icon(Icons.map_rounded, size: 60),
            ),
          ),

          const SizedBox(height: 14),

          _infoRow("Area", "MG Road, Bangalore"),
          _infoRow("Time", "3 mins ago"),
          _infoRow("Distance from Zone", "820 meters"),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  // ================= ACTIONS =================

  Widget _actionButtons() {
    return Column(
      children: [
        _dangerButton(
          icon: Icons.call_rounded,
          label: "Call Guardian",
          onTap: () {},
        ),
        const SizedBox(height: 14),
        _dangerButton(
          icon: Icons.local_police_rounded,
          label: "Alert Authorities",
          color: Colors.deepOrange,
          onTap: () {},
        ),
        const SizedBox(height: 14),
        _dangerButton(
          icon: Icons.navigation_rounded,
          label: "Navigate to Location",
          color: Colors.indigo,
          onTap: () {},
        ),
      ],
    );
  }

  Widget _dangerButton({
    required IconData icon,
    required String label,
    Color? color,
    required VoidCallback onTap,
  }) {
    final base = color ?? Colors.redAccent;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            colors: [base, base.withOpacity(.8)],
          ),
          boxShadow: [
            BoxShadow(
              color: base.withOpacity(.6),
              blurRadius: 30,
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white),
            const SizedBox(width: 12),
            Text(
              label,
              style: const TextStyle(
                fontSize: 18,
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ================= GLASS =================

  Widget _glassCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        color: Theme.of(context).cardColor.withOpacity(.85),
        boxShadow: [
          BoxShadow(
            blurRadius: 25,
            color: Colors.black.withOpacity(.1),
          ),
        ],
      ),
      child: child,
    );
  }
}
