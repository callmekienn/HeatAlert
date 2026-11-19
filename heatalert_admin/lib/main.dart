import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/admin_login.dart';
import 'screens/dashboard.dart';
import 'widgets/app_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Supabase for HeatAlert Admin
  await Supabase.initialize(
    url: 'https://dlpefbttriapabcgjltv.supabase.co',
    publishableKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImRscGVmYnR0cmlhcGFiY2dqbHR2Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTI4NzUyNDUsImV4cCI6MjEwODQ1MTI0NX0.W9Sf3Qp3jj7gD22nLO8_S5rcGQRx_dfbVvDEzS4kCjc',
  );

  runApp(const HeatAlertAdminApp());
}

class HeatAlertAdminApp extends StatelessWidget {
  const HeatAlertAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Signed-in users go straight to the dashboard; the dashboard itself checks
    // that the account is an active Admin/Moderator.
    final signedIn = Supabase.instance.client.auth.currentSession != null;

    return MaterialApp(
      title: 'HeatAlert Admin',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: AppColors.accent),
        scaffoldBackgroundColor: AppColors.background,
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.accent,
            foregroundColor: Colors.white,
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
            textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
      ),
      home: signedIn ? const Dashboard() : const AdminLogin(),
    );
  }
}
