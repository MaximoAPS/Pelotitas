class_name ArenaTheme
## Paletas de la arena según el elemento del rival: cada torneo se ve distinto sin cambiar el mapa.
## Original del proyecto. Claves: floor_a, floor_b, glow, wall, pillar, bg, ambient, name.

static func of(element: int) -> Dictionary:
	match element:
		0:
			return {"name": "Caldera", "ambient": "embers",
				"floor_a": Color(0.20, 0.11, 0.11), "floor_b": Color(0.27, 0.15, 0.13),
				"glow": Color(1.0, 0.45, 0.15), "wall": Color(0.40, 0.20, 0.17),
				"pillar": Color(0.44, 0.28, 0.24), "bg": Color(0.09, 0.04, 0.05)}
		1:
			return {"name": "Laguna", "ambient": "bubbles",
				"floor_a": Color(0.08, 0.18, 0.26), "floor_b": Color(0.11, 0.24, 0.32),
				"glow": Color(0.30, 0.80, 1.0), "wall": Color(0.15, 0.30, 0.43),
				"pillar": Color(0.30, 0.45, 0.56), "bg": Color(0.02, 0.07, 0.12)}
		2:
			return {"name": "Cantera", "ambient": "dust",
				"floor_a": Color(0.25, 0.20, 0.14), "floor_b": Color(0.31, 0.25, 0.17),
				"glow": Color(0.98, 0.76, 0.36), "wall": Color(0.42, 0.32, 0.21),
				"pillar": Color(0.52, 0.43, 0.33), "bg": Color(0.08, 0.06, 0.04)}
		_:
			return {"name": "Cumbre", "ambient": "wisps",
				"floor_a": Color(0.19, 0.21, 0.35), "floor_b": Color(0.24, 0.27, 0.43),
				"glow": Color(0.55, 1.0, 0.85), "wall": Color(0.32, 0.30, 0.50),
				"pillar": Color(0.50, 0.50, 0.68), "bg": Color(0.05, 0.05, 0.12)}
