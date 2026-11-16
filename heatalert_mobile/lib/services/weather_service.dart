class HeatData {
  final double temperature;
  final double humidity;
  final int heatIndex;
  final String riskLevel; // Caution, Extreme Caution, Danger, Extreme Danger
  final String description;
  final List<String> adviceList;

  HeatData({
    required this.temperature,
    required this.humidity,
    required this.heatIndex,
    required this.riskLevel,
    required this.description,
    required this.adviceList,
  });
}

class WeatherService {
  /// Kinakalkula ang Heat Index at dynamic advice base sa PAGASA ranges
  static HeatData calculateHeatIndex({
    required double tempC,
    required double humidity,
  }) {
    double hi = -8.78469475556 +
        1.61139411 * tempC +
        2.33854883889 * humidity -
        0.14611605 * tempC * humidity -
        0.012308094 * (tempC * tempC) -
        0.0164248277778 * (humidity * humidity) +
        0.002211732 * (tempC * tempC) * humidity +
        0.00072546 * tempC * (humidity * humidity) -
        0.000003582 * (tempC * tempC) * (humidity * humidity);

    int roundedHI = hi.round();

    String level;
    String desc;
    List<String> advice;

    if (roundedHI < 33) {
      level = 'CAUTION';
      desc = 'Fatigue is possible with prolonged exposure and activity.';
      advice = [
        'Drink water regularly even before feeling thirsty.',
        'Wear lightweight and light-colored clothing.',
        'Take brief shade breaks during outdoor activities.',
      ];
    } else if (roundedHI <= 41) {
      level = 'EXTREME CAUTION';
      desc = 'Heat stroke, heat cramps, and heat exhaustion are possible with continued activity.';
      advice = [
        'Drink water or electrolyte-rich drinks every 20-30 minutes.',
        'Limit direct sun exposure between 10:00 AM and 4:00 PM.',
        'Rest frequently in cool or shaded areas.',
      ];
    } else if (roundedHI <= 51) {
      level = 'DANGER';
      desc = 'Heat cramps and heat exhaustion are likely. Heat stroke is possible with continued exposure.';
      advice = [
        'Drink water regularly (at least 1 glass every 15-20 minutes).',
        'Reduce strenuous outdoor activity during peak heat.',
        'Move indoors or seek air-conditioned spaces immediately.',
      ];
    } else {
      level = 'EXTREME DANGER';
      desc = 'Heat stroke is imminent. Outdoor activities should be suspended.';
      advice = [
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
      adviceList: advice,
    );
  }

  static Future<HeatData> fetchCurrentConditions(String areaName) async {
    await Future.delayed(const Duration(milliseconds: 600));
    // Default readings para sa Meycauayan (35°C, 62% humidity = 46°C Danger)
    return calculateHeatIndex(tempC: 35.0, humidity: 62.0);
  }
}