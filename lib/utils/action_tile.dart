import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AggressiveActionTile extends StatefulWidget {
  final IconData     icon;
  final String       label;
  final VoidCallback onTap;
  final Color?       iconColor;

  const AggressiveActionTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor,
  });

  @override
  State<AggressiveActionTile> createState() => _AggressiveActionTileState();
}

class _AggressiveActionTileState extends State<AggressiveActionTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final Color bg        = isDark ? const Color(0xFF0C1A2E) : Colors.white;
    final Color bgPressed = isDark ? const Color(0xFF112038) : const Color(0xFFF0F4F8);
    final Color border    = isDark ? const Color(0xFF1A3456) : Colors.grey.shade200;
    final Color iconColor = widget.iconColor ?? (isDark ? const Color(0xFF5A84B8) : const Color(0xFF0F2C52));
    final Color textColor = isDark ? const Color(0xFFCCDEF5) : const Color(0xFF1A2E45);
    final Color chevron   = isDark ? const Color(0xFF2A4870) : Colors.grey.shade400;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: GestureDetector(
        onTapDown: (_) {
          HapticFeedback.selectionClick();
          setState(() => _pressed = true);
        },
        onTapUp: (_) {
          setState(() => _pressed = false);
          widget.onTap();
        },
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 80),
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: _pressed ? bgPressed : bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: border, width: 1),
            boxShadow: isDark ? [] : [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Icon(widget.icon, size: 17, color: iconColor),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  widget.label,
                  style: TextStyle(
                    color:         textColor,
                    fontSize:      13,
                    fontWeight:    FontWeight.w500,
                    letterSpacing: 0.1,
                  ),
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 16, color: chevron),
            ],
          ),
        ),
      ),
    );
  }
}