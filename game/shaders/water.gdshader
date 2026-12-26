shader_type spatial;
render_mode cull_disabled, depth_draw_always;
#include "res://shaders/world.gdshaderinc"
uniform sampler2D height_t : filter_linear, repeat_disable; uniform float hn = 1025.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 u = (wp.xz / world_size + 0.5) * (hn - 1.0) / hn + 0.5 / hn; float d = -texture(height_t, u).r; float cor = smoothstep(0.3, 0.7, corrupt_at(wp.xz * 1.35));
	vec2 a = wp.xz * 0.045 + TIME * vec2(0.011, 0.007), b = wp.xz * 0.11 - TIME * vec2(0.013, -0.009); float h1 = texture(world_noise, a).r, h2 = texture(world_noise, b).g; float e = 0.012; vec2 g = vec2(texture(world_noise, a + vec2(e, 0)).r - h1, texture(world_noise, a + vec2(0, e)).r - h1) * 1.3 + vec2(texture(world_noise, b + vec2(e, 0)).g - h2, texture(world_noise, b + vec2(0, e)).g - h2) * 0.55;
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y)); NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); vec3 deep = mix(vec3(0.012, 0.03, 0.036), vec3(0.008, 0.012, 0.014), cor); vec3 sh = mix(vec3(0.05, 0.085, 0.075), vec3(0.012, 0.05, 0.036), cor);
	float foam = smoothstep(0.55, 0.1, d + sin(TIME * 0.8 + h1 * 9.0) * 0.12) * smoothstep(0.42, 0.6, h2); ALBEDO = mix(mix(sh, deep, clamp(d * 0.28, 0.0, 1.0)), vec3(0.55), foam * 0.5); ROUGHNESS = mix(mix(0.06, 0.34, smoothstep(18.0, 190.0, length(VERTEX))), 0.6, foam); SPECULAR = 0.7; METALLIC = 0.0; ALPHA = clamp(0.35 + d * 0.5, 0.0, 0.97); EMISSION = soul_color.rgb * cor * smoothstep(0.62, 0.78, h1 * 0.6 + h2 * 0.4) * 0.22;
}
