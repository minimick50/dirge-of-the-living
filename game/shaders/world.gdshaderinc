global uniform sampler2D corrupt_map : filter_linear, repeat_disable;
global uniform sampler2D world_noise : filter_linear_mipmap, repeat_enable;
global uniform float world_size;
global uniform vec4 soul_color : source_color;
global uniform vec3 player_pos; global uniform vec4 eye_line; // your head, and whether anybody is looking at it
global uniform float haze; // how thick the air is
global uniform float wind;
global uniform float wet; // how much of it is still lying about
global uniform sampler2D trail_map : filter_linear, repeat_enable;

// how far down this ground has been trodden, near you
float trodden(vec2 xz) { vec2 d = abs(xz - player_pos.xz); return textureLod(trail_map, xz / 96.0, 0.0).r * smoothstep(46.0, 38.0, max(d.x, d.y)); }

global uniform sampler2D crack_map : filter_linear_mipmap_anisotropic, repeat_enable;
// split ground, p in metres on it: the great cracks, the lesser ones, which plate, and hairlines
vec4 cracked(vec2 p) { float w = texture(world_noise, p * 0.011 + 0.19).r; return mix(texture(crack_map, p * 0.105), texture(crack_map, mat2(vec2(0.6, 0.8), vec2(-0.8, 0.6)) * p * 0.079 + 0.61), smoothstep(0.48, 0.52, w)); }
global uniform sampler2D vein_map : filter_linear_mipmap_anisotropic, repeat_enable;
// the curse under the skin of a thing, p in metres on its surface: how bright it is here, how black it has gone around it
vec2 curse(vec2 p) {
	float w = texture(world_noise, p * 0.013 + 0.71).r; vec4 a = texture(vein_map, p * 0.135), b = texture(vein_map, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 0.088 + 0.37); vec4 v = mix(a, b, smoothstep(0.47, 0.53, w));
	float beat = 0.5 + 0.5 * sin(v.g * 17.0 - TIME * 1.25 + v.a * 6.28); beat *= beat; return vec2(v.r * v.r * (0.20 + 0.85 * beat * beat), v.b);
}
float corrupt_at(vec2 xz) { return textureLod(corrupt_map, xz / world_size + 0.5, 0.0).r; }
// crisp, noisy frontier from the soft map
float corrupt_edge(vec2 xz, out float line) {
	float c = corrupt_at(xz); float n = textureLod(world_noise, xz * 0.031, 0.0).r * 0.6 + textureLod(world_noise, xz * 0.13, 0.0).r * 0.4;
	float k = smoothstep(0.42, 0.62, c + (n - 0.5) * 0.42); line = pow(clamp(k * (1.0 - k) * 4.0, 0.0, 1.0), 5.0); return k;
}
