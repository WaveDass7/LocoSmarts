import 'dart:ui' as ui;

import 'package:flutter/material.dart';

class DarkBranding extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: Colors.black.withOpacity(.55),
            border: Border.all(color: Colors.white12),
          ),
          child: Image.asset(
            'assets/images/loconame.png',
            height: 20,
          ),
        ),
      ),
    );
  }
}


class LightBrandingShimmer extends StatefulWidget {
  const LightBrandingShimmer();

  @override
  State<LightBrandingShimmer> createState() => _LightBrandingShimmerState();
}

class _LightBrandingShimmerState extends State<LightBrandingShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
  AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..repeat();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (_, __) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: LinearGradient(
                begin: Alignment(-1 + _controller.value * 2, 0),
                end: Alignment(1 + _controller.value * 2, 0),
                colors: const [
                  Color(0xFF081A33),
                  Color(0xFF0F2C52),
                  Color(0xFF081A33),
                ],
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x22000000),
                  blurRadius: 16,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Image.asset(
              'assets/images/loconame.png',
              height: 20,
              color: Colors.white,
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
