import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'screens/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Supabase
  await Supabase.initialize(
    url: const String.fromEnvironment('SUPABASE_URL'),
    publishableKey:
        const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
  );

  // Initialize Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Request notification permission
  final messaging = FirebaseMessaging.instance;
  final settings = await messaging.requestPermission();

  debugPrint('FCM Permission: ${settings.authorizationStatus}');

  // Listen for device registration
  messaging.onRegistered.listen(
    (String installationId) {
      debugPrint('FCM Registration: SUCCESS ($installationId)');
    },
    onError: (Object error) {
      debugPrint('FCM Registration Error: $error');
    },
  );

  // Trigger registration
  try {
    await messaging.register();
  } catch (error) {
    debugPrint('FCM Registration Error: $error');
  }

  // Foreground notification listener
  FirebaseMessaging.onMessage.listen((RemoteMessage message) {
    debugPrint('FCM MESSAGE RECEIVED!');
    debugPrint('FCM TITLE: ${message.notification?.title}');
  });

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HeatAlert',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFC04000)),
        useMaterial3: true,
      ),
      home: const LoginScreen(),
    );
  }
}