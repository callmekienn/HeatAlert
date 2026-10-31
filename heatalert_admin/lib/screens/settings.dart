import 'package:flutter/material.dart';
import '../widgets/admin_shell.dart';
import '../widgets/app_ui.dart';
import '../widgets/sidebar.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      current: AdminPage.settings,
      title: 'Settings',
      subtitle: 'Account and weather data settings.',
      builder: (context, profile) => const ComingSoonCard(pageName: 'Settings'),
    );
  }
}
