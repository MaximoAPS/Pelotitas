shader_type canvas_item;
// Piso de la arena: losas de piedra con bisel, variación por losa, grietas finas, charcos de luz
// del color del tema, emblema central que late y viñeta. Original del proyecto.
uniform vec4 floor_a : source_color = vec4(0.20, 0.22, 0.35, 1.0);
uniform vec4 floor_b : source_color = vec4(0.25, 0.28, 0.43, 1.0);
uniform vec4 line_color : source_color = vec4(0.45, 0.52, 0.75, 1.0);
uniform vec2 size = vec2(1440.0, 810.0);
uniform float tile = 90.0;
uniform float danger = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.07; a *= 0.5; }
	return v;
}

void fragment() {
	vec2 px = UV * size;
	vec2 cell = floor(px / tile);
	vec2 f = fract(px / tile);
	float h = hash(cell);
	// Color de la losa: damero suave + variación propia + manchas.
	float checker = mod(cell.x + cell.y, 2.0);
	vec3 col = mix(floor_a.rgb, floor_b.rgb, checker * 0.55 + (h - 0.5) * 0.35);
	col *= 0.9 + 0.2 * fbm(px * 0.018 + h * 9.0);
	// Bisel: luz arriba-izquierda, sombra abajo-derecha, junta oscura.
	float bev = 0.06;
	float lit = smoothstep(bev, 0.0, f.x) + smoothstep(bev, 0.0, f.y);
	float shade = smoothstep(1.0 - bev, 1.0, f.x) + smoothstep(1.0 - bev, 1.0, f.y);
	col += vec3(0.07) * clamp(lit, 0.0, 1.0);
	col *= 1.0 - 0.28 * clamp(shade, 0.0, 1.0);
	vec2 e = abs(f - 0.5);
	float grout = smoothstep(0.488, 0.5, max(e.x, e.y));
	col = mix(col, floor_a.rgb * 0.45, grout * 0.85);
	// Grietas finas en algunas losas.
	float crack = smoothstep(0.012, 0.0, abs(fbm(px * 0.025 + cell * 3.1) - 0.5)) * step(0.86, h);
	col = mix(col, floor_a.rgb * 0.6, crack * 0.35);
	// Charcos de luz del tema y emblema central.
	vec2 c = UV - 0.5;
	vec2 ca = c * vec2(size.x / size.y, 1.0);
	float pool = 0.0;
	pool += smoothstep(0.42, 0.0, length(ca - vec2(-0.55, -0.22)));
	pool += smoothstep(0.42, 0.0, length(ca - vec2(0.55, 0.22)));
	pool += 0.7 * smoothstep(0.32, 0.0, length(ca));
	col += line_color.rgb * pool * 0.07;
	float r = length(ca);
	float pulse = 0.6 + 0.4 * sin(TIME * 1.6);
	float ring1 = smoothstep(0.005, 0.0, abs(r - 0.18));
	float ring2 = smoothstep(0.004, 0.0, abs(r - 0.15));
	float ang = atan(ca.y, ca.x);
	float ticks = step(0.92, fract(ang / 6.2831853 * 24.0)) * smoothstep(0.012, 0.0, abs(r - 0.205));
	col = mix(col, line_color.rgb, (ring1 * 0.55 + ring2 * 0.3 + ticks * 0.5) * pulse);
	// Viñeta y peligro cuando la arena se achica.
	float vig = smoothstep(0.9, 0.25, length(c * vec2(1.0, size.y / size.x) * 1.6));
	col *= 0.72 + 0.32 * vig;
	col = mix(col, vec3(0.65, 0.1, 0.08), danger * (1.0 - vig) * (0.45 + 0.15 * sin(TIME * 4.0)));
	COLOR = vec4(col, 1.0);
}
