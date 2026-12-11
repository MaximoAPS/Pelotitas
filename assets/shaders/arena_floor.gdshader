shader_type canvas_item;
// Piso de la arena: baldosas suaves, viñeta y un pulso tenue. Original del proyecto.
uniform vec4 floor_a : source_color = vec4(0.20, 0.22, 0.35, 1.0);
uniform vec4 floor_b : source_color = vec4(0.25, 0.28, 0.43, 1.0);
uniform vec4 line_color : source_color = vec4(0.45, 0.52, 0.75, 1.0);
uniform vec2 size = vec2(1440.0, 810.0);
uniform float tile = 90.0;
uniform float danger = 0.0;

void fragment() {
	vec2 px = UV * size;
	vec2 cell = floor(px / tile);
	float checker = mod(cell.x + cell.y, 2.0);
	vec3 col = mix(floor_a.rgb, floor_b.rgb, checker * 0.5);
	vec2 f = abs(fract(px / tile) - 0.5);
	float grid = smoothstep(0.485, 0.5, max(f.x, f.y));
	col = mix(col, line_color.rgb, grid * 0.25);
	vec2 c = UV - 0.5;
	float ring = abs(length(c * vec2(size.x / size.y, 1.0)) - 0.18);
	col = mix(col, line_color.rgb, smoothstep(0.006, 0.0, ring) * 0.35);
	float vig = smoothstep(0.85, 0.2, length(c * vec2(1.0, size.y / size.x) * 1.6));
	col *= 0.8 + 0.25 * vig;
	col = mix(col, vec3(0.6, 0.12, 0.1), danger * (1.0 - vig) * 0.5);
	COLOR = vec4(col, 1.0);
}
