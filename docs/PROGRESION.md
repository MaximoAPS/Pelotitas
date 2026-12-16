# Progresión del torneo (niveles 1 a 10)

Cambio del 15/12, a pedido de Maximo: curva de XP más plana sin bajar la dificultad.

- XP para el nivel L: 100 × 1,25^(L−1) (125 para el 2, 745 para el 10; 3.224 en total). Antes ×1,5 (11.233).
- Victoria: 25 + 5 por nivel que el rival te lleva (tope 65, mínimo 5). Derrota: 10 (antes 0).
- Primera victoria contra cada rival: bono de 60 a 240. Con el torneo ganado, cada victoria suma 15 (40 en total).
- Online: la XP usa el nivel de la otra pelotita (antes quedaba el del último rival del torneo).
- Niveles de rivales: 1,1,2,3,3,4,5,5,6,7, el nivel con el que llegás a cada uno si los ganás al primer intento.
  Así la distancia de nivel queda igual que antes y la dificultad no baja.
- Ganando todo al primer intento: terminás el torneo en nivel 7 y llegás al 10 con unas 38 victorias más (antes nivel 5 y unas 380).

Simulación (tests/campaign_probe.tscn, 40 peleas, tu pelotita con la misma habilidad de IA que el rival), % que ganás:

| Rival | Antes | Ahora |
|---|---|---|
| Chispa | 35 | 38 |
| Gota | 45 | 60 |
| Canto Rodado | 48 | 50 |
| Brisa | 35 | 42 |
| Brasa | 22 | 8 |
| Marea Alta | 12 | 20 |
| Peñasco | 15 | 35 |
| Remolino | 2 | 12 |
| Volcán | 5 | 2 |
| Tormenta | 37 | 32 |

Con 40 peleas, la diferencia normal entre dos corridas iguales es de ±15 puntos.
