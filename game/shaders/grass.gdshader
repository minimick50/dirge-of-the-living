shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
#include "res://shaders/world.gdshaderinc"
uniform sampler2D height_t : filter_linear, repeat_disable;
uniform sampler2D splat1 : filter_linear, repeat_disable;
uniform sampler2D biome : filter_linear, repeat_disable;
uniform float hn = 1025.0; uniform float fade0 = 20.0; uniform float fade1 = 30.0; uniform float near0 = 0.0; uniform bool wheat = false; uniform float tall = 1.0; uniform float fine = 0.0; // half as wide as a blade of the nearest kind is
uniform vec3 centre; uniform vec4 mown[5];  // where somebody has been over it with a scythe: middle, and half the size
varying float cor; varying vec3 tint; varying float t; varying vec3 head; varying float over;
void vertex() {
	vec2 w = MODEL_MATRIX[3].xz; vec2 u = (w / world_size + 0.5) * (hn - 1.0) / hn + 0.5 / hn;
	vec4 bm = textureLod(biome, u, 0.0); float wh = textureLod(splat1, u, 0.0).g; float r = fract(sin(dot(floor(w * 7.0), vec2(12.98, 78.23))) * 43758.5), r2 = fract(r * 97.3);
	float dens = wheat ? step(0.45, wh) : step(r, bm.a * 1.15); float dd = distance(w, centre.xz); float f = (1.0 - smoothstep(fade0, fade1, dd)) * smoothstep(near0 - 3.0, near0, dd + 0.01);
	cor = smoothstep(0.42, 0.62, corrupt_at(w)); float nz = textureLod(world_noise, w * 0.02, 0.0).r; float s = dens * f * tall * (wheat ? 0.9 + r2 * 0.3 : 0.45 + nz * 0.9 + r2 * 0.4) * mix(1.0, 0.62, cor); for (int i = 0; i < 5; i++) { vec2 q = abs(w - mown[i].xy) - mown[i].zw; s *= mix(0.2, 1.0, smoothstep(-0.8, 0.8, max(q.x, q.y))); }
	float hg = textureLod(height_t, u, 0.0).r;
	if (eye_line.w > 0.5 && !IN_SHADOW_PASS) { // nothing between you and yourself: what stands in the way of the camera is lower there
		vec3 ca = CAMERA_POSITION_WORLD; vec2 ab = eye_line.xz - ca.xz; float k = clamp(dot(w - ca.xz, ab) / max(dot(ab, ab), 0.01), 0.0, 1.0); float off = distance(w, ca.xz + ab * k); float room = mix(ca.y, eye_line.y, k) - 0.35 - hg;
		s = mix(max(min(s, room * 0.8), min(s, 0.24)), s, smoothstep(mix(1.7, 0.5, k), mix(2.9, 1.1, k), off));
	}
	t = UV.y; over = UV.x; head = vec3(UV2, UV.x > 2.5 ? 2.0 : (UV.x > 1.5 ? 1.0 : 0.0)); float a = r * 6.283; vec3 v = VERTEX;
	if (fine > 0.0 && UV.x < 1.5) { // near by there are many and they are thin. Further off that is a flicker: there it is fewer, and they are as wide as a pixel wants them
		float away = smoothstep(5.0, 13.0, dd); if (UV2.y > 9.0) v *= 1.0 - away; v += vec3(cos(UV2.y > 9.0 ? UV2.y - 10.0 : UV2.y), 0.0, sin(UV2.y > 9.0 ? UV2.y - 10.0 : UV2.y)) * (UV.x - 0.5) * 2.0 * fine * (1.0 - UV.y * 0.55) * (wheat ? 0.9 : 0.74) * away;
	}
	v.xz = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * v.xz; v *= s; float hh = hg; if (hh < 0.6) v *= 0.0;
	float g = sin(TIME * 1.3 + w.x * 0.11 + w.y * 0.07 + sin(w.y * 0.05) * 2.0) * 0.6 + sin(TIME * 3.1 + w.x * 0.9 + w.y) * 0.18; v.xz += vec2(0.34, 0.16) * (g + 0.35) * t * t * s * wind * (wheat ? 0.55 : 1.0);
	vec2 pd = w - player_pos.xz; float pl = length(pd); v.xz += normalize(pd + 0.001) * smoothstep(1.2, 0.2, pl) * t * 0.5 * s; v.y *= 1.0 - smoothstep(1.1, 0.3, pl) * 0.5; float tr = smoothstep(0.08, 0.7, trodden(w)); v.y *= 1.0 - tr * (wheat ? 0.86 : 0.74); v.xz += vec2(cos(r2 * 6.283), sin(r2 * 6.283)) * tr * t * s * (wheat ? 0.5 : 0.24);
	tint = wheat ? vec3(0.52, 0.335, 0.095) * (0.8 + r2 * 0.35) : bm.rgb * vec3(0.44, 0.5, 0.25) * (0.75 + nz * 0.5 + (r2 - 0.5) * 0.3);
	if (!wheat) { // no meadow is one colour: some of it has gone over, some of it is in seed, some of it was always that blue
		float pa = textureLod(world_noise, w * 0.0085 + 0.31, 0.0).r, pb = textureLod(world_noise, w * 0.027 + 0.7, 0.0).g; tint *= mix(vec3(1.0), vec3(1.75, 1.24, 0.62), smoothstep(0.5, 0.64, pa) * (0.45 + 0.55 * r2)); tint *= mix(vec3(1.0), vec3(0.68, 0.92, 1.0), smoothstep(0.5, 0.36, pa)); tint *= 0.86 + 0.3 * pb; head.y = r2 < 0.24 * smoothstep(0.42, 0.6, pb) ? 1.0 : 0.0;
	}
	vec3 wp = vec3(w.x + v.x, hh + v.y - 0.03, w.y + v.z); VERTEX = wp - MODEL_MATRIX[3].xyz; NORMAL = normalize(vec3(v.x * 0.35, 1.0, v.z * 0.35));  // tiles are only ever moved, never turned
}
void fragment() {
	float tt = clamp(t, 0.0, 1.0); vec3 c = tint * mix(0.2, wheat ? 1.0 : 0.82, tt);
	if (head.z < 0.5) { // a blade: folded down the middle, dark where it comes out of the ground, and its own colour
		float ac = (over - 0.5) * 2.0; vec3 along = dFdx(VERTEX) * dFdy(over) - dFdy(VERTEX) * dFdx(over); along *= FRONT_FACING ? 1.0 : -1.0; NORMAL = normalize(NORMAL + along / max(length(along), 1e-6) * ac * 0.75);
		c *= mix(0.62, 1.0, smoothstep(0.0, 0.45, tt)) * mix(1.16, 0.84, abs(ac)) * (0.74 + 0.5 * head.x); float lum = dot(c, vec3(0.3, 0.59, 0.11)); c = mix(vec3(lum), c, 1.06);
		c = mix(c, c * vec3(1.22, 1.0, 0.68), step(0.86, head.x) * smoothstep(0.3, 1.0, tt)); // one in seven has begun to dry
	}
	if (!wheat && head.y > 0.5) c = mix(c, vec3(0.36, 0.27, 0.16), smoothstep(0.72, 0.9, tt)); // seed
	if (wheat && head.z > 1.5) { // an ear within reach: two rows of grains, each lower one over the foot of the next, and a bristle from every one of them
		float x = abs(head.x), y = clamp(head.y, 0.0, 1.0), cy = y / 0.64, side = head.x < 0.0 ? 0.0 : 0.5, q = cy * 8.0 + side, pix = fwidth(head.x), lit = -1.0;
		for (int k = 1; k >= 0; k--) {
			float row = floor(q) - float(k), f = q - row, at = (row - side + 0.6) / 8.0, env = smoothstep(-0.03, 0.24, at) * (1.0 - 0.62 * smoothstep(0.55, 1.0, at)) * step(at, 0.96); float gx = (x - (0.15 + 0.10 * (f - 0.6)) * env) / max(0.15 * env, 0.001), gy = (f - 0.72) / 0.86, d = gx * gx + gy * gy;
			if (d < 1.0 && lit < 0.0 && env > 0.02) lit = (0.34 + 0.80 * sqrt(1.0 - d)) * (0.55 + 0.45 * smoothstep(0.0, 0.7, f)) * (1.0 - 0.30 * smoothstep(0.35, 0.0, abs(gx + 0.1)) * step(0.4, f));
		}
		if (lit < 0.0 && x < 0.05 && cy < 0.98) lit = 0.45;
		if (lit < 0.0 && pix < 0.075) for (int k = 0; k < 5; k++) { float at = (floor(q) - float(k) - side + 0.95) / 8.0, b = (y - at * 0.64) / 0.33; if (at < 0.0 || at > 0.98 || b < 0.0 || b > 1.0) continue; if (abs(x - (0.17 + (0.62 - 0.40 * at) * b)) < max(0.017 * (1.0 - 0.7 * b), pix * 0.34)) lit = 0.9; }
		if (lit < 0.0) discard;
		vec3 along = dFdx(VERTEX) * dFdy(head.x) - dFdy(VERTEX) * dFdx(head.x); along *= FRONT_FACING ? 1.0 : -1.0; NORMAL = normalize((FRONT_FACING ? NORMAL : -NORMAL) + along / max(length(along), 1e-6) * head.x * 1.9);
		c = tint * vec3(0.92, 0.86, 0.74) * lit;
	} else if (wheat && head.z > 0.5) { // and one that is not: overlapping grains, ragged at the edges
		float x = abs(head.x); float y = clamp(head.y, 0.0, 1.0); float row = fract(y * 8.0 - x * 0.9); float env = sin(3.1416 * pow(clamp(y * 0.92 + 0.06, 0.0, 1.0), 0.8));
		if (x > env * (0.5 + 0.42 * row)) discard;
		c = tint * (0.55 + 0.55 * smoothstep(0.0, 0.55, row)) * (1.0 - 0.45 * smoothstep(0.12, 0.0, x)) * vec3(1.02, 0.96, 0.86);
	}
	c = mix(c, vec3(0.085, 0.082, 0.096) + vec3(0.075) * tt, cor); ALBEDO = c; ROUGHNESS = 0.8; SPECULAR = 0.12; BACKLIGHT = c * (wheat ? 0.12 : 0.22) * (1.0 - cor); EMISSION = soul_color.rgb * cor * pow(tt, 5.0) * 0.28;
}
