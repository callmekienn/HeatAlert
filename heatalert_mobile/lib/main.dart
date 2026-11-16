import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'screens/login_screen.dart';
import 'screens/main_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Supabase gamit ang publishableKey
  await Supabase.initialize(
    url: 'https://dlpefbttriapabcgjltv.supabase.co',
    publishableKey:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImRscGVmYnR0cmlhcGFiY2dqbHR2Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTI4NzUyNDUsImV4cCI6MjEwODQ1MTI0NX0.W9Sf3Qp3jj7gD22nLO8_S5rcGQRx_dfbVvDEzS4kCjc',
  );

  // Initialize Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Request notification permission
  final messaging = FirebaseMessaging.instance;
  final settings = await messaging.requestPermission();
  debugPrint('FCM Permission: ${settings.authorizationStatus}');

  // Device registration listener para sa bagong FCM version
  messaging.onRegistered.listen(
    (String installationId) {
      debugPrint('FCM Registration: SUCCESS ($installationId)');
    },
    onError: (Object error) {
      debugPrint('FCM Registration Error: $error');
    },
  );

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

// Supabase Flutter handles the authentication callback from the Android deep
// link. This gate updates the app when that callback creates a session.
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;
    return StreamBuilder<AuthState>(
      stream: auth.onAuthStateChange,
      builder: (context, snapshot) {
        final signedIn = auth.currentSession != null;
        return MaterialApp(
          // Rebuild Navigator when authentication switches between states.
          key: ValueKey(signedIn),
          title: 'HeatAlert',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFFC04000),
            ),
            useMaterial3: true,
          ),
          home: signedIn ? const MainScreen() : const LoginScreen(),
        );
      },
    );
  }
}
