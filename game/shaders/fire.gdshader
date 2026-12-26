shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://shaders/world.gdshaderinc"
// flames on three crossed sheets: noise drawn upward, narrowing as it goes. The colour of a hearth, until the land is yours
varying vec3 at; varying float cor;
void vertex() { at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz; cor = max(smoothstep(0.4, 0.7, corrupt_at(at.xz)), UV2.y); }
void fragment() {
	float x = UV.x * 2.0 - 1.0; float y = 1.0 - UV.y; float s = fract((at.x + at.z) * 0.173) * 7.0 + UV2.x; float a = texture(world_noise, vec2(x * 0.16 + s, y * 0.2 - TIME * 0.62 - s)).r, b = texture(world_noise, vec2(x * 0.34 - s, y * 0.42 - TIME * 1.05)).g;
	x += (a - 0.5) * 1.5 * y + sin(TIME * 2.3 + s + y * 3.0) * 0.09 * y; float w = 0.8 * sqrt(clamp(y * 7.0, 0.0, 1.0)) * pow(clamp(1.0 - y * 0.94, 0.0, 1.0), 0.75); float d = 1.0 - abs(x) / max(w, 0.001); float f = clamp(d * 1.5, 0.0, 1.0) * smoothstep(0.1, 0.62, a * 0.5 + b * 0.5 + (1.0 - y) * 0.42 - y * 0.16) * smoothstep(0.0, 0.1, y);
	f *= 0.35 + 0.65 * abs(dot(NORMAL, VIEW)); vec3 c = mix(vec3(0.85, 0.12, 0.015), vec3(1.0, 0.48, 0.1), smoothstep(0.1, 0.5, f)); c = mix(c, vec3(1.0, 0.86, 0.5), smoothstep(0.5, 0.95, f)); vec3 g = mix(soul_color.rgb * 0.5, mix(soul_color.rgb, vec3(1.0), 0.4), smoothstep(0.2, 0.9, f));
	ALBEDO = mix(c, g, cor) * 1.15; ALPHA = clamp(f * 0.95, 0.0, 1.0);
}
