export interface ThresholdRow {
  risk_level: "Caution" | "Extreme Caution" | "Danger" | "Extreme Danger";
  min_heat_index: number;
  max_heat_index: number | null;
  description: string;
}

/**
 * Computes Heat Index in Celsius using the Rothfusz regression (NOAA / PAGASA standard).
 * Returns air temperature if temperature < 27°C or humidity < 40%.
 */
export function calculateHeatIndexCelsius(tempC: number, humidity: number): number {
  if (tempC < 27 || humidity < 40) {
    return Number(tempC.toFixed(1));
  }

  const T = (tempC * 9) / 5 + 32; // Convert to Fahrenheit
  const R = humidity;

  let hiF =
    -42.379 +
    2.04901523 * T +
    10.14333127 * R -
    0.22475541 * T * R -
    0.00683783 * T * T -
    0.05481717 * R * R +
    0.00122874 * T * T * R +
    0.00085282 * T * R * R -
    0.00000199 * T * T * R * R;

  // Low humidity adjustment
  if (R < 13 && T >= 80 && T <= 112) {
    hiF -= ((13 - R) / 4) * Math.sqrt((17 - Math.abs(T - 95)) / 17);
  }
  // High humidity adjustment
  if (R > 85 && T >= 80 && T <= 87) {
    hiF += ((R - 85) / 10) * ((87 - T) / 5);
  }

  const hiC = ((hiF - 32) * 5) / 9;
  return Number(hiC.toFixed(1));
}

/**
 * Classifies heat index against database thresholds (handles decimal gaps cleanly).
 */
export function classifyRiskLevel(
  heatIndex: number,
  thresholds: ThresholdRow[]
): ThresholdRow["risk_level"] | null {
  if (heatIndex < 27.0) return null;

  const sorted = [...thresholds].sort(
    (a, b) => Number(a.min_heat_index) - Number(b.min_heat_index)
  );

  let matched: ThresholdRow["risk_level"] | null = null;
  for (const t of sorted) {
    const min = Number(t.min_heat_index);
    if (heatIndex >= min) {
      matched = t.risk_level;
    }
  }
  return matched;
}

export const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};
