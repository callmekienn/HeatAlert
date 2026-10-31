import 'package:flutter/material.dart';
import '../widgets/admin_shell.dart';
import '../widgets/app_ui.dart';
import '../widgets/sidebar.dart';

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      current: AdminPage.logs,
      title: 'Reports and logs',
      subtitle: 'Heat data logs, reports and activity logs.',
      builder: (context, profile) => const ComingSoonCard(pageName: 'Reports and logs'),
    );
  }
}
