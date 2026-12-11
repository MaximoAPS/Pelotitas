shader_type canvas_item;
// Orbe brillante para tiros y partículas: núcleo blanco + halo del color.
uniform vec4 tint : source_color = vec4(1.0);
uniform float core = 0.35;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float halo = pow(clamp(1.0 - r, 0.0, 1.0), 1.6);
	float c = smoothstep(core + 0.08, core - 0.04, r);
	vec3 col = mix(tint.rgb, vec3(1.0), c * 0.85);
	COLOR = vec4(col, clamp(halo + c, 0.0, 1.0) * tint.a);
}
