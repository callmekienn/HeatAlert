# HeatAlert Backend Edge Functions (supabase/functions/)

## Endpoints
1. POST /functions/v1/weather-check
   - Fetches OpenWeatherMap temperature & humidity per covered area.
   - Computes NOAA/PAGASA heat index and maps to public.thresholds.
   - Upserts public.weather_cache and inserts historical public.heat_index_logs.
   - Auto-triggers send-alerts when risk level reaches Danger or Extreme Danger.

2. POST /functions/v1/generate-recommendation
   - Body: { "user_type": "Student", "risk_level": "Danger", "heat_index": 43.2, "area_name": "Valenzuela City" }
   - Calls Gemini API (gemini-2.5-flash) for tailored safety & hydration tips.
   - Automatically falls back to public.recommendations.default_advice if Gemini is unavailable.

3. POST /functions/v1/send-alerts
   - Body: { "alert_type": "Automatic", "area_id": 1, "risk_level": "Danger", "heat_index": 43.2 }
   - Filters eligible active users (push_enabled, sms_enabled), enforces 2-hour duplicate suppression, sends FCM push notifications, and logs records in public.alerts.
   - Guardrail: Live Semaphore SMS requires ENABLE_LIVE_SMS="true" (disabled by default).

## Prepared 30-Minute Scheduled Check (Disabled Pending Approval)
-- Run in Supabase SQL Editor ONLY after deployment approval:
-- SELECT cron.schedule(
--   'heatalert-30min-weather-check',
--   '*/30 * * * *',
--   UTF8
--   SELECT net.http_post(
--     url := 'https://<PROJECT_REF>.supabase.co/functions/v1/weather-check',
--     headers := '{"Authorization": "Bearer <SERVICE_ROLE_KEY>", "Content-Type": "application/json"}'::jsonb,
--     body := '{}'::jsonb
--   );
--   UTF8
-- );
