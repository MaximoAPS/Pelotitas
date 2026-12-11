extends Control
class_name SkillBadge
## Círculo con el ícono de una habilidad, su color de elemento y puntos de rango.
## state: "owned", "available" (se puede aprender), "locked".

var skill_id: String = ""
var rank: int = 0
var max_rank: int = 3
var state: String = "owned"
var selected: bool = false
var equipped_tag: String = ""

signal tapped(id: String)


func setup(id: String, diameter: float, p_rank: int = 0, p_state: String = "owned") -> SkillBadge:
	skill_id = id
	rank = p_rank
	max_rank = 1 if SkillCatalog.type_of(id) == "passive" else SkillCatalog.MAX_RANK
	state = p_state
	custom_minimum_size = Vector2(diameter, diameter)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()
	return self


## Hace que el círculo responda al toque (emite tapped).
func make_clickable() -> SkillBadge:
	mouse_filter = Control.MOUSE_FILTER_STOP
	return self


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not event.pressed:
		if Rect2(Vector2.ZERO, size).has_point(event.position):
			Sfx.play("click", 0.6, 0.1)
			tapped.emit(skill_id)
			accept_event()


func refresh(p_rank: int, p_state: String, p_selected: bool = false, tag: String = "") -> void:
	rank = p_rank
	state = p_state
	selected = p_selected
	equipped_tag = tag
	queue_redraw()


static func tint_for(id: String) -> Color:
	var el := SkillCatalog.element_of(id)
	if el < 0:
		return Color(0.6, 0.55, 0.85)
	return GameRules.element_palette(el)[0]


static func icon_for(id: String) -> String:
	var t := SkillCatalog.type_of(id)
	if t == "passive":
		return "passive"
	return str(SkillCatalog.info(id).get("icon", "shot"))


func _draw() -> void:
	var r := minf(size.x, size.y) * 0.5
	var c := size * 0.5
	var tint := tint_for(skill_id)
	var locked := state == "locked"
	var bg := tint.darkened(0.55) if not locked else Color(0.16, 0.17, 0.25)
	if selected:
		draw_circle(c, r, Color(1, 0.92, 0.45))
	draw_circle(c, r * (0.9 if selected else 1.0), Color(0, 0, 0, 0.35))
	draw_circle(c, r * (0.86 if selected else 0.94), bg)
	var ring := tint if not locked else Color(0.35, 0.37, 0.5)
	if state == "available":
		ring = Color(1, 0.92, 0.45)
	draw_arc(c, r * (0.86 if selected else 0.94), 0.0, TAU, 40, ring, maxf(3.0, r * 0.08), true)
	var icon_col := Color(1, 1, 1, 0.95) if not locked else Color(0.5, 0.52, 0.65)
	if SkillCatalog.type_of(skill_id) == "passive" and not locked:
		icon_col = tint.lightened(0.4)
	SkillIcon.draw(self, icon_for(skill_id), c - Vector2(0, r * 0.08), r * 0.42, icon_col)
	# Puntos de rango abajo.
	if max_rank > 1 or rank > 0:
		var n := max_rank
		var gap := r * 0.26
		for i in n:
			var p := c + Vector2((float(i) - (n - 1) * 0.5) * gap, r * 0.62)
			draw_circle(p, r * 0.09, Color(1, 0.92, 0.45) if i < rank else Color(1, 1, 1, 0.22))
	if locked:
		var lc := c + Vector2(r * 0.58, -r * 0.58)
		draw_circle(lc, r * 0.24, Color(0.1, 0.11, 0.18))
		draw_rect(Rect2(lc + Vector2(-r * 0.11, -r * 0.02), Vector2(r * 0.22, r * 0.16)), Color(0.75, 0.77, 0.9))
		draw_arc(lc + Vector2(0, -r * 0.03), r * 0.08, PI, TAU, 8, Color(0.75, 0.77, 0.9), r * 0.04, true)
	if not equipped_tag.is_empty():
		var font := Ui.FONT_TITLE
		var fs := int(r * 0.42)
		var tc := c + Vector2(-r * 0.75, -r * 0.55)
		draw_circle(tc, r * 0.28, Color(1, 0.92, 0.45))
		var w := font.get_string_size(equipped_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, tc + Vector2(-w * 0.5, fs * 0.36), equipped_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Ui.INK)
