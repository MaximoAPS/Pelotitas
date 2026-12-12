# Cambios

## Rama `version-final` (diciembre de 2026)

Lo que se agregó está resumido en el `README.md`. Acá van las decisiones que se apartan del GDD o que cierran algo que estaba abierto.

### Decisiones que cambian el GDD

- **Audio**: el GDD lo dejaba fuera del MVP. Ahora hay efectos y dos temas de música, sintetizados.
- **Revancha**: el GDD dice que no hay revancha directa. Se mantiene en red. Fuera de línea, la pantalla de resultados ofrece "Revancha" y, en el torneo, "Siguiente: <rival>" o "Reintentar".
- **Pausa**: solo fuera de línea. En red, el botón de pausa ofrece abandonar (gana el rival), como pide §13.
- **Botones**: tres fijos desde el nivel 1 (disparo, Embestida, especial). El árbol cambia qué hay en los botones 2 y 3, nunca cuántos son. Tocar dispara al rival; mantener y arrastrar apunta.
- **Embestida** es neutral y se sube con puntos del elemento dominante.
- **Pasivas**: un solo rango, una equipada a la vez.
- **Explosiones**: la Bola de fuego y el Temblor sí hacen daño en área. Los tiros contra pilares siguen sin daño en área.

### Versión web y juego online

- **Web**: el juego se exporta al navegador (sin hilos, sin encabezados especiales) y se puede instalar como app desde el celu. Pasos en `docs/WEB.md`.
- **Online en lugar de WiFi local**: el GDD pedía host/join por IP en la misma WiFi con ENet. Eso se sacó. Ahora uno crea una sala, el otro entra con un código de 5 números, y la partida va directo entre los dos por WebRTC. El anfitrión sigue mandando la partida, así que no cambió nada del combate en red.
- **Servidor de salas** (`server/`): solo presenta a los jugadores y no ve la partida. Corre en Cloudflare Workers o en Node. Puede repartir credenciales TURN de Cloudflare para redes que bloquean la conexión directa.
- **APK**: juega online con el plugin oficial `webrtc-native`, que ya viene en `addons/webrtc_native/` (la web no lo usa y el export web lo deja afuera).
- **Golpe tardío**: en red, un golpe del rival que llegaba justo después de terminar la pelea podía bajarle la vida al ganador en la pantalla de resultados. Ahora, con la pelea decidida, ya no cuenta.

### Presentación (pasada visual)

- **Arena por elemento**: el GDD tiene una sola Arena de Pilares. Sigue siendo la misma forma; cambia el aspecto según el elemento del rival (en red, el del anfitrión, para que los dos vean lo mismo).
- **Cámara**: antes mostraba la arena entera fija. Ahora se acerca y encuadra a las dos pelotitas, sin pasar nunca de la arena.
- **Reloj**: el GDD lo pide solo en los últimos 30 s. Ahora hay una placa chica siempre visible que crece a los 30 s y late en rojo a los 10 s. La pausa bajó debajo del reloj.
- **Congelado y cámara lenta**: solo fuera de línea; en red el tiempo tiene que ser igual en los dos equipos. Los enfriamientos usan el reloj del juego, así que no se adelantan.
- La pantalla de resultados espera 0,9 s para que se vea la explosión.

### Preguntas abiertas de `docs/DESIGN.md` que quedaron respondidas por el código

- Desconexión: forfeit, gana el que queda. Sin reconexión.
- Recursos: solo enfriamientos, sin maná.
- Mapa: 1920×1080 con pilares (Arena de Pilares).
- Flujo de creación: un diálogo pide el nombre; el elemento y las stats salen al azar, como dice el GDD. Hasta 3 pelotitas.

Las que siguen abiertas (moneda soft, XP por derrota, curva de XP) están en `docs/IDEAS.md`.

### Balance

Los valores del disparo que el GDD marca como fijos (Fuego 30 de daño, Tierra masa 1.5, Viento 2.25× de velocidad) no cambiaron. Se ajustaron los especiales hasta que, en 144 partidas espejo entre bots con las mismas stats, cada elemento ganara entre 42 % y 56 %:

| Valor | Antes | Ahora |
|---|---|---|
| Temblor: radio / daño / enfriamiento | 190 / 14 / 5,5 s | 260 / 20 / 4,5 s |
| Ola: daño / enfriamiento | 10 / 5 s | 14 / 4,5 s |
| Bola de fuego: daño del impacto | 14 | 12 |
| Ráfaga: daño por tiro / enfriamiento | 10 / 4 s | 9 / 4,5 s |

Es balance entre bots; falta confirmarlo con personas.
