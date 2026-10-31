import 'package:flutter/material.dart';
import '../widgets/admin_shell.dart';
import '../widgets/app_ui.dart';
import '../widgets/sidebar.dart';

class WeatherApiScreen extends StatelessWidget {
  const WeatherApiScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      current: AdminPage.weather,
      title: 'Weather API status',
      subtitle: 'Check the provider, review the last update and refresh areas.',
      builder: (context, profile) => const ComingSoonCard(pageName: 'Weather API status'),
    );
  }
}
