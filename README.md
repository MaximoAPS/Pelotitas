# Pelotitas

Juego **mobile-first** online 2D top-down de batallas entre pelotitas elementales (Fuego, Agua, Tierra, Aire).

🎮 **Plataforma primaria**: **Android** con controles táctiles  
📱 **Plataforma futura**: iOS (posterior a Android)  
🖥️ **Plataformas secundarias**: Desktop y web para desarrollo/testing

## Estado Actual

**Versión completa para un jugador, con duelo por WiFi local.** Godot **4.7.2**.

- **Duelo** contra una IA con nivel y estilo (equilibrado, francotirador, peleador), en la Arena de Pilares (los dos primeros rivales del torneo pelean sin pilares), 3:00 por duelo. Choque elástico entre pelotitas y contra las paredes, antimateria entre tiros, arena que se achica.
- **Tres botones de ataque** y una palanca: disparo elemental, Embestida y un especial (12 especiales, 3 por elemento).
- **Torneo** de 10 rivales con nombre, kit y estilo propios.
- **Progresión**: XP y niveles, árbol de habilidades con rangos 1 a 3 (4 disparos, 12 activables, 12 pasivas), hasta 3 pelotitas guardadas.
- **Duelo con amigos** en la misma WiFi; si uno abandona o se corta, gana el otro.
- Pausa (solo fuera de línea), español e inglés, botón Atrás de Android, ajustes de volumen, vibración y temblor de cámara.
- **Presentación**: cada arena toma el elemento del rival (Caldera, Laguna, Cantera, Cumbre) con su piso, pilares, fondo y partículas; la cámara sigue a las dos pelotitas. HUD con retratos, reloj central y botones con bisel. Golpes con destellos, chispas y números que saltan; polvo contra las paredes; explosión con astillas y cámara lenta (solo fuera de línea); papelitos al ganar.
- Arte, sonido y música originales, todo hecho con código y shaders (ver `CREDITS.md`).

Qué se hizo con cada idea escrita del diseño: `docs/IDEAS.md`. Cambios respecto del GDD: `CHANGELOG.md`.

## Requisitos

- **Godot Engine 4.7.2** (el `project.godot` declara feature `4.7`)
- Sistema operativo: Windows, Linux, o macOS
- **Para export Android**: Android SDK + build tools (ver `docs/MOBILE_EXPORT.md`)

## Cómo Abrir el Proyecto

### Desarrollo en Desktop (PC/Mac/Linux)

1. Clona este repositorio:
   ```bash
   git clone https://github.com/MaximoAPS/Pelotitas.git
   cd Pelotitas
   ```

2. Abre **Godot 4.7** y selecciona "Importar" en el Project Manager

3. Navega a la carpeta del proyecto y selecciona `project.godot`

4. Haz clic en "Importar y Editar"

5. La escena principal se encuentra en `scenes/boot/boot.tscn`

6. **Testing con mouse**: El proyecto tiene touch emulation habilitado, así que puedes:
   - Hacer click y arrastrar en el área del joystick para simular touch
   - Click en botones de habilidades
   - Usar arrow keys/WASD como fallback para movimiento

### Testing en Android (Plataforma Target)

Ver **`docs/MOBILE_EXPORT.md`** para guía completa de configuración Android.

**Setup rápido**:
1. Instalar Android SDK (via Android Studio recomendado)
2. Configurar rutas en Godot: Editor → Editor Settings → Export → Android
3. Instalar export templates de Godot **4.7.2.stable** (no .NET)
4. Project → Export → Android (APK). Detalle: `docs/MOBILE_EXPORT.md`

**Package name**: `com.maximoaps.pelotitas`  
**SDK Platform**: 35 (Android 15). Min SDK: el default del template (no overridear sin Gradle).

## Arquitectura

Ver **`docs/ARCHITECTURE.md`** para autoloads, `GameRules` y cómo correr tests.  
Ver **`docs/GDD.md`** §5.5 para el árbol locked. **`docs/DESIGN.md`** para el resto de decisiones.

### Estructura de Alto Nivel

```
pelotitas/
├── scenes/          # Escenas de Godot (boot, menús, arena, HUD)
├── scripts/
│   ├── core/        # Autoloads + GameRules
│   ├── combat/      # Player, Projectile, trayectorias (stubs)
│   ├── abilities/   # Ability / Loadout / ElementalShot
│   ├── modes/       # Mode + DueloPorVida + ModeRegistry
│   └── progression/ # PelotitaData
├── resources/abilities/
├── tests/           # tests headless (lógica, duelo, bots, red, Atrás) y capturas
└── docs/
```

### Sistemas Clave

- **Android-First**: Layout twin-stick-ish (palanca izq + 3 botones der) optimizado para touch
- **Modos de Juego Modulares**: arquitectura plug-in para agregar nuevos modos sin modificar el núcleo
- **Multijugador por WiFi local**: dos celulares en la misma red; el que dispara registra sus impactos (ver `docs/ARCHITECTURE.md`). Juego por internet: idea para más adelante (`docs/IDEAS.md`)
- **Progresión Elemental**: sistema de afinidad secreta que determina qué puntos de habilidad obtienes al subir de nivel
- **Loadout**: 3 habilidades usables + 1 pasiva por duelo
- **Primer Modo**: **Duelo por Vida** (1v1, gana el primero en reducir HP rival a 0)
- **Orientación**: Landscape (horizontal) para mejor experiencia en combate arena
- **iOS**: Target futuro (posterior a lanzamiento Android)

## Controles

### Mobile (Touch) - Press-Hold-Drag-Release para Apuntado

**Movimiento**:
- **Palanca / Joystick virtual** (izquierda inferior): Movimiento 360° con deadzone

**Habilidades** (derecha inferior):
- **Tocar** un botón (1, 2 o 3): dispara al rival automáticamente
- **Mantener y arrastrar**: apunta a mano; al soltar, dispara
- Cooldowns entre usos

**Pasiva**:
- Sin botón - siempre activa automáticamente

**HUD**:
- Vida de las dos pelotitas, tiempo restante y botón de pausa arriba

### Desktop (Testing/Desarrollo)
- **WASD / Arrow keys**: Movimiento (fallback automático)
- **1, 2, 3**: Habilidades
- **Mouse click + drag**: Simula joystick virtual
- **ESC**: en duelo fuera de línea, pausa; en red, ofrece abandonar; en los menús, Atrás

## Pendiente

1. Probar en celulares Android reales (rendimiento, tamaño de botones, vibración) y en dos celulares por WiFi.
2. Exportar el APK firmado (ver `docs/MOBILE_EXPORT.md`).
3. Elegir la licencia del proyecto (abajo).
4. Ajustar el balance con partidas humanas; el de ahora sale de partidas entre bots.

## Tests

```bash
godot --headless --path . res://tests/parse_check.tscn
godot --headless --path . res://tests/logic_tests.tscn
godot --headless --path . --fixed-fps 60 res://tests/duel_integration.tscn
godot --headless --path . --fixed-fps 60 res://tests/bot_match.tscn -- 144 0.65 mirror   # balance entre elementos
godot --headless --path . res://tests/timewarp_probe.tscn   # congelado y cámara lenta vuelven a tiempo normal
```

Capturas (necesitan pantalla; en un servidor, con `xvfb-run`):

```bash
godot --path . --rendering-driver opengl3 res://tests/capture.tscn -- res://scenes/duel/arena_duelo.tscn salida.png 200 demo campaign:3
# opciones: call:Players/Player2Dummy/take_damage:999 (explosión y victoria), elapsed:155 (arena achicada), lang:en
```

## Contribuir

Consulta `docs/DESIGN.md` para decisiones de diseño bloqueadas antes de proponer cambios grandes.

## Licencia

Sin definir todavía: la elige el dueño del proyecto. Las licencias de lo que viene de afuera (la fuente Inter) están en `CREDITS.md`.
