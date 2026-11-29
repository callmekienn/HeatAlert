import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { corsHeaders } from "../_shared/heatIndex.ts";

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const geminiApiKey = Deno.env.get("GEMINI_API_KEY");

  const supabase = createClient(supabaseUrl, serviceRoleKey);

  try {
    const body = await req.json();
    const userType: string = body.user_type || "Student";
    const riskLevel: string = body.risk_level || "Caution";
    const heatIndex: number | null = body.heat_index ?? null;
    const areaName: string = body.area_name || "your area";

    // 1. Always fetch baseline rule & fallback advice from Supabase recommendations table
    const { data: recRow, error: recErr } = await supabase
      .from("recommendations")
      .select("hydration_interval_minutes, safe_start_time, safe_end_time, default_advice")
      .eq("user_type", userType)
      .eq("risk_level", riskLevel)
      .maybeSingle();

    if (recErr) {
      throw new Error(`Database error fetching recommendations: ${recErr.message}`);
    }

    const fallbackResponse = {
      user_type: userType,
      risk_level: riskLevel,
      hydration_interval_minutes: recRow?.hydration_interval_minutes ?? 30,
      safe_start_time: recRow?.safe_start_time ?? "06:00:00",
      safe_end_time: recRow?.safe_end_time ?? "11:00:00",
      advice:
        recRow?.default_advice ??
        "Drink water regularly, stay in shaded or ventilated areas, and avoid strenuous outdoor activity during peak sun hours.",
      source: "fallback" as const,
    };

    // 2. If Gemini API key is missing, return database fallback cleanly
    if (!geminiApiKey) {
      return new Response(
        JSON.stringify({ success: true, data: fallbackResponse, fallback_reason: "GEMINI_API_KEY not configured" }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // 3. Call Gemini API with timeout protection (6 seconds)
    const controller = new AbortController();
    const timeoutId = setTimeout(() => controller.abort(), 6000);

    const prompt = `You are HeatAlert PH's heat-safety advisor. Give 2 short, practical, actionable heat-safety sentences (max 45 words total) tailored for a ${userType} in ${areaName} experiencing a "${riskLevel}" heat risk${
      heatIndex ? ` (${heatIndex}°C heat index)` : ""
    }. Include hydration frequency (every ${fallbackResponse.hydration_interval_minutes} minutes) and safe outdoor hours (${fallbackResponse.safe_start_time} to ${fallbackResponse.safe_end_time}). Plain text only, no markdown.`;

    try {
      const geminiRes = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${geminiApiKey}`,
        {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          signal: controller.signal,
          body: JSON.stringify({
            contents: [{ parts: [{ text: prompt }] }],
            generationConfig: { temperature: 0.4, maxOutputTokens: 120 },
          }),
        }
      );

      clearTimeout(timeoutId);

      if (!geminiRes.ok) {
        return new Response(
          JSON.stringify({
            success: true,
            data: fallbackResponse,
            fallback_reason: `Gemini HTTP ${geminiRes.status}`,
          }),
          { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      const geminiJson = await geminiRes.json();
      const aiText = geminiJson?.candidates?.[0]?.content?.parts?.[0]?.text?.trim();

      if (!aiText) {
        return new Response(
          JSON.stringify({
            success: true,
            data: fallbackResponse,
            fallback_reason: "Empty Gemini response",
          }),
          { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      return new Response(
        JSON.stringify({
          success: true,
          data: {
            ...fallbackResponse,
            advice: aiText,
            source: "gemini",
          },
        }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    } catch (aiErr) {
      clearTimeout(timeoutId);
      return new Response(
        JSON.stringify({
          success: true,
          data: fallbackResponse,
          fallback_reason: `Gemini unavailable: ${(aiErr as Error).message}`,
        }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }
  } catch (err) {
    return new Response(
      JSON.stringify({ success: false, error: (err as Error).message }),
      { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});
