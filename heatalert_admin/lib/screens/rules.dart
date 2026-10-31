import 'package:flutter/material.dart';
import '../widgets/admin_shell.dart';
import '../widgets/app_ui.dart';
import '../widgets/sidebar.dart';

class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      current: AdminPage.rules,
      title: 'Recommendation rules',
      subtitle: 'Hydration and safe-hour rules used for each user type.',
      adminOnly: true,
      builder: (context, profile) => const ComingSoonCard(pageName: 'Recommendation rules'),
    );
  }
}
