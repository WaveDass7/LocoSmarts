import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:locoapp/screens/profile/terms_of_use.dart';
import '../login/login.dart';
import 'PrivacyPolicy.dart';
import 'edit_profile.dart';

class Settings extends StatelessWidget {
  const Settings({super.key});

  Future<void> _logout(BuildContext context) async {
    final theme = Theme.of(context);

    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        icon: Icon(Icons.logout, color: theme.colorScheme.error),
        title: const Text("Logout"),
        content: const Text("Are you sure you want to sign out of your account?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          FilledButton.tonal(
            style: FilledButton.styleFrom(
              backgroundColor: theme.colorScheme.errorContainer,
              foregroundColor: theme.colorScheme.onErrorContainer,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Logout"),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    await FirebaseAuth.instance.signOut();

    if (context.mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
            (_) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // 1. Google-Style Large Header
          SliverAppBar.large(
            title: const Text("Settings",
            style: TextStyle(
              color: Colors.white
            ),),
            pinned: true,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
            // Removes the hard gradient for a clean Material surface
            backgroundColor: Color.fromARGB(255, 20, 43, 67),
          ),

          // 2. Settings Content
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSectionHeader(context, "Account preferences"),
                _SettingsTile(
                  icon: Icons.person_outline,
                  title: "Profile Information",
                  subtitle: "Edit your name, profession, and city",
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                          const ParentProfileFormScreen(),
                        ));
                  },
                ),
                // _SettingsTile(
                //   icon: Icons.notifications_none_outlined,
                //   title: "Notifications",
                //   subtitle: "Manage alerts and updates",
                //   onTap: () {},
                // ),

                const Divider(indent: 16, endIndent: 16, height: 32),

                _buildSectionHeader(context, "Legal & Privacy"),
                _SettingsTile(
                  icon: Icons.privacy_tip_outlined,
                  title: "Privacy Policy",
                  subtitle: "How we handle your data",
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                          const PrivacyPolicyScreen(),
                        ));
                    }
                ),
                _SettingsTile(
                  icon: Icons.description_outlined,
                  title: "Terms of Service",
                  subtitle: "Read our usage agreement",
                  onTap: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                          const TermsOfUseScreen(),
                        ));

                  },
                ),

                const Divider(indent: 16, endIndent: 16, height: 32),

                _buildSectionHeader(context, "Login"),
                _SettingsTile(
                  icon: Icons.logout,
                  title: "Logout",
                  subtitle: "Sign out of BhagatTechnovations",
                  isDestructive: true,
                  onTap: () => _logout(context),
                ),

                // 3. Footer / Branding
                const SizedBox(height: 48),
                Center(
                  child: Column(
                    children: [
                      // Using a placeholder icon for the brand if asset fails
                      Opacity(
                        opacity: 0.5,
                        child: Icon(Icons.developer_board,
                            size: 40, color: colorScheme.outline),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        "BhagatTechnovations",
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: colorScheme.outline,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "Version 1.2.0",
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.outlineVariant,
                        ),
                      ),
                      const SizedBox(height: 60),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool isDestructive;

  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    // Theme-aware destructive color
    final iconColor = isDestructive ? colorScheme.error : colorScheme.onSurfaceVariant;
    final textColor = isDestructive ? colorScheme.error : colorScheme.onSurface;

    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isDestructive
              ? colorScheme.errorContainer.withOpacity(0.4)
              : colorScheme.surfaceVariant,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: iconColor, size: 22),
      ),
      title: Text(
        title,
        style: theme.textTheme.titleMedium?.copyWith(
          color: textColor,
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: theme.textTheme.bodySmall?.copyWith(
          color: colorScheme.outline,
        ),
      ),
      trailing: const Icon(Icons.chevron_right, size: 20),
      onTap: onTap,
    );
  }
}