import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart'; // 🔔 Added
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:locoapp/screens/login/login.dart';
import 'package:locoapp/utils/auth_gate.dart';

// Providers
import 'businesslogic/parent_provider.dart';

// 🔵 Blue seed color
const Color kSeedBlue = Color(0xFF1565C0);

/// 🔔 Background message handler (Must be top-level)
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  print("Handling a background message: ${message.messageId}");
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  // 🔔 FCM Setup
  FirebaseMessaging messaging = FirebaseMessaging.instance;

  // Request permissions (Required for iOS/macOS)
  await messaging.requestPermission(
    alert: true,
    badge: true,
    sound: true,
  );

  // Set the background messaging handler
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  // Optional: Get the token for testing
  // String? token = await messaging.getToken();
  // print("FCM Token: $token");

  // 🔒 Force portrait orientation only
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        /// 🔹 Active Parent (used in profile screen)
        ChangeNotifierProvider(
          create: (_) => ParentProvider(),
        ),

        /// 🔹 All Parents (future: switch parent, family accounts)
      ],
      child: MaterialApp(
        title: 'Loco App',
        debugShowCheckedModeBanner: false,
        themeMode: ThemeMode.system,

        // 🌞 Light Theme
        theme: ThemeData(
          brightness: Brightness.light,
          colorScheme: ColorScheme.fromSeed(
            seedColor: kSeedBlue,
            brightness: Brightness.light,
          ),
          scaffoldBackgroundColor: Colors.white,
          appBarTheme: const AppBarTheme(
            backgroundColor: Colors.white,
            foregroundColor: Colors.black,
            elevation: 0,
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              backgroundColor: kSeedBlue,
              foregroundColor: Colors.white,
            ),
          ),
        ),

        // 🌙 Dark Theme
        darkTheme: ThemeData(
          brightness: Brightness.dark,
          colorScheme: ColorScheme.fromSeed(
            seedColor: kSeedBlue,
            brightness: Brightness.dark,
          ),
          scaffoldBackgroundColor: const Color(0xFF121212),
          appBarTheme: const AppBarTheme(
            backgroundColor: const Color(0xFF121212),
            foregroundColor: Colors.white,
            elevation: 0,
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              backgroundColor: kSeedBlue,
              foregroundColor: Colors.white,
            ),
          ),
        ),

        // ✅ AUTH HANDLING
        home: const AuthGate(),
      ),
    );
  }
}