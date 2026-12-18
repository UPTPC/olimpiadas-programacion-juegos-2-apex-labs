# APEX VELOCITY: GRAND PRIX

Simulador de carreras urbano 3D desarrollado en **Godot 4.7** (Forward+ en escritorio con respaldo automático **WebGL2 / GL Compatibility** para navegadores), diseñado para ofrecer máxima calidad visual, telemetría de ingeniería GP y fluidez optimizada en computadoras **sin tarjeta gráfica dedicada (iGPU)**.

---

## Características Principales

### 1. Flota de Superdeportivos 3D Reales y Física Vehicular
- **3 Superdeportivos GLB fotorealistas:** *APEX GT3*, *Valkyrie V12* y *Stradale 458 RS*, compartidos por el jugador, rivales IA, Interceptor Policial, tráfico urbano y coche fantasma holográfico.
- **Garaje Showroom 360° Interactivo:** arrastra con el mouse para inspeccionar el vehículo, cambia pintura y acabados (*Estándar*, *Cromo*, *Camaleón*, *Carbono Tejido*), monta el **Alerón GT3 de Carbono**, ajusta el **Setup de Ingeniería GP/GT3** (*Caja de Cambios*, *Suspensión*, *Carga Aerodinámica*) y usa **`PROBAR MOTOR`** para escuchar el V10/V12/V8 con llamaradas y válvula Turbo BOV.
- **Dinámica realista:** dirección progresiva sensible a la velocidad (25° a baja velocidad → 8° a 300 km/h), asistente de estabilidad configurable (`[ESC]`), suspensión coilover con cabeceo y balanceo, discos de freno incandescentes, vórtices aerodinámicos (>265 km/h), estelas 3D de rebufo y transmisión **Automática / Manual (`[T]`)** con barra **10-LED Shift Light estilo F1**.

### 2. 3 Circuitos Urbanos con Identidad Propia y Clima Dinámico
- **Costa Dorada · Avenida:** arquitectura Art Decó turquesa/coral, letreros `COSTA DORADA` y palmeras costeras.
- **Neo Distrito · Autopista:** rascacielos oscuros y neones verticales (`NEO BAY`, `WANGAN`, `APEX GT`, `TURBO`).
- **Riviera · Circuito GP:** estética Riviera mediterránea con carteles `RIVIERA GP` y vegetación europea.
- **10 Props 3D de Fotogrametría (Poly Haven CC0)** + **5 Modos de Clima (`[F3]`):** *Crepúsculo HDRI 2K*, *Ocaso Dorado*, *Día Costero*, *Tormenta Urbana* (lluvia 3D, relámpagos, truenos procedurales, gotas en el lente y spray de agua) y **Ciclo Dinámico en Vivo** con encendido progresivo de neones y luminarias.

### 3. 8 Disciplinas de Competición
1. **Gran Premio (`GP`):** carrera contra 3 rivales IA con personalidades reales (*Trazada Defensiva*, *Especialista Nitro*, *Frenada Agresiva*), radio del ingeniero, tráfico urbano y policía.
2. **Contrarreloj (`RELOJ`):** pista libre contra tu propio **Coche Fantasma** de vuelta rápida.
3. **Desafío Drift (`DRIFT`):** puntuación por derrapes encadenados con medallas Bronce / Plata / Oro.
4. **Fuga Policial (`FUGA`):** persecución Heat 1–3 con helicóptero, retenes 3D, SpeedPoints (`SP`) y tecnología de persecución (`[F]` Onda de Choque, `[X]` Campo ESF).
5. **Duelo Jefe 1v1 (`JEFE`):** enfrentamiento bajo tormenta contra *APEX PHANTOM*.
6. **Copa Olimpiada (`COPA`):** campeonato de 3 rondas consecutivas (Costa Dorada → Neo Distrito → Riviera GP) con puntuación F1.
7. **Pantalla Dividida 2P Local (`2P`):** 2 jugadores simultáneos en la misma PC (**J1:** `WASD + INTRO` vs **J2:** `FLECHAS + SHIFT`).
8. **3 Retos Rápidos de Jurado (`RETO`):** *Radar 340 km/h (45s)*, *Drift Pro (45s)* y *Vuelta Limpia GP (0 choques)*.

### 4. Telemetría GP, Presentación de Olimpiada y Multijugador
- **Sectores Oficiales GP (`S1 / S2 / S3`):** arcos pórtico 3D en 31% y 66% del circuito con parciales Verde / Morado / Dorado.
- **Asistente de Curvas a 65m:** lectura en tiempo real de la curvatura de la spline 3D con alertas GP Pro.
- **Marcas de Aceleración `0–100 / 0–200 / 0–300 KM/H`** cronometradas en vivo en cada salida.
- **Cámara TV de Parrilla (`3-2-1-¡YA!`)**, **Vuelta de Honor automática** al cruzar meta y **Repetición TV Instantánea (15s)** con 3 cámaras de transmisión.
- **Estudio Modo Foto (`[P]`):** cámara libre (`WASD / Q / E`), 4 filtros cinematográficos (*Original, Cine 35mm, Neón Urbano, B&N Alto Contraste*) y captura limpia `.PNG` en `user://fotos/`.
- **Reporte Oficial Exportable (`.HTML`):** ficha técnica de telemetría guardada en `user://reportes/` lista para el jurado + **Licencia Progresiva de Piloto** y **Récords/Medallas por Ciudad**.
- **Monitor de Ingeniería (`[F8]`):** FPS, Frame Time (ms), Draw Calls, Primitivas, RAM y VRAM en tiempo real.
- **Multijugador LAN / Online:** pestaña `ONLINE / INFO` para alojar o unirse por IP.

---

## Controles Principales

| Acción | Teclado (1P) | Mando (Mando / Gamepad USB) |
| :--- | :--- | :--- |
| Acelerar / Frenar | `W / S` o `↑ / ↓` | `RT / LT` (`R2 / L2`) |
| Dirección | `A / D` o `← / →` | Stick Izquierdo |
| Nitro Overdrive | `INTRO`, `SHIFT` o `N` | Botón `A` / `X` |
| Derrape / Freno de Mano | `ESPACIO` | Botón `B` / `○` |
| Onda de Choque / Campo ESF | `F` / `X` | — |
| Speedbreaker / Rebobinar | `Q` / `B` | `LB` (`L1`) |
| Transmisión Manual + Cambios | `T` (`E` subir / `Z` bajar) | — |
| Cámaras / Retrovisor / Foto | `C` / `M` / `P` | — |
| Ayuda / Gráficos / Clima | `F1` / `F2` / `F3` | — |
| Telemetría GP / Piloto Auto / Monitor | `F4` / `F6` / `F8` | — |
| Clasificación en Vivo / Pausa | `TAB` / `ESC` | `Start` |

---

## Ejecución y Despliegue

1. **En Escritorio (Godot 4.7+):**
   - Clona el repositorio, abre `project.godot` en Godot 4 y presiona **`F5`**.
   - El perfil por defecto (`ALTO OPTIMIZADO iGPU`) corre fluido sin GPU dedicada; con **`[F2]`** puedes alternar entre `ALTO iGPU`, `ULTRA (SSR+SSAO)`, `MEDIO` y `ULTRA-LIGERO`.
2. **En Navegador Web (HTML5 / WebGL2):**
   - `project.godot` ya incluye `renderer/rendering_method.web="gl_compatibility"`.
   - Exporta desde **Proyecto → Exportar → Web** usando `export_presets.cfg` y súbelo a itch.io o cualquier servidor estático (Netlify, GitHub Pages, Apache/Nginx).

---

## Licencia y Propiedad Intelectual

- **Licencia del Código Fuente:** Este proyecto está distribuido bajo la licencia **GNU General Public License v3.0 (GNU GPL v3.0)**. Consulta el archivo [LICENSE](LICENSE) en la raíz del repositorio para el texto completo.
- **Propiedad Intelectual 100% Original / Libre:** Todo el código GDScript, shaders GLSL, interfaz de usuario, síntesis de audio procedural y marcas ficticias (*APEX GT3*, *VALKYRIE V12*, *STRADALE 458 RS*, *Costa Dorada*, *Neo Distrito*, *Riviera GP*) son originales del proyecto.
- **Recursos 3D y HDRI de Terceros:** Los props urbanos 3D y el cielo HDRI 2K provienen de **Poly Haven** bajo licencia de Dominio Público (**CC0 1.0**), 100% compatible con GNU GPL v3.0 y libre de propiedad intelectual restringida.

