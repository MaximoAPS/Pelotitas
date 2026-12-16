# Versión web y juego online

Pelotitas se juega en el navegador del celu o de la compu. Para jugar online contra un amigo hacen falta dos cosas desplegadas:

1. **El juego** (archivos estáticos de `build/web/`): itch.io o GitHub Pages, gratis.
2. **El servidor de salas** (`server/`): reparte códigos y presenta a los dos jugadores. Cloudflare Workers, gratis.

La partida en sí viaja directo entre los dos jugadores por WebRTC. El servidor no la ve y casi no hace trabajo.

## Dónde está publicado

- **Juego:** https://pelotitas.vercel.app (proyecto `pelotitas` en Vercel, desde la rama `web-build`).
- **Servidor de salas:** `wss://pelotitas.maximo-pere92.workers.dev` (Worker `pelotitas` en Cloudflare, se despliega solo con cada push a `web-app`, carpeta `server/`).

- **Relevo (TURN):** el Worker lo pide a Metered (plan gratis, sin tarjeta) con la app `METERED_APP` (en `server/wrangler.toml`, hoy `pelotitas`) y el secreto `METERED_API_KEY` (Settings → Variables and secrets), o a Cloudflare Realtime si tiene `TURN_KEY_ID` y `TURN_KEY_API_TOKEN` (Settings → Variables and secrets). Sin ninguno solo hay STUN y el duelo entre redes distintas (por ejemplo datos del celular contra wifi) no conecta.
- **Consumo del relevo:** cada jugador manda posición y velocidad 20 veces por segundo y la vida solo cuando cambia (`player_prefab.tscn`); el otro lado predice con la velocidad y suaviza (`Player._follow_network`). Una partida de 3 minutos por el relevo gasta unos 2,5 a 5 MB.
- **Teclado en el celular:** en la web táctil los campos de nombre usan la caja de texto del navegador (`Ui.touch_text_prompt`), porque el navegador no abre el teclado si el pedido no llega dentro del toque.
- **Builds de vista previa:** en Cloudflare, Settings → Builds → Previews Base, la carpeta raíz también tiene que ser `/server`; si no, el check del PR falla.

Para actualizar el juego: `tools/export_web.sh`, copiar `build/web/` a la rama `web-build` y hacer push; después redeployar en Vercel.

## Cómo funciona

- Uno toca **Crear sala** y recibe un código de 5 números. Es el anfitrión y manda la partida, igual que antes en LAN.
- El otro toca **Unirme con un código** y lo escribe.
- El servidor les pasa los mensajes de WebRTC (oferta, respuesta y candidatos). Cuando los dos quedan conectados, el juego cierra la conexión con el servidor.
- En algunas redes de celular la conexión directa no se puede armar. Para esos casos está **TURN**, un relé que reenvía la partida. Cloudflare da 1.000 GB gratis y después cobra 0,05 USD por GB. Es opcional: sin TURN se usa solo STUN, que alcanza en la mayoría de los casos.

Protocolo y límites del servidor: comentario al principio de `server/rooms.js`.

## 1. Desplegar el servidor de salas

### Opción recomendada: Cloudflare Workers (gratis, no se duerme)

Necesitás una cuenta de Cloudflare (gratis) y Node 18 o más nuevo.

```bash
cd server
npm install
npx wrangler login          # abre el navegador para entrar a tu cuenta
npx wrangler deploy
```

Al terminar muestra una dirección como `https://pelotitas.TU-SUBDOMINIO.workers.dev`. La del juego es la misma con `wss://`:

```
wss://pelotitas.TU-SUBDOMINIO.workers.dev
```

Usa un Durable Object (plan gratis: 100.000 pedidos por día). Una partida usa unos pocos.

**TURN (opcional):** en el panel de Cloudflare, Realtime → TURN Server → crear una clave. Después:

```bash
npx wrangler secret put TURN_KEY_ID
npx wrangler secret put TURN_KEY_API_TOKEN
```

El servidor pide credenciales de 24 h y se las pasa a los jugadores al entrar a una sala.

### Alternativa: Render (gratis, pero se duerme)

New → Web Service → este repo, carpeta raíz `server`, build `npm install`, start `npm start`. En el plan gratis se duerme después de 15 minutos sin uso y tarda cerca de un minuto en despertar, así que la primera sala del día tarda. TURN: las mismas dos variables, `TURN_KEY_ID` y `TURN_KEY_API_TOKEN`, como variables de entorno.

### Probarlo en tu compu

```bash
cd server && npm install && npm test && npm start     # queda en ws://localhost:8787
```

## 2. Poner la dirección del servidor en el juego

En `scripts/core/game_rules.gd`:

```gdscript
const SIGNALING_URL: String = "wss://pelotitas.TU-SUBDOMINIO.workers.dev"
```

Para probar sin recompilar: en la web, `index.html?signal=wss://otra-direccion`; en el editor o en la PC, `--signal=ws://localhost:8787` después de `--`.

## 3. Exportar la versión web

Hacen falta las plantillas de exportación de Godot 4.7.2 (Editor → Administrar plantillas de exportación).

```bash
tools/export_web.sh
```

Agrega el preset "Web" a `export_presets.cfg` si no está (sin tocar el de Android) y deja todo en `build/web/`. También se puede hacer desde Proyecto → Exportar → Web.

El preset usa la versión **sin hilos**, que es la que Godot recomienda: no pide los encabezados COOP/COEP y funciona en itch.io y en GitHub Pages. Pesa unos 40 MB sin comprimir y unos 10 MB comprimido. Viene como app instalable (PWA): desde el navegador del celu se puede "Agregar a la pantalla de inicio" y abre en horizontal.

Probar en tu compu antes de publicar (WebRTC funciona en `localhost` sin HTTPS):

```bash
cd build/web && python3 -m http.server 8000
# abrir dos pestañas en http://localhost:8000/?signal=ws://localhost:8787
```

## 4. Publicar

**itch.io** (lo más simple): crear un proyecto nuevo, tipo HTML. Subir un `.zip` con el contenido de `build/web/` (con `index.html` en la raíz) y marcar "This file will be played in the browser". Tamaño de la ventana: 1920 × 1080 con el botón de pantalla completa, o "Automatically start on page load" y "Mobile friendly" en horizontal. itch.io no comprime al vuelo, así que la primera carga baja los 40 MB.

**GitHub Pages**: subir `build/web/` a una rama `gh-pages` (o a una carpeta `docs/` de otro repo) y activar Pages en la configuración del repo. Pages comprime con gzip, así que baja unos 10 MB. Ojo: publica el juego para cualquiera con el link.

En los dos casos la página tiene que ser **HTTPS** (lo son), porque el navegador pide HTTPS para WebRTC y el servidor de salas tiene que ser `wss://`.

## Android (APK) y online

El APK juega online con el plugin oficial **webrtc-native**, que ya viene en `addons/webrtc_native/` (v1.2.2, MIT; Android arm64 y x86_64, Linux y Windows de 64 bits). El export web lo excluye porque el navegador ya trae WebRTC. Un celu con el APK puede jugar contra otro en la web. Más detalles en `docs/MOBILE_EXPORT.md`.

## Qué falta probar

- Rendimiento y audio en celulares reales, sobre todo iPhone (Safari): el audio arranca recién después del primer toque.
- Una partida entre dos redes distintas (por ejemplo, WiFi de casa contra datos del celu), con y sin TURN.
