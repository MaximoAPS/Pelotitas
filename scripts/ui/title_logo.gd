extends Control
class_name TitleLogo
## Logo "PELOTITAS": letras gruesas con contorno, cada una con color de elemento
## y un rebote propio. Dibujado con la fuente Inter Black (OFL).

var text: String = "PELOTITAS"
var font_size: int = 150
var outline: int = 26
var _t: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(_text_width(), font_size * 1.25)


func _text_width() -> float:
	return Ui.FONT_TITLE.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 12.0 * text.length()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var font: Font = Ui.FONT_TITLE
	var x := (size.x - _text_width()) * 0.5
	var base_y := size.y * 0.5 + font.get_ascent(font_size) * 0.38
	for i in text.length():
		var ch := text[i]
		var w := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var phase := _t * 3.2 - i * 0.55
		var bounce := absf(sin(phase)) * 22.0
		var squish := 1.0 + maxf(0.0, 0.08 - absf(sin(phase)) * 0.3)
		var pos := Vector2(x, base_y - bounce)
		var pal := GameRules.element_palette(i % 4)
		var col: Color = pal[0].lerp(pal[1], 0.35)
		draw_set_transform(pos + Vector2(w * 0.5, 0), sin(phase * 0.5) * 0.05, Vector2(squish, 1.0 / squish))
		var o := Vector2(-w * 0.5, 0)
		draw_string_outline(font, o + Vector2(0, 12), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline, Color(0, 0, 0, 0.35))
		draw_string_outline(font, o, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline, Ui.INK)
		draw_string(font, o, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)
		draw_set_transform(Vector2.ZERO)
		x += w + 12.0
