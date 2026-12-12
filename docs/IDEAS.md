# Ideas escritas: qué se hizo con cada una

Recorrido de las ideas y preguntas abiertas de `docs/GDD.md` y `docs/DESIGN.md`. Cada una está **hecha**, **descartada** o queda como **tal vez** (para más adelante, sin decidir).

## Hechas

| Idea | Dónde está |
|---|---|
| Audio (GDD lo dejaba post-MVP) | `scripts/core/sfx.gd`, `tools/make_audio.py` |
| Pausa solo local | `scripts/ui/pause_menu.gd` |
| Abandono y desconexión = gana el que queda (§13) | `scenes/duel/arena_duelo.gd` |
| Español e inglés (§ idiomas) | `localization/en.po`, Ajustes > Idioma |
| Vibración y temblor de cámara opcionales | Ajustes |
| Apodo en el primer arranque | menú principal |
| Práctica contra la máquina (el GDD hablaba de "dummy") | JUGAR y el Torneo, contra una IA con niveles |
| Explosión con daño en área | Bola de fuego y Temblor |
| Trayectorias distintas para proyectiles | Muros que quedan fijos, Torbellino que orbita, tiros que atraviesan, guiado en el disparo de Agua |
| Antimateria entre tiros, según masa | ya estaba; las habilidades nuevas la respetan |
| Árbol de habilidades con rangos y Tier 2 | Colección > Habilidades |
| Más rivales con personalidad | Torneo de 10 rivales |

## Tal vez

| Idea | Por qué queda para después |
|---|---|
| Modos nuevos: 2v2, Rey de la colina, Captura la bandera, Destruye la estructura, Knockout, Battle Royale | La arquitectura de modos los admite, pero piden más jugadores en red o IA de equipo. Knockout es el más barato de probar primero. |
| Mapas nuevos (estrecha, circular, laberinto, peligrosa, abierta, asimétrica) | Uno bien balanceado alcanza para salir; un segundo mapa es el agregado más visible después. |
| Juego por internet: matchmaking con desconocidos, regiones, amigos, ranked | Las salas con código ya están (WebRTC + `server/`). Lo que falta necesita cuentas o una cola en el servidor. |
| XP por derrota | Pregunta abierta del DESIGN. Hoy perder da 0 XP (`GameRules.XP_LOSS`, un número para cambiar). Conviene decidirla con datos de retención. |
| Moneda soft, tienda, avisos o compras | Es una decisión de negocio, no de diseño de juego. Nada del código la impide. |
| Skins y cosméticos | Encaja con una tienda si algún día la hay. |
| Fusión de pelotitas del mismo equipo | Solo tiene sentido con modos por equipos. |
| Reconexión con ventana de gracia | El GDD lo deja para el futuro; hoy la desconexión es derrota. |
| Indicador de ping | Ahora que el juego en red es por internet, sirve; se puede leer de las estadísticas de WebRTC. |
| Portugués y francés | La traducción ya está armada (`tools/make_po.py`); sumar un idioma es traducir el `.po`. |
| iOS | Requiere Mac y cuenta de Apple. |

## Descartadas

| Idea | Por qué |
|---|---|
| Maná o energía | Los enfriamientos alcanzan y se leen mejor en el botón. |
| Mover con fuerzas en vez de velocidad (DESIGN §6) | El movimiento actual con inercia ya se siente así y cambiarlo rompería el balance y la red. |
