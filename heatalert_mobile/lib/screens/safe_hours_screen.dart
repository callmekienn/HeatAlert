import '../services/reminder_service.dart';
import 'package:flutter/material.dart';

class SafeHoursScreen extends StatelessWidget {
  const SafeHoursScreen({super.key});

  static const Color creamBg = Color(0xFFFBF8F2);
  static const Color cardBg = Colors.white;
  static const Color textDark = Color(0xFF1E1E1E);
  static const Color textMuted = Color(0xFF6B6661);
  static const Color borderSubtle = Color(0xFFEAE3D6);

  static const Color yellowCaution = Color(0xFFF4C414);
  static const Color orangeCaution = Color(0xFFF39237);
  static const Color redDanger = Color(0xFFD62828);
  static const Color greenSafe = Color(0xFF1B994A);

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
                'Plan your day safely',
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  color: textDark,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 18),

              // Hourly Forecast Card
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Hourly heat forecast',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: textDark),
                    ),
                    const SizedBox(height: 20),
                    _buildForecastRow('9 AM', 0.40, yellowCaution, '32°C', 'Caution'),
                    const SizedBox(height: 18),
                    _buildForecastRow('11 AM', 0.60, orangeCaution, '36°C', 'Extreme\nCaution'),
                    const SizedBox(height: 18),
                    _buildForecastRow('1 PM', 0.90, redDanger, '44°C', 'Danger'),
                    const SizedBox(height: 18),
                    _buildForecastRow('3 PM', 0.93, redDanger, '45°C', 'Danger'),
                    const SizedBox(height: 18),
                    _buildForecastRow('5 PM', 0.35, yellowCaution, '31°C', 'Caution'),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Safer Outdoor Window Card
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Safer outdoor window',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: textDark),
                    ),
                    const SizedBox(height: 16),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Row(
                        children: [
                          Expanded(flex: 3, child: Container(height: 14, color: greenSafe)),
                          Expanded(flex: 8, child: Container(height: 14, color: const Color(0xFFF7B163))),
                          Expanded(flex: 3, child: Container(height: 14, color: greenSafe)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('6 AM', style: TextStyle(color: textMuted, fontSize: 12, fontWeight: FontWeight.w600)),
                        Text('9 AM', style: TextStyle(color: textMuted, fontSize: 12, fontWeight: FontWeight.w600)),
                        Text('5 PM', style: TextStyle(color: textMuted, fontSize: 12, fontWeight: FontWeight.w600)),
                        Text('8 PM', style: TextStyle(color: textMuted, fontSize: 12, fontWeight: FontWeight.w600)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        _buildSafeTag('Before 9:00 AM'),
                        const SizedBox(width: 10),
                        _buildSafeTag('After 5:00 PM'),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Check current conditions before going out.',
                      style: TextStyle(color: textMuted, fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Hydration Reminders Card
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE4F3FA),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(Icons.water_drop_outlined, color: Color(0xFF2980B9), size: 22),
                        ),
                        const SizedBox(width: 12),
                        const Text(
                          'Hydration reminders',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: textDark),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    ValueListenableBuilder<int>(
  valueListenable: ReminderService().intervalMinutes,
  builder: (context, interval, _) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        const Text(
          'Next reminder ',
          style: TextStyle(color: textMuted, fontSize: 14, fontWeight: FontWeight.w500),
        ),
        Text(
          ReminderService().getNextReminderTime(),
          style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: textDark),
        ),
      ],
    );
  },
),
                    const SizedBox(height: 10),
                    const Text(
                      'Drink water regularly; adjust to your activity.',
                      style: TextStyle(color: textMuted, fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _buildForecastRow(String time, double factor, Color color, String temp, String status) {
    return Row(
      children: [
        SizedBox(
          width: 50,
          child: Text(
            time,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: textDark),
          ),
        ),
        Expanded(
          child: Stack(
            children: [
              Container(
                height: 12,
                decoration: BoxDecoration(
                  color: const Color(0xFFF3EDE2),
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              FractionallySizedBox(
                widthFactor: factor,
                child: Container(
                  height: 12,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        SizedBox(
          width: 80,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                temp,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: textDark),
              ),
              Text(
                status,
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: textDark, height: 1.1),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static Widget _buildSafeTag(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFE5F7EE),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.access_time, size: 16, color: greenSafe),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: greenSafe),
          ),
        ],
      ),
    );
  }
}