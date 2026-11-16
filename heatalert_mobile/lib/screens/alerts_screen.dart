import 'package:flutter/material.dart';

class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  static const Color creamBg = Color(0xFFFBF8F2);
  static const Color textDark = Color(0xFF1E1E1E);
  static const Color textMuted = Color(0xFF6B6661);
  static const Color borderSubtle = Color(0xFFEAE3D6);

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
                'Heat alerts',
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  color: textDark,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 18),

              // Filter Chips Container
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'RISK LEVELS',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textMuted),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 10,
                      children: [
                        _buildFilterPill('Caution', const Color(0xFFF4C414), const Color(0xFFFEF8DD), const Color(0xFF6C5200)),
                        _buildFilterPill('Extreme Caution', const Color(0xFFF39237), const Color(0xFFFDECDA), const Color(0xFF783900)),
                        _buildFilterPill('Danger', const Color(0xFFD62828), const Color(0xFFFCDDDC), const Color(0xFF781111)),
                        _buildFilterPill('Extreme Danger', const Color(0xFF5E1324), const Color(0xFFF5DEE3), const Color(0xFF420B17)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Today Section
              const Text(
                'Today',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: textDark),
              ),
              const SizedBox(height: 12),
              _buildAlertCard(
                icon: Icons.warning_amber_rounded,
                iconColor: const Color(0xFFD62828),
                iconBg: const Color(0xFFFDE8E8),
                badgeText: 'Danger',
                badgeBg: const Color(0xFFFCDDDC),
                badgeColor: const Color(0xFF781111),
                timeText: 'Today, 1:45 PM',
                description: 'Heat index reached Danger level.\nLimit outdoor activity.',
              ),
              const SizedBox(height: 12),
              _buildAlertCard(
                icon: Icons.thermostat_outlined,
                iconColor: const Color(0xFF8C7100),
                iconBg: const Color(0xFFFEF8DD),
                badgeText: 'Caution',
                badgeBg: const Color(0xFFFEF8DD),
                badgeColor: const Color(0xFF6C5200),
                timeText: 'Today, 11:10 AM',
                description: 'Stay hydrated and take breaks in\nshade.',
              ),
              const SizedBox(height: 24),

              // Yesterday Section
              const Text(
                'Yesterday',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: textDark),
              ),
              const SizedBox(height: 12),
              _buildAlertCard(
                icon: Icons.thermostat_outlined,
                iconColor: const Color(0xFFD35400),
                iconBg: const Color(0xFFFDECDA),
                badgeText: 'Extreme Caution',
                badgeBg: const Color(0xFFFDECDA),
                badgeColor: const Color(0xFF783900),
                timeText: 'Yesterday',
                description: 'Heat conditions may increase risk.',
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _buildFilterPill(String label, Color dotColor, Color pillBg, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: pillBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  static Widget _buildAlertCard({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String badgeText,
    required Color badgeBg,
    required Color badgeColor,
    required String timeText,
    required String description,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: iconColor, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        badgeText,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: badgeColor,
                        ),
                      ),
                    ),
                    Text(
                      timeText,
                      style: const TextStyle(fontSize: 12, color: textMuted, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  description,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textDark, height: 1.35),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}