import 'package:flutter/material.dart';
import '../services/location_service.dart';
import '../services/reminder_service.dart';
import '../services/weather_service.dart';

class SafeHoursScreen extends StatefulWidget {
  const SafeHoursScreen({super.key});

  @override
  State<SafeHoursScreen> createState() => _SafeHoursScreenState();
}

class _SafeHoursScreenState extends State<SafeHoursScreen> {
  static const Color creamBg = Color(0xFFFBF8F2);
  static const Color cardBg = Colors.white;
  static const Color textDark = Color(0xFF1E1E1E);
  static const Color textMuted = Color(0xFF6B6661);
  static const Color borderSubtle = Color(0xFFEAE3D6);

  static const Color yellowCaution = Color(0xFFF4C414);
  static const Color orangeCaution = Color(0xFFF39237);
  static const Color redDanger = Color(0xFFD62828);
  static const Color extremeDanger = Color(0xFF5E1324);
  static const Color greenSafe = Color(0xFF1B994A);

  bool _isLoading = true;
  HeatData? _heatData = WeatherService.demoData();
  String _dataSource = 'demo'; // live, cached, or demo
  String _safeBeforeLabel = 'Before 9:00 AM';
  String _safeAfterLabel = 'After 5:00 PM';

  @override
  void initState() {
    super.initState();
    _loadForecastAndWindow();
  }

  String _formatSqlTimeTo12Hr(String sqlTime) {
    final parts = sqlTime.split(':');
    if (parts.length < 2) return sqlTime;
    final h = int.tryParse(parts[0]) ?? 7;
    final m = (int.tryParse(parts[1]) ?? 0).toString().padLeft(2, '0');
    final period = h >= 12 ? 'PM' : 'AM';
    final hour12 = h > 12 ? h - 12 : (h == 0 ? 12 : h);
    return '$hour12:$m $period';
  }

  Future<void> _loadForecastAndWindow() async {
    String area = 'Meycauayan, Bulacan';
    try {
      final loc = await LocationService.getAreaDetails().timeout(const Duration(seconds: 6));
      area = loc.areaName;
    } catch (_) {}

    try {
      final data = await WeatherService.fetchCurrentConditions(area);
      if (!mounted) return;
      final hasForecast = data.hourlyForecast.isNotEmpty;
      final chosen = hasForecast ? data : WeatherService.demoData();
      setState(() {
        _heatData = chosen;
        _dataSource = hasForecast ? 'live' : 'demo';
        _safeBeforeLabel = 'Before ${_formatSqlTimeTo12Hr(chosen.safeStartTime)}';
        _safeAfterLabel = 'After ${_formatSqlTimeTo12Hr(chosen.safeEndTime)}';
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      final cached = WeatherService.lastLiveData;
      final hasCachedForecast = cached != null && cached.hourlyForecast.isNotEmpty;
      final chosen = hasCachedForecast ? cached : WeatherService.demoData();
      setState(() {
        _heatData = chosen;
        _dataSource = hasCachedForecast ? 'cached' : 'demo';
        _safeBeforeLabel = 'Before ${_formatSqlTimeTo12Hr(chosen.safeStartTime)}';
        _safeAfterLabel = 'After ${_formatSqlTimeTo12Hr(chosen.safeEndTime)}';
        _isLoading = false;
      });
    }
  }

  Color _colorForRisk(String riskLevel) {
    switch (riskLevel) {
      case 'Caution':
        return yellowCaution;
      case 'Extreme Caution':
        return orangeCaution;
      case 'Danger':
        return redDanger;
      case 'Extreme Danger':
        return extremeDanger;
      default:
        return yellowCaution;
    }
  }

  double _factorForHeatIndex(int hi) {
    final normalized = (hi - 25) / 30.0;
    return normalized.clamp(0.25, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    if (_heatData == null || _heatData!.hourlyForecast.isEmpty) {
      return Scaffold(
        backgroundColor: creamBg,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_outlined, size: 48),
                const SizedBox(height: 14),
                Text(_isLoading ? 'Loading forecast...' :
                  'Hourly heat forecast is unavailable. Please retry.',
                  textAlign: TextAlign.center),
                const SizedBox(height: 12),
                if (_isLoading) const CircularProgressIndicator()
                else FilledButton(
                  onPressed: _loadForecastAndWindow,
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final points = _heatData!.hourlyForecast;

    return Scaffold(
      backgroundColor: creamBg,
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: Color(0xFFC04000)))
            : SingleChildScrollView(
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

                    if (_dataSource != 'live') ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF1DB),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE0B773)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _dataSource == 'cached'
                                  ? 'CACHED FORECAST — Previous live forecast; may be outdated.'
                                  : 'DEMO FORECAST — Sample hourly values only, not a live forecast or safety recommendation.',
                              style: const TextStyle(
                                fontSize: 13, color: Color(0xFF6B4500),
                              ),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              onPressed: _isLoading ? null : _loadForecastAndWindow,
                              icon: const Icon(Icons.refresh, size: 18),
                              label: const Text('Retry live forecast'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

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
                          ...points.asMap().entries.map((entry) {
                            final pt = entry.value;
                            final isLast = entry.key == points.length - 1;
                            return Padding(
                              padding: EdgeInsets.only(bottom: isLast ? 0 : 18),
                              child: _buildForecastRow(
                                pt.timeLabel,
                                _factorForHeatIndex(pt.heatIndex),
                                _colorForRisk(pt.riskLevel),
                                '${pt.heatIndex}°C',
                                pt.riskLevel.replaceAll(' ', '\n'),
                              ),
                            );
                          }),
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
                            'Suggested lower-exposure hours',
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
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              _buildSafeTag(_safeBeforeLabel),
                              _buildSafeTag(_safeAfterLabel),
                            ],
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'These hours are estimates, not a guarantee of safety. Check live conditions before going out.',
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