import 'package:flutter/material.dart';
import '../widgets/admin_shell.dart';
import '../widgets/app_ui.dart';
import '../widgets/sidebar.dart';

class ThresholdsScreen extends StatelessWidget {
  const ThresholdsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      current: AdminPage.thresholds,
      title: 'Heat Thresholds',
      subtitle: 'Use official PAGASA guidance when setting thresholds.',
      adminOnly: true,
      builder: (context, profile) => const ComingSoonCard(pageName: 'Heat Thresholds'),
    );
  }
}
