import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { corsHeaders } from "../_shared/heatIndex.ts";

interface AlertRequest {
  alert_type?: "Automatic" | "Manual";
  area_id?: number | null;
  risk_level?: "Caution" | "Extreme Caution" | "Danger" | "Extreme Danger";
  heat_index?: number;
  target_user_type?: "Student" | "Driver" | "Vendor" | "Construction worker" | null;
  custom_message?: string;
}

interface FirebaseServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
}

function base64UrlEncode(data: Uint8Array | string): string {
  const bytes = typeof data === "string" ? new TextEncoder().encode(data) : data;
  let binary = "";
  for (let i = 0; i < bytes.byteLength; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

async function getFirebaseAccessToken(sa: FirebaseServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = { alg: "RS256", typ: "JWT" };
  const payload = {
    iss: sa.client_email,
    sub: sa.client_email,
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
  };

  const unsignedToken = `${base64UrlEncode(JSON.stringify(header))}.${base64UrlEncode(
    JSON.stringify(payload)
  )}`;

  const pemBody = sa.private_key
    .replace(/-----BEGIN PRIVATE KEY-----/g, "")
    .replace(/-----END PRIVATE KEY-----/g, "")
    .replace(/\s+/g, "");
  const keyBuffer = Uint8Array.from(atob(pemBody), (c) => c.charCodeAt(0));

  const cryptoKey = await crypto.subtle.importKey(
    "pkcs8",
    keyBuffer.buffer,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"]
  );

  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    cryptoKey,
    new TextEncoder().encode(unsignedToken)
  );

  const jwt = `${unsignedToken}.${base64UrlEncode(new Uint8Array(signature))}`;

  const tokenRes = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: jwt,
    }),
  });

  if (!tokenRes.ok) {
    const errText = await tokenRes.text();
    throw new Error(`Google OAuth token error: ${errText}`);
  }

  const tokenData = await tokenRes.json();
  return tokenData.access_token;
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const firebaseSaB64 = Deno.env.get("FIREBASE_SERVICE_ACCOUNT_B64"); const firebaseSaRaw = firebaseSaB64 ? atob(firebaseSaB64) : Deno.env.get("FIREBASE_SERVICE_ACCOUNT");
  const semaphoreApiKey = Deno.env.get("SEMAPHORE_API_KEY");
  const enableLiveSms = Deno.env.get("ENABLE_LIVE_SMS") === "true";

  const supabase = createClient(supabaseUrl, serviceRoleKey);

  try {
    const body: AlertRequest = await req.json();
    const alertType = body.alert_type ?? "Automatic";
    const riskLevel = body.risk_level ?? "Danger";

    let areaName = "your area";
    if (body.area_id) {
      const { data: areaData } = await supabase
        .from("areas")
        .select("name")
        .eq("area_id", body.area_id)
        .maybeSingle();
      if (areaData?.name) areaName = areaData.name;
    }

    const message =
      body.custom_message?.trim() ||
      `HeatAlert (${riskLevel}): ${areaName} reached ${
        body.heat_index ? `${body.heat_index}°C heat index` : "high heat levels"
      }. Hydrate frequently and stay in shaded areas.`;

    let fcmAccessToken: string | null = null;
    let firebaseProjectId: string | null = null;
    let fcmInitError: string | null = null;

    if (firebaseSaRaw) {
      try {
        const sa: FirebaseServiceAccount = JSON.parse(firebaseSaRaw);
        firebaseProjectId = sa.project_id;
        fcmAccessToken = await getFirebaseAccessToken(sa);
      } catch (e) {
        fcmInitError = (e as Error).message;
      }
    } else {
      fcmInitError = "Missing FIREBASE_SERVICE_ACCOUNT secret";
    }

    let profileQuery = supabase
      .from("profiles")
      .select("user_id, name, mobile_number, device_token, push_enabled, sms_enabled, area_id, user_type")
      .eq("status", "Active");

    if (body.area_id) {
      profileQuery = profileQuery.eq("area_id", body.area_id);
    }
    if (body.target_user_type) {
      profileQuery = profileQuery.eq("user_type", body.target_user_type);
    }

    const { data: users, error: userErr } = await profileQuery;
    if (userErr) {
      throw new Error(`Failed to fetch eligible users: ${userErr.message}`);
    }

    const twoHoursAgo = new Date(Date.now() - 2 * 60 * 60 * 1000).toISOString();
    const deliverySummary = {
      eligible_users: users?.length ?? 0,
      fcm_ready: Boolean(fcmAccessToken && firebaseProjectId),
      fcm_error: fcmInitError,
      push_sent: 0,
      push_failed: 0,
      sms_sent: 0,
      sms_blocked_by_policy: 0,
      skipped_duplicates: 0,
    };

    for (const user of users ?? []) {
      if (alertType === "Automatic") {
        const { data: recentAlerts } = await supabase
          .from("alerts")
          .select("alert_id")
          .eq("user_id", user.user_id)
          .eq("alert_type", "Automatic")
          .eq("risk_level", riskLevel)
          .eq("status", "Sent")
          .gte("sent_at", twoHoursAgo)
          .limit(1);

        if (recentAlerts && recentAlerts.length > 0) {
          deliverySummary.skipped_duplicates++;
          continue;
        }
      }

      if (user.push_enabled) {
        let pushStatus: "Sent" | "Failed" = "Failed";

        if (user.device_token && fcmAccessToken && firebaseProjectId) {
          try {
            const fcmRes = await fetch(
              `https://fcm.googleapis.com/v1/projects/${firebaseProjectId}/messages:send`,
              {
                method: "POST",
                headers: {
                  Authorization: `Bearer ${fcmAccessToken}`,
                  "Content-Type": "application/json",
                },
                body: JSON.stringify({
                  message: {
                    token: user.device_token,
                    notification: {
                      title: `HeatAlert: ${riskLevel}`,
                      body: message,
                    },
                    data: {
                      risk_level: riskLevel,
                      area_id: String(body.area_id ?? ""),
                      heat_index: String(body.heat_index ?? ""),
                    },
                    android: {
                      priority: "high",
                    },
                  },
                }),
              }
            );
            if (fcmRes.ok) {
              pushStatus = "Sent";
            }
          } catch {
            pushStatus = "Failed";
          }
        }

        if (pushStatus === "Sent") deliverySummary.push_sent++;
        else deliverySummary.push_failed++;

        await supabase.from("alerts").insert({
          user_id: user.user_id,
          area_id: body.area_id ?? user.area_id ?? null,
          alert_type: alertType,
          channel: "Push",
          risk_level: riskLevel,
          message,
          status: pushStatus,
          target_user_type: body.target_user_type ?? user.user_type ?? null,
          sent_at: pushStatus === "Sent" ? new Date().toISOString() : null,
        });
      }

      if (user.sms_enabled && user.mobile_number) {
        if (!enableLiveSms || !semaphoreApiKey) {
          deliverySummary.sms_blocked_by_policy++;
          await supabase.from("alerts").insert({
            user_id: user.user_id,
            area_id: body.area_id ?? user.area_id ?? null,
            alert_type: alertType,
            channel: "SMS",
            risk_level: riskLevel,
            message,
            status: "Draft",
            target_user_type: body.target_user_type ?? user.user_type ?? null,
            sent_at: null,
          });
          continue;
        }

        let smsStatus: "Sent" | "Failed" = "Failed";
        try {
          const smsRes = await fetch("https://api.semaphore.co/api/v4/messages", {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({
              apikey: semaphoreApiKey,
              number: user.mobile_number,
              message,
              sendername: "HeatAlert",
            }),
          });
          if (smsRes.ok) smsStatus = "Sent";
        } catch {
          smsStatus = "Failed";
        }

        if (smsStatus === "Sent") deliverySummary.sms_sent++;

        await supabase.from("alerts").insert({
          user_id: user.user_id,
          area_id: body.area_id ?? user.area_id ?? null,
          alert_type: alertType,
          channel: "SMS",
          risk_level: riskLevel,
          message,
          status: smsStatus,
          target_user_type: body.target_user_type ?? user.user_type ?? null,
          sent_at: smsStatus === "Sent" ? new Date().toISOString() : null,
        });
      }
    }

    if (
      alertType === "Manual" &&
      deliverySummary.push_sent === 0 &&
      deliverySummary.push_failed === 0 &&
      deliverySummary.sms_sent === 0 &&
      deliverySummary.sms_blocked_by_policy === 0
    ) {
      await supabase.from("alerts").insert({
        user_id: null,
        area_id: body.area_id ?? null,
        alert_type: "Manual",
        channel: "Push",
        risk_level: riskLevel,
        message,
        status: "Sent",
        target_user_type: body.target_user_type ?? null,
        sent_at: new Date().toISOString(),
      });
    }

    return new Response(
      JSON.stringify({
        success: true,
        live_sms_enabled: enableLiveSms,
        summary: deliverySummary,
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ success: false, error: (err as Error).message }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});

