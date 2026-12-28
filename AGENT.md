# AGENT.md — Optimización Godot 4 Web (Grand Prix) en debug.itch.io

## Contexto del despliegue
- Motor: Godot 4 (exportación Web / HTML5).
- Género: Juego de carreras tipo Grand Prix (3D/2.5D, alta presión de FPS y memoria).
- Historial: Migrado desde Vercel hacia **debug.itch.io** (ejecución dentro de `<iframe>` de pruebas/depuración).
- Stack web acompañante: HTML5, CSS3, TypeScript/JavaScript, assets estáticos.

## Reglas de trabajo para Antigravity
1. No reescribir la lógica central de físicas ni el bucle de carrera salvo que exista un cuello de botella medible.
2. Respetar rutas relativas en todo el shell HTML/JS/CSS y evitar dependencias de rutas raíz (`/`) asumidas en Vercel.
3. Mantener compatibilidad nativa multiplataforma (sin introducir contenedores ni pasos obligatorios pesados en el build).
4. Auditar cualquier cambio de cabeceras, workers o `SharedArrayBuffer` contra las restricciones de `iframe` de `debug.itch.io`.

## Tareas de optimización priorizadas
1. **Diagnóstico en `debug.itch.io`:** Capturar consola/iframe, CORS, `SharedArrayBuffer`, `WebGL context lost`, MIME/compresión y pesos descargados.
2. **Desacoplamiento de UI / HUD (Shell Web):** Capa HTML/CSS externa (`web_shell_itch.html`) usando `JavaScriptBridge` solo para eventos puntuales (cero llamadas por frame en `_process`).
3. **Gráficos, shaders y carga:** Precalentamiento de shaders WebGL2, compresión de texturas móvil/desktop (`ETC2/ASTC` + `S3TC/BPTC`) y empaquetado limpio single-thread (`variant/thread_support=false`).
