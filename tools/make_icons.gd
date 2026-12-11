extends SceneTree
## Genera los PNG del ícono a partir de icon.svg (arte propio):
##   godot --headless --path . --script res://tools/make_icons.gd
## Salida en assets/icons/: ícono de 192 y 512, y las capas del ícono adaptable de Android
## (432 px: frente con las pelotitas y fondo liso).

func _init() -> void:
	var svg := FileAccess.get_file_as_bytes("res://icon.svg")
	for size in [192, 512]:
		var img := Image.new()
		img.load_svg_from_buffer(svg, float(size) / 512.0)
		img.save_png("res://assets/icons/icon_%d.png" % size)
	# Ícono adaptable: Android recorta un círculo del centro (66% del lado), así que el frente
	# va más chico y centrado, sobre un fondo del mismo azul oscuro.
	# Frente: el mismo dibujo sin el fondo, achicado al 72% para que entre en el recorte.
	var text := svg.get_string_from_utf8()
	var no_bg := text.replace('<rect x="0" y="0" width="512" height="512" rx="112" fill="url(#bg)"/>', "")
	var art := Image.new()
	art.load_svg_from_buffer(no_bg.to_utf8_buffer(), 432.0 * 0.72 / 512.0)
	var fg := Image.create(432, 432, false, Image.FORMAT_RGBA8)
	fg.fill(Color(0, 0, 0, 0))
	var off := (Vector2i(432, 432) - art.get_size()) / 2
	fg.blend_rect(art, Rect2i(Vector2i.ZERO, art.get_size()), off)
	fg.save_png("res://assets/icons/adaptive_foreground_432.png")
	var bg := Image.create(432, 432, false, Image.FORMAT_RGBA8)
	bg.fill(Color8(0x1c, 0x22, 0x50))
	bg.save_png("res://assets/icons/adaptive_background_432.png")
	print("[make_icons] listo")
	quit()
