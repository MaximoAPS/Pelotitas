# Arquitectura actual

Fuente de verdad de diseño: `docs/DESIGN.md` y `docs/GDD.md`.  
Fuente de verdad de **números locked** en código: `scripts/core/game_rules.gd`.

## Autoloads

| Autoload | Script | Rol |
|---|---|---|
| GameRules | `scripts/core/game_rules.gd` | Fórmulas locked: daño, XP, spawn, afinidad, stats, valores de los especiales |
| Game | `scripts/core/game.gd` | Estado (menú, duelo, resultados), `clock` de física, datos del duelo en curso |
| Net | `scripts/core/net.gd` | Salas con código + WebRTC (`create_room` / `join_room`). `is_networked()` / `is_offline()` (Godot 4.7 siempre tiene OfflineMultiplayerPeer) |
| Progression | `scripts/core/progression.gd` | XP, level-up, afinidad, stats de pelotita |
| TouchInput | `scripts/core/touch_input.gd` | Joystick + press-hold-drag-release |
| UserPrefs | `scripts/core/user_prefs.gd` | Apodo, volumen, vibración, temblor, idioma |
| ModeRegistry | `scripts/modes/mode_registry.gd` | Factory de modos (`create_mode(id)`) |
| Sfx | `scripts/core/sfx.gd` | Efectos y música (la música se detiene en pausa; los efectos de los menús siguen sonando) |
| Ui | `scripts/ui/ui.gd` | Tema, cambio de pantalla (`Ui.go`), botón Atrás (`go_back`) |

Otras clases clave: `SkillCatalog` (árbol y rangos), `Campaign` (torneo), `BotBrain` (IA que usa los mismos controles que un humano), `PauseMenu`, `ElementalSpecial` y `StatPassive` (en `scripts/abilities/implementations/`).

## Presentación

Todo se dibuja con código y shaders (sin imágenes). `ArenaTheme` (paleta por elemento) alimenta el shader del piso `assets/shaders/arena_floor.gdshader`, `ArenaDecor` (paredes, pilares, fondo) y `AmbientFx` (partículas). `ArenaCamera` encuadra a las pelotitas y tiembla con `Fx.shake`. `Fx` reúne los efectos de un solo uso (chispas, destellos, polvo, astillas, números) y `hitstop`/`slowmo`, que no actúan en red. `BallVisual` dibuja cada pelotita (estela, halo, flecha del jugador local); `Celebration`, los rayos y papelitos de la victoria.

## Cómo agregar contenido

- **Modo**: heredar `Mode`, registrar en `ModeRegistry._register_default_modes()`, crear con `ModeRegistry.create_mode("id")`.
- **Habilidad usable**: heredar `UsableAbility` (ver `ElementalShot`), crear `.tres` en `resources/abilities/`. Clase nueva solo si `execute()` hace otra cosa (chorro, recoil, muro). No usar `BallBody` / trajectories stub.
- **Pasiva**: en general alcanza con un `.tres` de `StatPassive` en `resources/abilities/pasivas/`. 12 para aprender, 1 slot.
- **Texto**: escribir en español; `python3 tools/make_po.py` regenera `localization/en.po` y `--check` lista lo que falta traducir.
- **Fórmulas**: no hardcodear daño/XP/spawn; usar `GameRules`.

## Árbol

Diseño en `docs/GDD.md` §5.5, código en `SkillCatalog` y la pestaña Habilidades de la Colección. Disparo en rango 2 abre sus activables; cada activable en rango 2 abre su pasiva. Rangos 1–3: +20 % de potencia y −10 % de enfriamiento por rango, más el rasgo del elemento en el disparo.

## Tests headless

```
godot --headless --path . res://tests/parse_check.tscn        # carga todos los scripts y escenas
godot --headless --path . res://tests/logic_tests.tscn        # reglas, árbol, torneo, idiomas
godot --headless --path . --fixed-fps 60 res://tests/duel_integration.tscn   # duelo entero + pausa
godot --headless --path . --fixed-fps 60 res://tests/bot_match.tscn -- 10 0.65 kits      # IA contra IA con kits del torneo
godot --headless --path . --fixed-fps 60 res://tests/bot_match.tscn -- 144 0.65 mirror   # balance entre elementos
godot --headless --path . res://tests/back_probe.tscn         # botón Atrás
godot --headless --path . res://tests/pause_exit_probe.tscn   # salir desde la pausa y Atrás en resultados
godot --headless --path . res://tests/timewarp_probe.tscn    # congelado y cámara lenta vuelven a 1
# Red: dos procesos
godot --headless --path . res://tests/net_probe.tscn -- host &
godot --headless --path . res://tests/net_probe.tscn -- client
```

En Windows, reemplazar `godot` por la ruta al ejecutable. Capturas reales: `tests/capture.tscn` (ver su encabezado).

## Límites de módulo (no inflar)

- `arena_duelo.gd`: orquesta spawn, HUD y RPC de proyectil. No meter fórmulas de drive/daño ahí.
- `player.gd`: input, drive (`GameRules.compose_drive_accel`), choques, HP.
- `projectile.gd`: vuelo y hit. En red vuela en **todos** los peers; el dueño del tiro registra el hit y `rpc_take_damage` aplica en la víctima.
- `main_menu.gd`: crear sala / unirse. Teclado numérico en pantalla para el código (el `LineEdit` nativo no escribe bien en el celu).

## Juego en red (estado del código)

- Spawn de jugadores: `MultiplayerSpawner` → `../Players`.
- Tiros: `_spawn_projectile_networked` (`any_peer`, `call_local`).
- Choque pelota-pelota: impulso propio + `rpc_apply_impulse` al otro peer.
- Conexión: `Net` habla con el servidor de salas (`server/rooms.js`) por WebSocket, arma un `WebRTCMultiplayerPeer` (anfitrión = peer 1) y cierra el WebSocket cuando los dos quedan conectados. En Android o PC hace falta el plugin `webrtc-native`; en la web viene con el navegador.
- Join: teclado numérico en `main_menu.gd`, no el diálogo de texto del sistema.

Cursor: `.cursor/rules/ponytail.mdc` + `pelotitas-architecture.mdc`. Skills: `add-ability`, `add-mode`, `lan-combat`.

No implementado (a propósito): matchmaking por internet. Roster en `user://`, hasta 3 pelotitas. Ideas pendientes: `docs/IDEAS.md`.
