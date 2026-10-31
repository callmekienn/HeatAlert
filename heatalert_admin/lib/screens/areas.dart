import 'package:flutter/material.dart';
import '../widgets/admin_shell.dart';
import '../widgets/app_ui.dart';
import '../widgets/sidebar.dart';

class AreasScreen extends StatelessWidget {
  const AreasScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      current: AdminPage.areas,
      title: 'Area Management',
      subtitle: 'Covered areas used for weather caching.',
      adminOnly: true,
      builder: (context, profile) => const ComingSoonCard(pageName: 'Area Management'),
    );
  }
}
