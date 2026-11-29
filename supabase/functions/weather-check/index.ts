import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import {
  calculateHeatIndexCelsius,
  classifyRiskLevel,
  corsHeaders,
  ThresholdRow,
} from "../_shared/heatIndex.ts";

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const openWeatherKey = Deno.env.get("OPENWEATHER_API_KEY");

  const supabase = createClient(supabaseUrl, serviceRoleKey);

  try {
    let body: { area_id?: number; trigger_alerts?: boolean } = {};
    if (req.method === "POST") {
      try {
        body = await req.json();
      } catch {
        body = {};
      }
    }

    // 1. Fetch thresholds from Supabase
    const { data: thresholds, error: threshErr } = await supabase
      .from("thresholds")
      .select("risk_level, min_heat_index, max_heat_index, description");

    if (threshErr || !thresholds) {
      throw new Error(`Failed to fetch thresholds: ${threshErr?.message}`);
    }

    // 2. Fetch covered areas
    let areaQuery = supabase.from("areas").select("area_id, name, latitude, longitude");
    if (body.area_id) {
      areaQuery = areaQuery.eq("area_id", body.area_id);
    }
    const { data: areas, error: areaErr } = await areaQuery;

    if (areaErr || !areas || areas.length === 0) {
      return new Response(
        JSON.stringify({ success: false, error: "No covered areas found." }),
        { status: 404, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const results = [];

    for (const area of areas) {
      const nowIso = new Date().toISOString();

      if (!openWeatherKey) {
        await supabase.from("weather_cache").upsert(
          {
            area_id: area.area_id,
            last_update: nowIso,
            status: "Error",
            error_message: "Missing OPENWEATHER_API_KEY secret.",
          },
          { onConflict: "area_id" }
        );
        results.push({ area_id: area.area_id, name: area.name, status: "Error", error: "Missing OPENWEATHER_API_KEY" });
        continue;
      }

      // 3. Call OpenWeatherMap API
      const owmUrl = `https://api.openweathermap.org/data/2.5/weather?lat=${area.latitude}&lon=${area.longitude}&units=metric&appid=${openWeatherKey}`;
      const owmRes = await fetch(owmUrl);

      if (!owmRes.ok) {
        const errText = `OpenWeatherMap HTTP ${owmRes.status}`;
        await supabase.from("weather_cache").upsert(
          {
            area_id: area.area_id,
            last_update: nowIso,
            status: "Error",
            error_message: errText,
          },
          { onConflict: "area_id" }
        );
        results.push({ area_id: area.area_id, name: area.name, status: "Error", error: errText });
        continue;
      }

      const owmData = await owmRes.json();
      const rawTemp = Number(owmData?.main?.temp);
      const rawHumidity = Number(owmData?.main?.humidity);

      // 4. Validate received temperature and humidity
      if (
        Number.isNaN(rawTemp) ||
        Number.isNaN(rawHumidity) ||
        rawTemp < -50 ||
        rawTemp > 65 ||
        rawHumidity < 0 ||
        rawHumidity > 100
      ) {
        const errMsg = `Invalid weather sensor values: temp=${rawTemp}, humidity=${rawHumidity}`;
        await supabase.from("weather_cache").upsert(
          {
            area_id: area.area_id,
            last_update: nowIso,
            status: "Error",
            error_message: errMsg,
          },
          { onConflict: "area_id" }
        );
        results.push({ area_id: area.area_id, name: area.name, status: "Error", error: errMsg });
        continue;
      }

      const temperature = Number(rawTemp.toFixed(1));
      const humidity = Number(rawHumidity.toFixed(1));
      const heatIndex = calculateHeatIndexCelsius(temperature, humidity);
      const riskLevel = classifyRiskLevel(heatIndex, thresholds as ThresholdRow[]);

      // 5. Upsert current reading to weather_cache
      const { error: cacheErr } = await supabase.from("weather_cache").upsert(
        {
          area_id: area.area_id,
          temperature,
          humidity,
          heat_index: heatIndex,
          risk_level: riskLevel,
          last_update: nowIso,
          status: "OK",
          error_message: null,
        },
        { onConflict: "area_id" }
      );

      if (cacheErr) {
        throw new Error(`weather_cache upsert failed: ${cacheErr.message}`);
      }

      // 6. Insert historical reading to heat_index_logs
      const { error: logErr } = await supabase.from("heat_index_logs").insert({
        area_id: area.area_id,
        temperature,
        humidity,
        heat_index: heatIndex,
        risk_level: riskLevel,
        recorded_at: nowIso,
      });

      if (logErr) {
        throw new Error(`heat_index_logs insert failed: ${logErr.message}`);
      }

      // 7. Auto-trigger alerts if Danger / Extreme Danger (or explicitly requested)
      let alertDispatch = null;
      if (
        (body.trigger_alerts !== false) &&
        (riskLevel === "Danger" || riskLevel === "Extreme Danger")
      ) {
        const alertRes = await fetch(`${supabaseUrl}/functions/v1/send-alerts`, {
          method: "POST",
          headers: {
            Authorization: `Bearer ${serviceRoleKey}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({
            alert_type: "Automatic",
            area_id: area.area_id,
            risk_level: riskLevel,
            heat_index: heatIndex,
          }),
        });
        alertDispatch = await alertRes.json();
      }

      results.push({
        area_id: area.area_id,
        name: area.name,
        temperature,
        humidity,
        heat_index: heatIndex,
        risk_level: riskLevel ?? "Normal",
        status: "OK",
        recorded_at: nowIso,
        alert_dispatch: alertDispatch,
      });
    }

    return new Response(
      JSON.stringify({ success: true, count: results.length, data: results }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ success: false, error: (err as Error).message }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});
