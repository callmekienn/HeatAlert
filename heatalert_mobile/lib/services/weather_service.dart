import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

class HourlyForecastPoint {
  final String timeLabel;
  final int heatIndex;
  final String riskLevel;

  HourlyForecastPoint({
    required this.timeLabel,
    required this.heatIndex,
    required this.riskLevel,
  });
}

class HeatData {
  final double temperature;
  final double humidity;
  final int heatIndex;
  final String riskLevel;
  final String description;
  final List<String> adviceList;
  final List<HourlyForecastPoint> hourlyForecast;
  final String safeStartTime;
  final String safeEndTime;

  HeatData({
    required this.temperature,
    required this.humidity,
    required this.heatIndex,
    required this.riskLevel,
    required this.description,
    required this.adviceList,
    this.hourlyForecast = const [],
    this.safeStartTime = '06:00:00',
    this.safeEndTime = '17:00:00',
  });
}

class WeatherService {
  static final SupabaseClient _supabase = Supabase.instance.client;
  static const String _functionsBaseUrl =
      'https://dlpefbttriapabcgjltv.supabase.co/functions/v1';

  static HeatData? lastLiveData;
  static DateTime? lastLiveAt;

  static HeatData demoData() => calculateHeatIndex(
        tempC: 35.0,
        humidity: 62.0,
        hourlyForecast: [
          HourlyForecastPoint(timeLabel: '9 AM', heatIndex: 32, riskLevel: 'Caution'),
          HourlyForecastPoint(timeLabel: '11 AM', heatIndex: 36, riskLevel: 'Extreme Caution'),
          HourlyForecastPoint(timeLabel: '1 PM', heatIndex: 44, riskLevel: 'Danger'),
          HourlyForecastPoint(timeLabel: '3 PM', heatIndex: 45, riskLevel: 'Danger'),
          HourlyForecastPoint(timeLabel: '5 PM', heatIndex: 31, riskLevel: 'Caution'),
        ],
        safeStartTime: '09:00:00',
        safeEndTime: '17:00:00',
      );

  static int computeRawHeatIndex(double tempC, double humidity) {
    final double hi = -8.78469475556 +
        1.61139411 * tempC +
        2.33854883889 * humidity -
        0.14611605 * tempC * humidity -
        0.012308094 * (tempC * tempC) -
        0.0164248277778 * (humidity * humidity) +
        0.002211732 * (tempC * tempC) * humidity +
        0.00072546 * tempC * (humidity * humidity) -
        0.000003582 * (tempC * tempC) * (humidity * humidity);
    return hi.round();
  }

  static String classifyRiskLevel(int roundedHI) {
    if (roundedHI < 33) return 'Caution';
    if (roundedHI <= 41) return 'Extreme Caution';
    if (roundedHI <= 51) return 'Danger';
    return 'Extreme Danger';
  }

  static HeatData calculateHeatIndex({
    required double tempC,
    required double humidity,
    List<String>? customAdvice,
    List<HourlyForecastPoint> hourlyForecast = const [],
    String safeStartTime = '06:00:00',
    String safeEndTime = '17:00:00',
  }) {
    final int roundedHI = computeRawHeatIndex(tempC, humidity);
    final String level = classifyRiskLevel(roundedHI);

    String desc;
    List<String> fallbackAdvice;

    switch (level) {
      case 'Caution':
        desc = 'Fatigue is possible with prolonged exposure and activity.';
        fallbackAdvice = [
          'Drink water regularly even before feeling thirsty.',
          'Wear lightweight and light-colored clothing.',
          'Take brief shade breaks during outdoor activities.',
        ];
        break;
      case 'Extreme Caution':
        desc = 'Heat stroke, heat cramps, and heat exhaustion are possible with continued activity.';
        fallbackAdvice = [
          'Drink water or electrolyte-rich drinks every 20-30 minutes.',
          'Limit direct sun exposure between 10:00 AM and 4:00 PM.',
          'Rest frequently in cool or shaded areas.',
        ];
        break;
      case 'Danger':
        desc = 'Heat cramps and heat exhaustion are likely. Heat stroke is possible with continued exposure.';
        fallbackAdvice = [
          'Drink water regularly (at least 1 glass every 15-20 minutes).',
          'Reduce strenuous outdoor activity during peak heat.',
          'Move indoors or seek air-conditioned spaces immediately.',
        ];
        break;
      default:
        desc = 'Heat stroke is imminent. Outdoor activities should be suspended.';
        fallbackAdvice = [
          'Suspend all outdoor physical activities immediately.',
          'Stay indoors in well-ventilated or air-conditioned rooms.',
          'Continuously hydrate with water and electrolytes.',
          'Watch for symptoms of heat stroke (dizziness, nausea, rapid pulse).',
        ];
    }

    return HeatData(
      temperature: tempC,
      humidity: humidity,
      heatIndex: roundedHI,
      riskLevel: level,
      description: desc,
      adviceList: (customAdvice != null && customAdvice.isNotEmpty) ? customAdvice : fallbackAdvice,
      hourlyForecast: hourlyForecast,
      safeStartTime: safeStartTime,
      safeEndTime: safeEndTime,
    );
  }

  static Future<HeatData> fetchCurrentConditions(String areaName) async {
    double lat = 14.7011;
    double lon = 120.9830;
    int areaId = 1;
    String resolvedAreaName = areaName;

    try {
      final cityKeyword = areaName.split(',').first.trim();
      final areaRow = await _supabase
          .from('areas')
          .select()
          .ilike('name', '%$cityKeyword%')
          .limit(1)
          .maybeSingle();

      if (areaRow != null) {
        if (areaRow['area_id'] != null) areaId = areaRow['area_id'] as int;
        if (areaRow['name'] != null) resolvedAreaName = areaRow['name'] as String;
        if (areaRow['latitude'] != null) lat = (areaRow['latitude'] as num).toDouble();
        if (areaRow['longitude'] != null) lon = (areaRow['longitude'] as num).toDouble();
      } else {
        final firstArea = await _supabase.from('areas').select().limit(1).maybeSingle();
        if (firstArea != null && firstArea['area_id'] != null) {
          areaId = firstArea['area_id'] as int;
          resolvedAreaName = (firstArea['name'] as String?) ?? areaName;
        }
      }
    } catch (_) {}

    String userType = 'Student';
    try {
      final user = _supabase.auth.currentUser;
      if (user != null) {
        final profile = await _supabase
            .from('profiles')
            .select('user_type')
            .eq('user_id', user.id)
            .maybeSingle();
        if (profile != null && profile['user_type'] != null) {
          userType = profile['user_type'] as String;
        }
      }
    } catch (_) {}

    double? tempC;
    double? humidity;
    double? backendHeatIndex;
    String? backendRiskLevel;

    try {
      final weatherRes = await http
          .post(
            Uri.parse('$_functionsBaseUrl/weather-check'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'area_id': areaId}),
          )
          .timeout(const Duration(seconds: 10));

      if (weatherRes.statusCode == 200) {
        final decoded = jsonDecode(weatherRes.body) as Map<String, dynamic>;
        final dataList = decoded['data'] as List<dynamic>?;
        if (decoded['success'] == true && dataList != null && dataList.isNotEmpty) {
          final item = dataList.first as Map<String, dynamic>;
          tempC = (item['temperature'] as num).toDouble();
          humidity = (item['humidity'] as num).toDouble();
          backendHeatIndex = (item['heat_index'] as num).toDouble();
          backendRiskLevel = item['risk_level'] as String?;
        }
      }
    } catch (_) {}

    if (tempC == null || humidity == null) {
      throw StateError('Live weather unavailable. Please retry when connected.');
    }

    final List<HourlyForecastPoint> hourlyPoints = [];
    try {
      final uri = Uri.parse(
        'https://api.open-meteo.com/v1/forecast'
        '?latitude=$lat&longitude=$lon'
        '&hourly=temperature_2m,relative_humidity_2m'
        '&timezone=Asia%2FManila&forecast_days=1',
      );
      final response = await http.get(uri).timeout(const Duration(seconds: 6));
      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        final hourly = json['hourly'] as Map<String, dynamic>?;
        if (hourly != null) {
          final times = List<String>.from(hourly['time'] as List);
          final temps = List<num>.from(hourly['temperature_2m'] as List);
          final hums = List<num>.from(hourly['relative_humidity_2m'] as List);
          const targetHours = {
            9: '9 AM',
            11: '11 AM',
            13: '1 PM',
            15: '3 PM',
            17: '5 PM',
          };
          for (int i = 0; i < times.length; i++) {
            final dt = DateTime.tryParse(times[i]);
            if (dt != null && targetHours.containsKey(dt.hour)) {
              final hi = computeRawHeatIndex(temps[i].toDouble(), hums[i].toDouble());
              hourlyPoints.add(
                HourlyForecastPoint(
                  timeLabel: targetHours[dt.hour]!,
                  heatIndex: hi,
                  riskLevel: classifyRiskLevel(hi),
                ),
              );
            }
          }
        }
      }
    } catch (_) {}

    final int effectiveHI = backendHeatIndex?.round() ?? computeRawHeatIndex(tempC, humidity);
    final String riskLevel = backendRiskLevel ?? classifyRiskLevel(effectiveHI);

    List<String>? backendAdvice;
    String safeStart = '06:00:00';
    String safeEnd = '17:00:00';

    try {
      final recRes = await http
          .post(
            Uri.parse('$_functionsBaseUrl/generate-recommendation'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'user_type': userType,
              'risk_level': riskLevel,
              'heat_index': backendHeatIndex ?? effectiveHI.toDouble(),
              'area_name': resolvedAreaName,
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (recRes.statusCode == 200) {
        final recDecoded = jsonDecode(recRes.body) as Map<String, dynamic>;
        final recData = recDecoded['data'] as Map<String, dynamic>?;
        if (recDecoded['success'] == true && recData != null) {
          final rawAdvice = (recData['advice'] as String?) ?? '';
          if (rawAdvice.isNotEmpty) {
            backendAdvice = rawAdvice
                .split(RegExp(r'\n|\.(?=\s+[A-Z])'))
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .map((s) => s.endsWith('.') ? s : '$s.')
                .toList();
          }
          if (recData['safe_start_time'] != null) {
            safeStart = recData['safe_start_time'].toString();
          }
          if (recData['safe_end_time'] != null) {
            safeEnd = recData['safe_end_time'].toString();
          }
        }
      }
    } catch (_) {}

    final baseData = calculateHeatIndex(
      tempC: tempC,
      humidity: humidity,
      customAdvice: backendAdvice,
      hourlyForecast: hourlyPoints,
      safeStartTime: safeStart,
      safeEndTime: safeEnd,
    );

    final liveData = HeatData(
      temperature: baseData.temperature,
      humidity: baseData.humidity,
      heatIndex: effectiveHI,
      riskLevel: riskLevel,
      description: baseData.description,
      adviceList: baseData.adviceList,
      hourlyForecast: baseData.hourlyForecast,
      safeStartTime: baseData.safeStartTime,
      safeEndTime: baseData.safeEndTime,
    );

    lastLiveData = liveData;
    lastLiveAt = DateTime.now();
    return liveData;
  }
}