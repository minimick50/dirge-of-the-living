shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
#include "res://shaders/world.gdshaderinc"
// everything that flowers: one face to a petal, seen from both sides. It moves with the grass, and makes way for you
varying float cor; varying vec3 wp;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; float size = length(MODEL_MATRIX[1].xyz); float free = UV.y * size; // how far it can lean, in metres. Nothing, for what has been cut
	vec2 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; vec2 root = o.xz + (w - o.xz) * 0.9; cor = smoothstep(0.42, 0.62, corrupt_at(w));
	float g = sin(TIME * 1.3 + root.x * 0.11 + root.y * 0.07 + sin(root.y * 0.05) * 2.0) * 0.6 + sin(TIME * 3.1 + root.x * 0.9 + root.y + UV.x * 6.283) * 0.18;
	vec3 off = vec3(0.34, 0.0, 0.16) * (g + 0.35) * free * wind; vec2 pd = w - player_pos.xz; float pl = length(pd); float by = step(abs(player_pos.y - o.y), 2.5);
	off.xz += normalize(pd + 0.001) * smoothstep(1.1, 0.2, pl) * free * 0.75 * by; off.y = -(smoothstep(1.0, 0.25, pl) * 0.45 * by + cor * 0.16 + abs(g) * 0.03 * wind) * free;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(off, 0.0)).xyz; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)) * (0.82 + 0.36 * texture(world_noise, vec2(wp.x + wp.z, wp.y) * 0.05).r); float ns = texture(world_noise, wp.xz * 0.11 + wp.y * 0.13).r;
	vec3 d = mix(vec3(dot(c, vec3(0.33))) * vec3(0.42, 0.4, 0.46), vec3(0.018, 0.016, 0.022), smoothstep(0.45, 0.62, ns)); c = mix(c, d, cor * 0.88);
	ALBEDO = c * mix(0.5, 1.0, COLOR.a); BACKLIGHT = c * 0.18 * (1.0 - cor); AO = COLOR.a; AO_LIGHT_AFFECT = 0.4; ROUGHNESS = 0.75; SPECULAR = 0.25; EMISSION = soul_color.rgb * cor * smoothstep(0.55, 0.72, ns) * 0.02;
}
