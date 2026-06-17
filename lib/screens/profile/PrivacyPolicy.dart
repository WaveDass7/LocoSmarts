import 'package:flutter/material.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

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
              title: const Text("Privacy Policy"),
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isDark
                        ? [Colors.blueGrey.shade900, Colors.black]
                        : [Colors.blue.shade600, Colors.blue.shade400],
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
                      "Loco Smart is a child safety application that enables parents and legal guardians to monitor their child’s real-time location using wearable tracking devices embedded in footwear. We are committed to protecting your privacy and ensuring secure handling of your data."),

                  // 1
                  sectionTitle("1. Information We Collect"),
                  bodyText(
                      "We collect account information including parent/guardian name, email address, phone number, and authentication credentials."),
                  bodyText(
                      "We collect child profile information including name/nickname, profile image (optional), and associated tracking device ID."),
                  bodyText(
                      "We collect precise GPS location data from connected devices, including real-time location, historical location, geofence activity, and background location updates when enabled."),

                  // 2
                  sectionTitle("2. Permissions We Request"),
                  bodyText(
                      "Location (Precise & Background): Used to provide real-time tracking, safety alerts, and geofencing features."),
                  bodyText(
                      "Media Access (Read/Write Storage): Used to upload profile images and save exported reports."),
                  bodyText(
                      "Permissions can be revoked anytime via device settings."),

                  // 3
                  sectionTitle("3. How We Use Information"),
                  bodyText(
                      "• Provide real-time location tracking"),
                  bodyText(
                      "• Enable geofence alerts"),
                  bodyText(
                      "• Improve safety features"),
                  bodyText(
                      "• Authenticate users"),
                  bodyText(
                      "• Provide customer support"),
                  bodyText(
                      "• Improve app performance"),

                  // 4
                  sectionTitle("4. Children’s Privacy"),
                  bodyText(
                      "Loco Smart is intended for use by parents or legal guardians. Children cannot create independent accounts. Child data is collected strictly for safety monitoring purposes."),

                  // 5
                  sectionTitle("5. Data Sharing"),
                  bodyText(
                      "We may share data with secure cloud hosting providers and analytics services strictly to operate and improve the app."),
                  bodyText(
                      "We do NOT sell or rent personal data."),
                  bodyText(
                      "We may disclose data if legally required."),

                  // 6
                  sectionTitle("6. Data Security"),
                  bodyText(
                      "We implement encryption (HTTPS/TLS), secure cloud storage, authentication protections, and restricted access controls to safeguard your data."),

                  // 7
                  sectionTitle("7. Data Retention"),
                  bodyText(
                      "Location history is stored until deleted by the user or account termination. Users may request data deletion at any time."),

                  // 8
                  sectionTitle("8. Your Rights"),
                  bodyText(
                      "Depending on your jurisdiction, you may request access, correction, deletion, or restriction of your personal data."),

                  // 9
                  sectionTitle("9. International Data Transfers"),
                  bodyText(
                      "Data may be processed outside your country. We ensure appropriate safeguards are in place."),

                  // 10
                  sectionTitle("10. Changes to This Policy"),
                  bodyText(
                      "We may update this Privacy Policy periodically. Continued use of the app indicates acceptance of updates."),

                  // 11
                  sectionTitle("11. Contact Us"),
                  bodyText(
                      "For any privacy-related concerns, contact us at:"),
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
