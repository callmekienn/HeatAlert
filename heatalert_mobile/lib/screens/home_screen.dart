import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/location_service.dart';
import '../services/weather_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const Color creamBg = Color(0xFFFBF8F2);
  static const Color primaryRust = Color(0xFFC04000);
  static const Color textDark = Color(0xFF1E1E1E);
  static const Color textMuted = Color(0xFF6B6661);
  static const Color cardBg = Colors.white;
  static const Color borderSubtle = Color(0xFFEAE3D6);

  // Dynamic state variables
  String _areaName = 'Valenzuela City';
  bool _isLoading = false;
  HeatData? _currentHeat;
  String _dataSource = 'live'; // live, cached, or demo
  String _lastUpdated = 'Updating...';

  @override
  void initState() {
    super.initState();
    _fetchLocationAndWeather();
  }

  Future<void> _fetchLocationAndWeather() async {
    setState(() => _isLoading = true);

    String resolvedArea = 'Valenzuela City';

    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user != null) {
        final profile = await Supabase.instance.client
            .from('profiles')
            .select('area_id, areas(name)')
            .eq('user_id', user.id)
            .maybeSingle();
        final areaObj = profile?['areas'];
        if (areaObj is Map && areaObj['name'] != null) {
          resolvedArea = areaObj['name'].toString();
        }
      }
    } catch (_) {}

    try {
      final LocationResult locResult = await LocationService.getAreaDetails().timeout(const Duration(seconds: 5));
      final detected = locResult.areaName.toLowerCase();
      if (locResult.isCovered && !detected.contains('mountain view') && !detected.contains('california')) {
        resolvedArea = locResult.areaName;
      }
    } catch (_) {}

    try {
      final HeatData weatherData = await WeatherService.fetchCurrentConditions(resolvedArea);
      final now = DateTime.now();
      final minuteFormatted = now.minute.toString().padLeft(2, '0');
      final period = now.hour >= 12 ? 'PM' : 'AM';
      final hour12 = now.hour > 12 ? now.hour - 12 : (now.hour == 0 ? 12 : now.hour);

      if (!mounted) return;
      setState(() {
        _areaName = resolvedArea;
        _currentHeat = weatherData;
        _dataSource = 'live';
        _lastUpdated = '$hour12:$minuteFormatted $period';
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      final cached = WeatherService.lastLiveData;
      setState(() {
        _currentHeat = cached ?? WeatherService.demoData();
        _dataSource = cached == null ? 'demo' : 'cached';
        _lastUpdated = cached == null
            ? 'Demo only'
            : 'Cached from ${WeatherService.lastLiveAt?.toLocal().toString().substring(0, 16) ?? 'previous session'}';
        _isLoading = false;
      });
    }
  }

  String _greetingText() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning!';
    if (hour < 18) return 'Good afternoon!';
    return 'Good evening!';
  }

  // Helper para sa kulay depende sa Risk Level
  Color _getRiskColor(String level) {
    switch (level.toUpperCase()) {
      case 'CAUTION':
        return const Color(0xFFF4C414);
      case 'EXTREME CAUTION':
        return const Color(0xFFF39237);
      case 'DANGER':
        return const Color(0xFFC62828);
      case 'EXTREME DANGER':
        return const Color(0xFF5E1324);
      default:
        return const Color(0xFFC62828);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_currentHeat == null) {
      return Scaffold(
        backgroundColor: creamBg,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off_outlined, size: 48, color: primaryRust),
                  const SizedBox(height: 12),
                  Text(_isLoading ? 'Loading current conditions...' :
                      'Live heat conditions are unavailable. Please retry.',
                      textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  if (_isLoading) const CircularProgressIndicator()
                  else FilledButton(
                    onPressed: _fetchLocationAndWeather,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final heat = _currentHeat!;
    final riskColor = _getRiskColor(heat.riskLevel);

    return Scaffold(
      backgroundColor: creamBg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              Text(
                _greetingText(),
                style: const TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  color: textDark,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 14),

              if (_dataSource != 'live') ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF1DB),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE0B773)),
                  ),
                  child: Text(
                    _dataSource == 'cached'
                        ? 'CACHED WEATHER — Last successful live reading; may be outdated. Do not rely on it for current heat safety.'
                        : 'DEMO DATA — Simulated heat readings for testing only. Live weather is unavailable. Do not use these values for safety decisions.',
                    style: const TextStyle(fontSize: 13, color: Color(0xFF6B4500)),
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Location chip
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: borderSubtle),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.location_on_outlined, size: 18, color: primaryRust),
                    const SizedBox(width: 6),
                    const Text(
                      'Current area: ',
                      style: TextStyle(color: textMuted, fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                    if (_isLoading)
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: primaryRust),
                      )
                    else
                      Text(
                        _areaName,
                        style: const TextStyle(
                          color: textDark,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Heat Index Card
              Container(
                padding: const EdgeInsets.all(22.0),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'HEAT INDEX',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: textMuted,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: riskColor,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.warning_rounded, color: Colors.white, size: 15),
                              const SizedBox(width: 6),
                              Text(
                                heat.riskLevel,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${heat.heatIndex}',
                          style: TextStyle(
                            fontSize: 76,
                            fontWeight: FontWeight.w900,
                            color: riskColor,
                            height: 1.0,
                          ),
                        ),
                        Text(
                          '°C',
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: riskColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      heat.description,
                      style: const TextStyle(
                        fontSize: 14,
                        color: textDark,
                        height: 1.45,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Multi-level severity segmented track
                    Row(
                      children: [
                        _buildTrackSegment('Caution', const Color(0xFFF4C414), heat.riskLevel == 'Caution'),
                        const SizedBox(width: 6),
                        _buildTrackSegment('Extreme\nCaution', const Color(0xFFF39237), heat.riskLevel == 'Extreme Caution'),
                        const SizedBox(width: 6),
                        _buildTrackSegment('Danger', const Color(0xFFC62828), heat.riskLevel == 'Danger'),
                        const SizedBox(width: 6),
                        _buildTrackSegment('Extreme\nDanger', const Color(0xFF5E1324), heat.riskLevel == 'Extreme Danger'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Dynamic Temperature and Humidity Tiles
              Row(
                children: [
                  Expanded(
                    child: _buildMetricTile(
                      icon: Icons.thermostat_outlined,
                      iconBg: const Color(0xFFFFECE5),
                      iconColor: const Color(0xFFD35400),
                      label: 'Temperature',
                      value: '${heat.temperature.toStringAsFixed(0)}°C',
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _buildMetricTile(
                      icon: Icons.water_drop_outlined,
                      iconBg: const Color(0xFFE4F3FA),
                      iconColor: const Color(0xFF2980B9),
                      label: 'Humidity',
                      value: '${heat.humidity.toStringAsFixed(0)}%',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // AI Safety Advice Box (Dynamic base sa heat.adviceList)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEEFD9),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFFFADDC1)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: primaryRust,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.lightbulb_outline, color: Colors.white, size: 20),
                        ),
                        const SizedBox(width: 12),
                        const Text(
                          'AI safety advice',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: textDark),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ...heat.adviceList.map((tip) => Padding(
                          padding: const EdgeInsets.only(bottom: 10.0),
                          child: _buildAdviceRow(tip),
                        )),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Refresh Conditions Trigger
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _dataSource == 'live' ? 'Last updated: $_lastUpdated' : _lastUpdated,
                    style: const TextStyle(color: textMuted, fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  OutlinedButton.icon(
                    onPressed: _isLoading ? null : _fetchLocationAndWeather,
                    icon: _isLoading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: primaryRust),
                          )
                        : const Icon(Icons.refresh, size: 18, color: primaryRust),
                    label: const Text(
                      'Refresh conditions',
                      style: TextStyle(color: primaryRust, fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: primaryRust, width: 2),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _buildTrackSegment(String label, Color color, bool isActive) {
    return Expanded(
      child: Column(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              Container(
                height: 8,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              if (isActive)
                Container(
                  width: 15,
                  height: 15,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: textDark, width: 3.5),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: textMuted,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }

  static Widget _buildMetricTile({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: borderSubtle),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: textMuted, fontSize: 12, fontWeight: FontWeight.w500)),
              const SizedBox(height: 2),
              Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: textDark)),
            ],
          ),
        ],
      ),
    );
  }

  static Widget _buildAdviceRow(String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.check, size: 18, color: Color(0xFFC62828)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: textDark, height: 1.3),
          ),
        ),
      ],
    );
  }
}