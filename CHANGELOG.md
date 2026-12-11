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
