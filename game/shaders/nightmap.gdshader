shader_type canvas_item;
// the page of the book with the sky on it
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable; uniform vec4 soul : source_color = vec4(0.2, 1.0, 0.6, 1.0); uniform vec2 px = vec2(1198.0, 620.0);
void fragment() {
	vec2 p = UV * px / 620.0; float n = texture(noise_t, p * 0.35 + vec2(TIME * 0.002, 0.0)).r * 0.6 + texture(noise_t, p * 0.9 - vec2(0.0, TIME * 0.003)).r * 0.4;
	vec3 c = mix(vec3(0.012, 0.016, 0.03), vec3(0.03, 0.05, 0.085), smoothstep(0.35, 0.75, n)) + soul.rgb * 0.045 * smoothstep(0.55, 0.9, n);
	vec2 g = floor(p * 26.0); vec2 f = fract(p * 26.0) - 0.5; float r = fract(sin(dot(g, vec2(12.98, 78.23))) * 43758.5); vec2 o = vec2(fract(r * 91.7), fract(r * 37.3)) * 0.6 - 0.3;
	c += vec3(0.7, 0.8, 1.0) * step(0.84, r) * smoothstep(0.1 * fract(r * 53.0) + 0.02, 0.0, length(f - o)) * (0.35 + 0.3 * sin(TIME * 1.5 + r * 80.0));
	vec2 e = min(UV, 1.0 - UV) * px; COLOR = vec4(c * smoothstep(0.0, 60.0, min(e.x, e.y) + 26.0), 1.0);
}
