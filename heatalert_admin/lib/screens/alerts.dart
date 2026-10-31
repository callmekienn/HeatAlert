import 'package:flutter/material.dart';
import '../widgets/admin_shell.dart';
import '../widgets/app_ui.dart';
import '../widgets/sidebar.dart';

class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      current: AdminPage.alerts,
      title: 'Alert Management',
      subtitle: 'Compose an alert, pick who gets it, then send now or schedule it.',
      builder: (context, profile) => const ComingSoonCard(pageName: 'Alert Management'),
    );
  }
}
