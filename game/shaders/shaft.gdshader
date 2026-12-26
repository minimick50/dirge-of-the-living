shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://shaders/world.gdshaderinc"
// daylight with dust in it
instance uniform float moon = 0.0; // the window is broken, and this is only the night coming in
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = texture(world_noise, wp.zy * 0.05 + vec2(TIME * 0.006, -TIME * 0.004)).r, m = texture(world_noise, wp.xz * 0.6 + vec2(-TIME * 0.02, wp.y * 0.6 + TIME * 0.015)).g; float e = smoothstep(0.0, 0.42, UV.x) * smoothstep(1.0, 0.58, UV.x); float near = smoothstep(0.6, 3.5, distance(wp, CAMERA_POSITION_WORLD));
	ALBEDO = mix(mix(vec3(1.0, 0.78, 0.45), vec3(1.0, 0.7, 0.42), UV.y), vec3(0.32, 0.5, 1.0), moon); ALPHA = e * near * smoothstep(0.0, 0.1, UV.y) * (1.0 - 0.8 * UV.y) * (0.3 + 0.9 * n) * 0.16 + e * near * pow(m, 14.0) * 1.2 * (1.0 - UV.y); ALPHA *= 1.0 - 0.45 * moon;
}
