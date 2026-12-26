shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
#include "res://shaders/world.gdshaderinc"
uniform sampler2D alb : source_color, filter_linear_mipmap, repeat_disable;
uniform float flutter = 1.0; uniform float bare = 1.0; uniform vec4 tint : source_color = vec4(1.0);
varying float cor; varying float rnd; varying vec3 wp; varying flat vec3 turn; uniform float fall = 0.0; // 1 for the kind that turns
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; cor = smoothstep(0.42, 0.62, corrupt_at(o.xz)); vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wp = w; rnd = fract(sin(dot(o.xz, vec2(12.98, 78.23))) * 43758.5);
	float r2 = fract(rnd * 57.31), r3 = fract(rnd * 911.7); turn = mix(vec3(1.12, 1.03, 0.78), vec3(0.82, 0.98, 0.98), r2); float autumn = fall * smoothstep(265.0, 150.0, distance(o.xz, vec2(-370.0, 215.0))) * smoothstep(0.18, 0.45, r3 * 0.6 + textureLod(world_noise, o.xz * 0.006, 0.0).r * 0.6);
	turn = mix(turn, r2 < 0.45 ? vec3(1.75, 0.98, 0.34) : (r2 < 0.78 ? vec3(1.9, 0.62, 0.26) : vec3(1.55, 0.36, 0.24)), autumn * 0.85);
	float g = sin(TIME * 0.9 + o.x * 0.05 + o.z * 0.04) * 0.5 + 0.5; float h = max(VERTEX.y, 0.0); vec3 off = vec3(1.0, 0.0, 0.45) * (g * 0.012 * h * h * 0.09 + 0.05 * flutter * sin(TIME * 2.7 + w.x * 1.3 + w.y * 0.9 + w.z) * smoothstep(0.0, 2.0, h)) * wind;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(off, 0.0)).xyz;
}
void fragment() {
	vec4 a = texture(alb, UV); float th = 0.42; float n = texture(world_noise, UV * 0.6 + wp.xz * 0.07 + wp.y * 0.05).g; if (a.a < th || n < cor * 0.62 * bare) discard;
	float near = smoothstep(1.0, 3.4, length(VERTEX)); // leaves in your face thin out a tuft at a time, and so do any between you and yourself
	if (eye_line.w > 0.0 && !IN_SHADOW_PASS) { vec3 e = eye_line.xyz - CAMERA_POSITION_WORLD; float k = dot(wp - CAMERA_POSITION_WORLD, e) / dot(e, e); float far = length(wp - CAMERA_POSITION_WORLD - e * clamp(k, 0.0, 1.0)); near = min(near, max(smoothstep(0.75, 2.1, far), smoothstep(0.92, 1.1, k))); }
	if (near < 1.0 && smoothstep(0.30, 0.70, texture(world_noise, vec2(wp.x + wp.y * 0.71, wp.z - wp.y * 0.53) * 0.9).g) + 0.02 > near * 1.04) discard; // twig by twig, and in no pattern
	vec3 c = a.rgb * pow(max(COLOR.rgb, vec3(0.0)), vec3(1.6)) * 1.5 * tint.rgb * (0.8 + rnd * 0.4) * turn; c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(0.5, 0.42, 0.42) * 0.6, cor);
	NORMAL = normalize(FRONT_FACING ? NORMAL : mix(-NORMAL, NORMAL, 0.75)); ALBEDO = c * mix(0.4, 1.0, COLOR.a); ROUGHNESS = 0.85; SPECULAR = 0.15; BACKLIGHT = c * 0.7 * (1.0 - cor); EMISSION = soul_color.rgb * cor * smoothstep(0.62, 0.7, n) * 0.05;
}
