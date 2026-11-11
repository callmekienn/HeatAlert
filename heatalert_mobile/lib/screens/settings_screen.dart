import '../services/reminder_service.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'login_screen.dart';


class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const Color creamBg = Color(0xFFFBF8F2);
  static const Color primaryRust = Color(0xFFC04000);
  static const Color textDark = Color(0xFF1E1E1E);
  static const Color textMuted = Color(0xFF6B6661);
  static const Color borderSubtle = Color(0xFFEAE3D6);

  bool _locationAccess = true;
  bool _pushNotifications = true;
  bool _smsAlerts = false;
  int _selectedInterval = ReminderService().intervalMinutes.value;

  void _handleLogout(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Log out', style: TextStyle(fontWeight: FontWeight.bold, color: textDark)),
        content: const Text('Are you sure you want to log out?', style: TextStyle(color: textMuted)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: textMuted)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await Supabase.instance.client.auth.signOut();
              if (!context.mounted) return;
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (context) => const LoginScreen()),
                (route) => false,
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryRust,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Log out', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
  void _showIntervalPicker() {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      final options = [30, 45, 60, 90, 120];
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Select Hydration Reminder Interval',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: textDark),
              ),
              const SizedBox(height: 12),
              ...options.map((mins) => ListTile(
                    title: Text('Every $mins minutes', style: const TextStyle(fontWeight: FontWeight.w600)),
                    trailing: _selectedInterval == mins
                        ? const Icon(Icons.check, color: primaryRust)
                        : null,
                    onTap: () {
                      setState(() {
                        _selectedInterval = mins;
                      });
                      ReminderService().updateInterval(mins);
                      Navigator.pop(ctx);
                    },
                  )),
            ],
          ),
        ),
      );
    },
  );
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: creamBg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              const Text(
                'Preferences',
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  color: textDark,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 18),

              // NOTIFICATIONS & LOCATION
              const Text(
                'NOTIFICATIONS & LOCATION',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textMuted),
              ),
              const SizedBox(height: 10),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: borderSubtle),
                ),
                child: Column(
                  children: [
                    _buildSwitchTile(
                      icon: Icons.location_on_outlined,
                      title: 'Location access',
                      subtitle: 'Used to get local heat conditions',
                      value: _locationAccess,
                      onChanged: (val) => setState(() => _locationAccess = val),
                    ),
                    const Divider(height: 1, indent: 56, color: Color(0xFFF3EDE2)),
                    _buildSwitchTile(
                      icon: Icons.notifications_none_outlined,
                      title: 'Push notifications',
                      subtitle: null,
                      value: _pushNotifications,
                      onChanged: (val) => setState(() => _pushNotifications = val),
                    ),
                    const Divider(height: 1, indent: 56, color: Color(0xFFF3EDE2)),
                    _buildSwitchTile(
                      icon: Icons.stay_current_portrait_outlined,
                      title: 'SMS heat alerts',
                      subtitle: null,
                      value: _smsAlerts,
                      onChanged: (val) => setState(() => _smsAlerts = val),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // SCHEDULE & REMINDERS
              const Text(
                'SCHEDULE & REMINDERS',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textMuted),
              ),
              const SizedBox(height: 10),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: borderSubtle),
                ),
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.access_time, color: primaryRust),
                      title: const Text('Daily schedule', style: TextStyle(fontWeight: FontWeight.w700, color: textDark)),
                      subtitle: const Text('7:00 AM – 6:00 PM', style: TextStyle(color: textMuted)),
                      trailing: const Icon(Icons.chevron_right, color: textMuted),
                      onTap: () {},
                    ),
                    const Divider(height: 1, indent: 56, color: Color(0xFFF3EDE2)),
                    ListTile(
                      leading: const Icon(Icons.water_drop_outlined, color: Color(0xFF2980B9)),
                      title: const Text('Hydration reminder interval', style: TextStyle(fontWeight: FontWeight.w700, color: textDark)),
                      subtitle: Text('Every $_selectedInterval min', style: const TextStyle(color: textMuted)),
                      trailing: const Icon(Icons.keyboard_arrow_down, color: textMuted),
                      onTap: _showIntervalPicker,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // YOUR PROFILE
              const Text(
                'YOUR PROFILE',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textMuted),
              ),
              const SizedBox(height: 10),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: borderSubtle),
                ),
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.person_outline, color: primaryRust),
                      title: const Text('User type', style: TextStyle(fontWeight: FontWeight.w700, color: textDark)),
                      subtitle: const Text('Student', style: TextStyle(color: textMuted)),
                      trailing: const Icon(Icons.keyboard_arrow_down, color: textMuted),
                      onTap: () {},
                    ),
                    const Divider(height: 1, indent: 56, color: Color(0xFFF3EDE2)),
                    const ListTile(
                      title: Text('Mobile number', style: TextStyle(fontWeight: FontWeight.w700, color: textDark)),
                      trailing: Text('09XX XXX XXXX', style: TextStyle(color: textMuted, fontSize: 14)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Save settings button (Solid Rust)
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Settings saved successfully!')),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryRust,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: const Text(
                    'Save settings',
                    style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Log out button (Soft Red Outline)
              SizedBox(
                width: double.infinity,
                height: 54,
                child: OutlinedButton.icon(
                  onPressed: () => _handleLogout(context),
                  icon: const Icon(Icons.logout_rounded, color: primaryRust, size: 20),
                  label: const Text(
                    'Log out',
                    style: TextStyle(color: primaryRust, fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFFF8BDBA), width: 1.5),
                    backgroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSwitchTile({
    required IconData icon,
    required String title,
    required String? subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile(
      secondary: Icon(icon, color: primaryRust),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, color: textDark, fontSize: 15)),
      subtitle: subtitle != null ? Text(subtitle, style: const TextStyle(color: textMuted, fontSize: 13)) : null,
      value: value,
      activeThumbColor: primaryRust,
      activeTrackColor: const Color(0xFFFDE8D7),
      onChanged: onChanged,
    );
  }
}