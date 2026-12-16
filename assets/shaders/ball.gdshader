shader_type canvas_item;
// Cuerpo de pelotita: patrón elemental animado + sombreado esférico. Arte original del proyecto.
// element: 0 fuego, 1 agua, 2 tierra, 3 aire.
uniform int element = 0;
uniform vec4 base_color : source_color = vec4(1.0, 0.3, 0.0, 1.0);
uniform vec4 accent_color : source_color = vec4(1.0, 0.8, 0.2, 1.0);
uniform float flash = 0.0;
uniform float seed = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; }
	return v;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float edge = fwidth(r) * 1.5;
	float mask = 1.0 - smoothstep(1.0 - edge, 1.0, r);
	if (mask <= 0.0) { discard; }
	// Pseudo-esfera: deformar coordenadas para que el patrón "envuelva".
	vec2 sp = p / (1.0 + sqrt(max(0.0, 1.0 - r * r)));
	float t = TIME + seed * 10.0;
	float pat = 0.0;
	if (element == 0) {
		pat = fbm(sp * 3.0 + vec2(0.0, t * 1.6));
		pat = smoothstep(0.35, 0.85, pat + (0.3 - p.y * 0.25));
	} else if (element == 1) {
		float w = sin((sp.x * 6.0 + sin(sp.y * 5.0 + t * 1.5)) + t) * 0.5 + 0.5;
		pat = smoothstep(0.55, 0.95, w * fbm(sp * 4.0 + t * 0.3) * 1.6);
	} else if (element == 2) {
		float n = fbm(sp * 4.5 + seed);
		float cracks = smoothstep(0.02, 0.0, abs(fbm(sp * 3.0 + 7.0 + seed) - 0.5) - 0.01);
		pat = smoothstep(0.45, 0.7, n) * 0.6 - cracks * 0.8;
	} else {
		float ang = atan(sp.y, sp.x);
		float swirl = sin(ang * 3.0 + length(sp) * 9.0 - t * 4.0) * 0.5 + 0.5;
		pat = smoothstep(0.5, 1.0, swirl * fbm(sp * 3.0 + t * 0.5) * 1.8);
	}
	vec3 col = mix(base_color.rgb, accent_color.rgb, clamp(pat, -0.5, 1.0));
	// Luz de arriba-izquierda + borde oscuro + brillo especular.
	vec3 n3 = vec3(p, sqrt(max(0.0, 1.0 - r * r)));
	float light = clamp(dot(n3, normalize(vec3(-0.45, -0.6, 0.65))), 0.0, 1.0);
	col *= 0.55 + 0.6 * light;
	col *= mix(1.0, 0.6, smoothstep(0.7, 1.0, r));
	float spec = pow(clamp(dot(n3, normalize(vec3(-0.35, -0.55, 0.75))), 0.0, 1.0), 24.0);
	col += vec3(spec) * 0.55;
	float rim = smoothstep(0.82, 0.97, r) * (1.0 - smoothstep(0.97, 1.0, r));
	col = mix(col, accent_color.rgb, rim * 0.35);
	col = mix(col, vec3(1.0), flash);
	COLOR = vec4(col, mask * base_color.a);
}
