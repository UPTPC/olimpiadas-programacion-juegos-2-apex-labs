# Servidor de Licencias Anti-Copia (Cloudflare Workers — Gratis)

Este servidor verifica compras reales en itch.io (`game_id = 5675637`) y limita cada compra a **máximo 2 dispositivos** (1 Android + 1 PC).

## Cómo desplegarlo en 2 minutos (100% gratis)

1. Crea una cuenta gratuita en **https://dash.cloudflare.com**.
2. En **itch.io**, genera tu API Key de desarrollador en: **https://itch.io/user/settings/api-keys** (pulsa **Generate new API key**).
3. En una terminal dentro de `C:\Juegos\olimpiadas\license_server`:
   ```powershell
   npx wrangler login
   npx wrangler kv namespace create LICENSES_KV
   ```
   *(Pega el `id` que te devuelva en `wrangler.toml` descomentando las 3 líneas de `[[kv_namespaces]]`)*.
4. Guarda tu clave secreta de itch.io (nunca entra al juego ni a Git):
   ```powershell
   npx wrangler secret put ITCH_API_KEY
   npx wrangler deploy
   ```
5. Copia la URL que te devuelve Wrangler (ej. `https://apex-velocity-license.tuusuario.workers.dev/activate`) y pégala en `LICENSE_API_URL` dentro de `scripts/license_manager.gd`.
6. Vuelve a exportar `APEX_VELOCITY_ULTRA.apk` y `APEX_VELOCITY_ULTRA_PC_v11.1.0.zip` y súbelos a itch.io.
