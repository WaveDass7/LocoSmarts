import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';
import '../../businesslogic/parent_provider.dart';
import '../DeviceActions/DashBoard.dart';
import '../DeviceActions/Edit_child.dart';
import '../DeviceActions/Set_geofence.dart';
import '../profile/Settings.dart';

class ParentProfileScreen extends StatelessWidget {
  const ParentProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme  = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F1923) : const Color(0xFFF4F6F9),
      body: Consumer<ParentProvider>(
        builder: (context, provider, _) {
          if (provider.loading) return _buildShimmer(context);

          if (provider.error != null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline, size: 48, color: theme.colorScheme.error),
                  const SizedBox(height: 12),
                  Text(provider.error!, style: theme.textTheme.bodyMedium),
                ],
              ),
            );
          }

          final parent   = provider.parentData!;
          final children = provider.children;

          return CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              // ── App Bar ───────────────────────────────────────────────
              SliverAppBar(
                pinned: true,
                expandedHeight: 200,
                backgroundColor: isDark
                    ? const Color(0xFF142B43)
                    : const Color(0xFF1A3A5C),
                surfaceTintColor: Colors.transparent,
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new_rounded,
                      color: Colors.white, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.settings_outlined, color: Colors.white),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const Settings()),
                    ),
                  ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: _ProfileHero(parent: parent),
                ),
              ),

              // ── Info row ──────────────────────────────────────────────
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                  child: _InfoRow(parent: parent),
                ),
              ),

              // ── Section header ────────────────────────────────────────
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
                  child: Row(
                    children: [
                      Text(
                        "Children",
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        "${children.length} linked",
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.outline,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ── Children list ─────────────────────────────────────────
              if (children.isEmpty)
                const SliverToBoxAdapter(child: _EmptyState())
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                          (context, index) => _ChildCard(child: children[index]),
                      childCount: children.length,
                    ),
                  ),
                ),

              const SliverPadding(padding: EdgeInsets.only(bottom: 110)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildShimmer(BuildContext context) {
    final isDark    = Theme.of(context).brightness == Brightness.dark;
    final base      = isDark ? const Color(0xFF1C2E3E) : Colors.grey.shade200;
    final highlight = isDark ? const Color(0xFF274055) : Colors.grey.shade100;

    return Shimmer.fromColors(
      baseColor: base,
      highlightColor: highlight,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(height: 200, color: base),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              Container(
                height: 60,
                decoration: BoxDecoration(
                  color: base,
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              const SizedBox(height: 20),
              ...List.generate(2, (_) => Container(
                height: 150,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: base,
                  borderRadius: BorderRadius.circular(18),
                ),
              )),
            ]),
          ),
        ],
      ),
    );
  }
}

// ─── Profile Hero ─────────────────────────────────────────────────────────────
class _ProfileHero extends StatelessWidget {
  final Map parent;
  const _ProfileHero({required this.parent});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0E2440), Color(0xFF1A3A5C), Color(0xFF1F4872)],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      alignment: Alignment.bottomLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withOpacity(0.3),
                width: 2.5,
              ),
            ),
            child: CircleAvatar(
              radius: 34,
              backgroundColor: Colors.white.withOpacity(0.15),
              backgroundImage: parent['photo_url'] != null
                  ? NetworkImage(parent['photo_url'])
                  : null,
              child: parent['photo_url'] == null
                  ? const Icon(Icons.person, color: Colors.white70, size: 30)
                  : null,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  parent['name'] ?? "Parent",
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  parent['profession'] ?? "Profession not set",
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.65),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Info Row ─────────────────────────────────────────────────────────────────
class _InfoRow extends StatelessWidget {
  final Map parent;
  const _InfoRow({required this.parent});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg     = isDark ? const Color(0xFF1C2E3E) : Colors.white;
    final border = isDark ? const Color(0xFF2A3F55) : Colors.grey.shade200;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
        boxShadow: isDark ? [] : [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _InfoChip(
            icon: Icons.location_city_rounded,
            label: parent['city'] ?? "—",
          ),
          Container(width: 1, height: 32,
              color: isDark ? Colors.white12 : Colors.grey.shade200),
          _InfoChip(
            icon: Icons.phone_android_rounded,
            label: parent['phone'] ?? "—",
          ),
          Container(width: 1, height: 32,
              color: isDark ? Colors.white12 : Colors.grey.shade200),
          _InfoChip(
            icon: Icons.verified_rounded,
            label: "Active",
            isGreen: true,
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String   label;
  final bool     isGreen;

  const _InfoChip({
    required this.icon,
    required this.label,
    this.isGreen = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color  = isGreen
        ? const Color(0xFF22C55E)
        : isDark
        ? const Color(0xFF5EA8E0)
        : const Color(0xFF1A3A5C);

    return Column(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(height: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isGreen ? const Color(0xFF22C55E) : null,
          ),
        ),
      ],
    );
  }
}

// ─── Child Card ───────────────────────────────────────────────────────────────
class _ChildCard extends StatelessWidget {
  final Map child;
  const _ChildCard({required this.child});

  @override
  Widget build(BuildContext context) {
    final theme  = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bg     = isDark ? const Color(0xFF1C2E3E) : Colors.white;
    final border = isDark ? const Color(0xFF2A3F55) : Colors.grey.shade200;

    final String  childId = child['id']   ?? '';
    final List    chips   = child['chip'] ?? [];
    final bool    linked  = chips.isNotEmpty;
    final String? chipId  = linked ? chips.first : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
        boxShadow: isDark ? [] : [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // ── Top row ───────────────────────────────────────────────
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: isDark
                      ? Colors.white.withOpacity(0.08)
                      : Colors.grey.shade100,
                  backgroundImage: child['photo_url'] != null
                      ? NetworkImage(child['photo_url'])
                      : null,
                  child: child['photo_url'] == null
                      ? Icon(Icons.person,
                      color: isDark ? Colors.white38 : Colors.grey.shade400,
                      size: 22)
                      : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        child['name'] ?? "No Name",
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        linked ? "GPS device connected" : "No device linked",
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: linked
                              ? const Color(0xFF22C55E)
                              : theme.colorScheme.outline,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: linked
                        ? const Color(0xFF22C55E).withOpacity(0.12)
                        : theme.colorScheme.errorContainer.withOpacity(0.4),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    linked ? "Linked" : "Unlinked",
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: linked
                          ? const Color(0xFF22C55E)
                          : theme.colorScheme.error,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),
            Divider(height: 1, color: border),
            const SizedBox(height: 14),

            // ── Action buttons ─────────────────────────────────────────
            Row(
              children: [
                _ActionBtn(
                  icon: Icons.dashboard_rounded,
                  label: "Dashboard",
                  onTap: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => ChildDashboardScreen(childId: childId),
                  )),
                ),
                const SizedBox(width: 10),
                _ActionBtn(
                  icon: Icons.my_location_rounded,
                  label: "Geofence",
                  onTap: () {
                    if (chipId == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text("No chip linked to this child")),
                      );
                      return;
                    }
                    Navigator.push(context, MaterialPageRoute(
                      builder: (_) => GeofenceManagerScreen(
                          documentReferenceId: chipId),
                    ));
                  },
                ),
                const SizedBox(width: 10),
                _ActionBtn(
                  icon: Icons.edit_outlined,
                  label: "Edit",
                  onTap: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => ChildSettingsScreen(childId: childId),
                  )),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Action Button ────────────────────────────────────────────────────────────
class _ActionBtn extends StatelessWidget {
  final IconData     icon;
  final String       label;
  final VoidCallback onTap;

  const _ActionBtn({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark  = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF243547) : const Color(0xFFF0F4F8);
    final fgColor = isDark ? Colors.white70 : const Color(0xFF1A3A5C);

    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              Icon(icon, size: 20, color: fgColor),
              const SizedBox(height: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: fgColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Empty State ──────────────────────────────────────────────────────────────
class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(48),
      child: Column(
        children: [
          Icon(Icons.child_care_outlined,
              size: 56, color: theme.colorScheme.outlineVariant),
          const SizedBox(height: 14),
          Text(
            "No children linked yet",
            style: theme.textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            "Connect a GPS device to get started",
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.outline),
          ),
        ],
      ),
    );
  }
}