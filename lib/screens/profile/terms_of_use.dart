import 'package:flutter/material.dart';

class TermsOfUseScreen extends StatelessWidget {
  const TermsOfUseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final isDark = theme.brightness == Brightness.dark;

    Widget sectionTitle(String title) {
      return Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 8),
        child: Text(
          title,
          style: textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    }

    Widget bodyText(String text) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(
          text,
          style: textTheme.bodyMedium?.copyWith(height: 1.5),
        ),
      );
    }

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 120,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              title: const Text("Terms of Use"),
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isDark
                        ? [Colors.deepPurple.shade900, Colors.black]
                        : [Colors.deepPurple.shade600, Colors.deepPurple.shade400],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            ),
          ),

          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [

                  Text(
                    "Loco Smart",
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 4),

                  Text(
                    "Effective Date: [Insert Date]",
                    style: textTheme.bodySmall,
                  ),

                  const SizedBox(height: 24),

                  bodyText(
                      "By using Loco Smart, you agree to these Terms of Use. If you do not agree, please do not use the application."),

                  sectionTitle("1. Description of Service"),
                  bodyText(
                      "Loco Smart provides real-time GPS tracking, location history, and geofence alerts for child safety using wearable tracking devices."),

                  sectionTitle("2. Eligibility"),
                  bodyText(
                      "Users must be at least 18 years old and be a parent or legal guardian of the monitored child."),

                  sectionTitle("3. User Responsibilities"),
                  bodyText("• Use the App lawfully"),
                  bodyText("• Not misuse tracking features"),
                  bodyText("• Protect login credentials"),
                  bodyText("• Provide accurate information"),

                  sectionTitle("4. Location Accuracy Disclaimer"),
                  bodyText(
                      "GPS data accuracy depends on network and environmental conditions. Loco Smart does not guarantee 100% precision."),

                  sectionTitle("5. Device Requirements"),
                  bodyText(
                      "Service requires compatible tracking hardware, internet connectivity, and enabled permissions."),

                  sectionTitle("6. Intellectual Property"),
                  bodyText(
                      "All branding, software, and content are owned by [Your Company Name]. Unauthorized reproduction is prohibited."),

                  sectionTitle("7. Termination"),
                  bodyText(
                      "Accounts may be suspended for violations of these Terms."),

                  sectionTitle("8. Limitation of Liability"),
                  bodyText(
                      "Loco Smart is not liable for indirect damages, service interruptions, or inaccuracies."),

                  sectionTitle("9. Governing Law"),
                  bodyText(
                      "These Terms are governed by the laws of [India / Your Country]."),

                  sectionTitle("10. Contact"),
                  bodyText("Email: support@yourdomain.com"),
                  bodyText("Company: [Your Legal Company Name]"),
                  bodyText("Address: [Your Company Address]"),

                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
