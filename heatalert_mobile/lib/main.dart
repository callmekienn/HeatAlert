import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'services/notification_service.dart';
import 'screens/login_screen.dart';
import 'screens/main_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://dlpefbttriapabcgjltv.supabase.co',
    publishableKey:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImRscGVmYnR0cmlhcGFiY2dqbHR2Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTI4NzUyNDUsImV4cCI6MjEwODQ1MTI0NX0.W9Sf3Qp3jj7gD22nLO8_S5rcGQRx_dfbVvDEzS4kCjc',
  );

  // Display the Login/Home UI before nonessential notification work.
  // Firebase and FCM initialization must not block first frame rendering.
  runApp(const MyApp());
  unawaited(_initializeNotifications());
}


Future<void> _initializeNotifications() async {
  try {
    // Allow Flutter to draw its first frame before native plugin setup.
    await WidgetsBinding.instance.endOfFrame;
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ).timeout(const Duration(seconds: 12));
    await NotificationService().initialize();
  } catch (error) {
    debugPrint('Notification setup unavailable: $error');
    // Login and regular app navigation must remain usable offline.
  }
}

// Restore a verified Supabase session when the email callback opens the app.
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
          // Switch the route tree when the verification callback signs in.
          key: ValueKey(signedIn),
          navigatorKey: NotificationService.navigatorKey,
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
