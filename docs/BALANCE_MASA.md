# Balance de masa y vida (niveles 1 a 10)

## Regla
- Al subir de nivel, la vitalidad da **+10 HP** o **+0.4 masa** (sobre base 100 HP y masa 1.0).
  Las dos crecen lo mismo en porcentaje: +10% por nivel. En nivel 10, todo vida = 200 HP; todo masa = 5.0.
- La masa cuenta como en un choque: lo que empuja o pega compara las dos masas con
  `GameRules.mass_push_factor(m_a, m_t) = 2*m_a/(m_a+m_t)` (1 con masas iguales, de casi 0 al doble).
  - Explosión de la bola de fuego: usa la masa del tiro.
  - Anillos (Temblor, Vendaval): usan la masa de quien lanza.
  - Embestida: el daño se multiplica por ese factor.
- La masa de tus tiros crece con tu masa (`masa_tiro *= masa_lanzador / 1.0`). El daño del tiro no cambia;
  cambian el empuje y los choques elásticos con otras pelotitas y tiros.
- El daño contra la pared depende solo de la velocidad del choque.
- Banderas para simular: `GameRules.push_scales_with_mass`, `GameRules.shot_mass_scales_with_owner`
  (en `tests/stat_duel.gd`: `STAT_PUSH_MASS=0`, `STAT_SHOT_MASS=0`).

## Simulaciones (tests/stat_duel.tscn, % de victorias del lado con más vida)
Con la física nueva, +0.4 masa contra +10 HP por nivel, 36 escenarios (totales 180/220/260;
perfiles parejo, ataque, defensa, velocidad), 100 partidas cada uno:
- Promedio por nivel: N1 46%, N5 47,5%, N10 63%.
- Por perfil: defensa 44%, parejo 56%, ataque 56%, velocidad 53%.
- El total de puntos casi no cambia el resultado.

Antes (masa sin choques, +0.2 por nivel) la vida ganaba 79 a 83% con +50%.
Una pelotita sale todo vida 1 vez cada 1.024 y todo masa 1 vez cada 1.024.

## Pendiente
- Los rivales de campaña (`campaign.gd`, `rival_stats`) suben todo en vida. Revisar después.
- Habilidades mixtas y niveles 11 a 20: después de cerrar 1 a 10.
