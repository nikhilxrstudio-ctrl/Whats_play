/**
 * WhatsPlay Mood Playlist AI — Cloudflare Worker Proxy
 *
 * Keeps GEMINI_API_KEY strictly on Cloudflare (never inside the Flutter APK).
 *
 * Secret required:
 *   GEMINI_API_KEY
 *
 * Endpoint:
 *   POST /
 *   Body: { "moodInput": "Chill", "preferredGenres": ["Punjabi", "Hindi"], "userName": "Nikhil", "trackCount": 6 }
 *   Response: { "playlistName": "...", "summary": "...", "songs": [{ "title": "...", "artist": "..." }] }
 */

const GEMINI_MODELS = [
  "gemini-3.5-flash-lite",
  "gemini-flash-lite-latest",
  "gemini-3.8-flash",
];

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type",
};

function jsonResponse(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      ...CORS_HEADERS,
    },
  });
}

function getTimeContext() {
  // Default IST (UTC+5:30) for Indian music listener context
  const istHour = (new Date().getUTCHours() + 5 + (new Date().getUTCMinutes() + 30 >= 60 ? 1 : 0)) % 24;
  if (istHour >= 5 && istHour < 12) return "Morning";
  if (istHour >= 12 && istHour < 17) return "Afternoon";
  if (istHour >= 17 && istHour < 21) return "Evening";
  return "Late Night";
}

function extractJsonObject(text) {
  const cleaned = text
    .replace(/^```(?:json)?\s*/gm, "")
    .replace(/\s*```$/gm, "")
    .trim();
  const start = cleaned.indexOf("{");
  const end = cleaned.lastIndexOf("}");
  if (start === -1 || end === -1 || end <= start) return null;
  return cleaned.slice(start, end + 1);
}

export default {
  async fetch(request, env) {
    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }

    if (request.method === "GET") {
      return jsonResponse({
        ok: true,
        service: "whatsplay-mood-ai",
        hasApiKey: Boolean(env.GEMINI_API_KEY),
      });
    }

    if (request.method !== "POST") {
      return jsonResponse({ error: "Method not allowed. Use POST." }, 405);
    }

    const apiKey = env.GEMINI_API_KEY;
    if (!apiKey) {
      return jsonResponse(
        { error: "Server missing GEMINI_API_KEY secret." },
        500
      );
    }

    let payload;
    try {
      payload = await request.json();
    } catch {
      return jsonResponse({ error: "Invalid JSON body." }, 400);
    }

    const moodInput = String(payload?.moodInput || "").trim();
    if (!moodInput) {
      return jsonResponse({ error: "moodInput is required." }, 400);
    }

    const userName = String(payload?.userName || "Listener").trim() || "Listener";
    const timeOfDay = String(payload?.timeOfDay || getTimeContext()).trim();
    const rawGenres = Array.isArray(payload?.preferredGenres)
      ? payload.preferredGenres
      : [];
    const genres = rawGenres
      .map((g) => String(g || "").trim())
      .filter((g) => g && g !== "All")
      .join(", ");
    const effectiveGenres = genres || "Bollywood, Punjabi, Hindi, Pop";
    const trackCount = Math.min(Math.max(Number(payload?.trackCount) || 6, 3), 12);

    const prompt = [
      "You are a music curator for the WhatsPlay app.",
      `User: ${userName}`,
      `Time of day: ${timeOfDay}`,
      `User mood / feeling: "${moodInput}"`,
      `User's favorite genres: ${effectiveGenres}`,
      "",
      `Suggest exactly ${trackCount} real, popular songs (mostly Indian / matching the user's favorite genres and mood).`,
      "Also invent a short catchy playlist name matching the mood and time of day (max 4 words).",
      "",
      "Respond with ONLY valid JSON (no markdown fences, no extra text):",
      "{",
      '  "playlistName": "Morning Calm Vibes",',
      '  "summary": "One short line describing this vibe.",',
      '  "songs": [',
      '    {"title": "Song Title", "artist": "Primary Artist"}',
      "  ]",
      "}",
    ].join("\n");

    let lastError = "All Gemini models failed";

    for (const model of GEMINI_MODELS) {
      try {
        const url = `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${encodeURIComponent(apiKey)}`;
        const res = await fetch(url, {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            contents: [{ parts: [{ text: prompt }] }],
            generationConfig: {
              temperature: 0.7,
              maxOutputTokens: 512,
            },
          }),
        });

        if (!res.ok) {
          lastError = `${model} HTTP ${res.status}`;
          continue;
        }

        const data = await res.json();
        const parts = data?.candidates?.[0]?.content?.parts || [];
        const rawText = parts.map((p) => String(p?.text || "")).join("").trim();
        const jsonText = extractJsonObject(rawText);
        if (!jsonText) {
          lastError = `${model} invalid JSON`;
          continue;
        }

        const parsed = JSON.parse(jsonText);
        const songs = Array.isArray(parsed?.songs) ? parsed.songs : [];
        if (songs.length === 0) {
          lastError = `${model} returned no songs`;
          continue;
        }

        return jsonResponse({
          playlistName: String(parsed?.playlistName || `${timeOfDay} ${moodInput}`).trim(),
          summary: String(parsed?.summary || `Curated for your ${moodInput} mood.`).trim(),
          songs: songs.map((s) => ({
            title: String(s?.title || "").trim(),
            artist: String(s?.artist || "").trim(),
          })).filter((s) => s.title.length > 0),
          model,
        });
      } catch (err) {
        lastError = String(err);
      }
    }

    return jsonResponse({ error: lastError }, 502);
  },
};
