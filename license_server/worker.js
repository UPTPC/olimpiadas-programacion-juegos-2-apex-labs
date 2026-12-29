// Cloudflare Worker — Servidor Oficial de Licencias para APEX VELOCITY: GRAND PRIX
// Verifica compras reales en itch.io (Download Keys / Correo) y limita cada compra a MAX_DEVICES = 2 dispositivos.
// Plan gratuito de Cloudflare Workers: 100,000 peticiones/día ($0/mes).

const MAX_DEVICES = 2;
const GAME_ID = "5675637";

function jsonResp(obj, status = 200) {
  return new Response(JSON.stringify(obj), {
    status,
    headers: {
      "Content-Type": "application/json",
      "Access-Control-Allow-Origin": "*",
      "Access-Control-Allow-Methods": "POST, OPTIONS",
      "Access-Control-Allow-Headers": "Content-Type",
    },
  });
}

async function sha256Hex(text) {
  const buf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return Array.from(new Uint8Array(buf)).map(b => b.toString(16).padStart(2, "0")).join("");
}

export default {
  async fetch(request, env) {
    if (request.method === "OPTIONS") {
      return jsonResp({ ok: true }, 200);
    }
    const url = new URL(request.url);
    if (request.method !== "POST" || (url.pathname !== "/activate" && url.pathname !== "/")) {
      return jsonResp({ ok: false, message: "Endpoint no válido. Usa POST /activate." }, 404);
    }
    if (!env.ITCH_API_KEY) {
      return jsonResp({ ok: false, message: "Servidor sin ITCH_API_KEY configurada." }, 500);
    }

    let body;
    try {
      body = await request.json();
    } catch {
      return jsonResp({ ok: false, message: "JSON inválido." }, 400);
    }

    const input = String(body.email_or_key || "").trim();
    const deviceId = String(body.device_id || "").trim();
    if (input.length < 5 || deviceId.length < 16) {
      return jsonResp({ ok: false, message: "Datos incompletos. Ingresa tu correo de itch.io o Download Key." }, 400);
    }

    // 1. Consultar API oficial de itch.io para verificar si existe una compra real
    const isEmail = input.includes("@");
    const param = isEmail
      ? `email=${encodeURIComponent(input.toLowerCase())}`
      : `download_key=${encodeURIComponent(input)}`;
    const itchUrl = `https://itch.io/api/1/${env.ITCH_API_KEY}/game/${GAME_ID}/download_keys?${param}`;

    const itchRes = await fetch(itchUrl);
    if (!itchRes.ok) {
      return jsonResp({ ok: false, message: "Error al verificar con itch.io. Intenta en unos segundos." }, 502);
    }
    const itchData = await itchRes.json();
    const dk = itchData.download_key || (Array.isArray(itchData.download_keys) ? itchData.download_keys[0] : null);

    if (!dk || !dk.id) {
      return jsonResp({
        ok: false,
        message: "No se encontró ninguna compra de APEX VELOCITY ULTRA con ese correo/clave en itch.io.",
        slots_used: 0,
        slots_max: MAX_DEVICES,
      }, 403);
    }

    // 2. Control de límite de dispositivos (máx. 2 dispositivos por compra: ej. 1 Android + 1 PC)
    const purchaseKey = `purchase:${dk.id}`;
    let devices = [];
    if (env.LICENSES_KV) {
      const saved = await env.LICENSES_KV.get(purchaseKey, "json");
      if (Array.isArray(saved)) devices = saved;
    }

    if (!devices.includes(deviceId)) {
      if (devices.length >= MAX_DEVICES) {
        return jsonResp({
          ok: false,
          message: `Límite de dispositivos alcanzado (${devices.length}/${MAX_DEVICES}). Esta licencia ya está activa en otros equipos.`,
          slots_used: devices.length,
          slots_max: MAX_DEVICES,
        }, 403);
      }
      devices.push(deviceId);
      if (env.LICENSES_KV) {
        await env.LICENSES_KV.put(purchaseKey, JSON.stringify(devices));
      }
    }

    const tokenSecret = env.TOKEN_SECRET || env.ITCH_API_KEY;
    const licenseToken = await sha256Hex(`${dk.id}::${deviceId}::${tokenSecret}`);
    const ownerLabel = (dk.owner && dk.owner.username) ? dk.owner.username : (isEmail ? input.toLowerCase() : "PILOTO ULTRA");

    return jsonResp({
      ok: true,
      message: `¡Licencia ULTRA activada! Dispositivo ${devices.length} de ${MAX_DEVICES}.`,
      license_token: licenseToken,
      owner: ownerLabel,
      slots_used: devices.length,
      slots_max: MAX_DEVICES,
    }, 200);
  },
};
