#include "res://shaders/world.gdshaderinc"
uniform sampler2D alb : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float metal = 0.0;
uniform float rough_mul = 1.0;
uniform float bump = 1.0;
uniform float weave = 1.0; // how many times finer the pattern is than it was made
uniform float glow = 0.0;
uniform float steady = 0.0; // daylight does not flicker
uniform float spared = 0.0; // 1 = the blight does not grow on it
uniform float glow_soul = 0.0; // 1 = always soul coloured, 0 = turns when corrupted
uniform float cap = 0.0; // a mushroom: lit from inside, so brightest underneath and round the rim
uniform float moss = 0.3;
uniform float textured = 1.0;
uniform float panes = 0.0; // leaded glass: how many diamonds to the metre
uniform float stain = 0.0; // coloured glass: a sun, and its light broken into jewels
uniform float room = 0.0; // there is a room behind the glass, this many times the size of a cottage's, and sometimes somebody in it
varying vec2 at_pane;
uniform float motley = 0.0; // how far one house may be from the next in colour. 1 is whitewash, which gets painted; under that is only weather
varying vec3 wp; varying vec3 wn; varying flat vec3 own; varying flat vec3 foot;
#ifdef BOULDER
// a boulder has no sides to lay a picture on, so the picture comes at it from three, and each shows where the stone looks its way
varying vec3 lp; varying vec3 ln; varying flat vec3 ax; varying flat vec3 ay; varying flat vec3 az;
vec4 about(sampler2D t, vec3 p, vec3 w) { return texture(t, vec2(p.z + 0.37, 0.19 - p.y)) * w.x + texture(t, p.xz + vec2(0.71, 0.43)) * w.y + texture(t, vec2(p.x, -p.y)) * w.z; }
vec2 slope(vec2 c) { c = c * 2.0 - 1.0; return c / sqrt(max(1.0 - dot(c, c), 0.12)); }
vec3 lean(sampler2D t, vec3 p, vec3 w) { vec2 x = slope(texture(t, vec2(p.z + 0.37, 0.19 - p.y)).xy), y = slope(texture(t, p.xz + vec2(0.71, 0.43)).xy), z = slope(texture(t, vec2(p.x, -p.y)).xy); return vec3(0.0, x.y, x.x) * w.x + vec3(y.x, 0.0, -y.y) * w.y + vec3(z.x, z.y, 0.0) * w.z; }
#endif
void vertex() {
	own = vec3(1.0); foot = MODEL_MATRIX[3].xyz;
	if (motley > 0.0) { vec3 o = MODEL_MATRIX[3].xyz; float a = fract(sin(dot(floor(o.xz * 4.0), vec2(12.9898, 78.233))) * 43758.5453), b = fract(a * 57.31), d = fract(a * 911.7);
		vec3 paint = a < 0.34 ? vec3(1.08, 1.02, 0.9) : (a < 0.5 ? vec3(1.12, 0.86, 0.58) : (a < 0.64 ? vec3(1.12, 0.79, 0.57) : (a < 0.78 ? vec3(0.78, 0.88, 0.98) : (a < 0.9 ? vec3(0.84, 0.94, 0.76) : vec3(0.74, 0.7, 0.68))))); own = motley > 0.9 ? mix(vec3(1.0), paint, 0.8) * (0.86 + 0.24 * b) : mix(vec3(1.0), mix(vec3(0.72, 0.76, 0.84), vec3(1.26, 1.04, 0.84), b), motley) * (1.0 + (d - 0.5) * 0.5 * motley); }
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); at_pane = UV2;
#ifdef BOULDER
	vec3 big_ = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)); lp = VERTEX * big_ * 0.13; ln = NORMAL / big_; mat3 q = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX); ax = normalize(q[0]); ay = normalize(q[1]); az = normalize(q[2]);
#endif
}
float h1(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
vec3 inside(vec3 p, vec3 cam, vec3 n, vec2 l, vec3 flame, float cor) {
	// a box behind the wall, looked into along the line of sight. No walls are built: each pixel works out what it would have hit
	n = normalize(vec3(n.x, 0.0, n.z)); vec3 rt = vec3(n.z, 0.0, -n.x); vec3 o = p - rt * l.x - vec3(0.0, l.y, 0.0); float id = dot(floor(o * 2.0 + 0.5), vec3(1.0, 57.0, 113.0)); float a = h1(id), b = h1(id + 3.1), c = h1(id + 7.7);
	vec3 v = normalize(p - cam); vec3 d = vec3(dot(v, rt), v.y, max(-dot(v, n), 0.03)); vec3 q = vec3(l.x + (b - 0.5) * 1.6, l.y, 0.0); vec3 lo = vec3(-1.7, -1.35, 0.0), hi = vec3(1.7, 0.95, 2.7);
	float tx = ((d.x > 0.0 ? hi.x : lo.x) - q.x) / (abs(d.x) < 1e-4 ? 1e-4 : d.x), ty = ((d.y > 0.0 ? hi.y : lo.y) - q.y) / (abs(d.y) < 1e-4 ? 1e-4 : d.y), tz = hi.z / d.z; float t = min(tx, min(ty, tz)); vec3 g = q + d * t;
	vec3 s; if (t == tz) { s = mix(vec3(0.34, 0.2, 0.11), vec3(0.82, 0.7, 0.52), smoothstep(-0.52, -0.5, g.y)); vec2 r = abs(g.xy - vec2((a - 0.5) * 1.8, 0.12)); s = mix(s, vec3(0.16, 0.09, 0.05), step(max(r.x - 0.34, r.y - 0.26), 0.0)); s = mix(s, mix(vec3(0.5, 0.25, 0.12), vec3(0.25, 0.4, 0.42), c), step(max(r.x - 0.28, r.y - 0.2), 0.0)); }
	else if (t == ty) s = d.y < 0.0 ? vec3(0.42, 0.26, 0.14) * (0.7 + 0.3 * step(0.06, fract(g.x * 3.0))) : mix(vec3(0.5, 0.38, 0.24), vec3(0.14, 0.08, 0.04), step(0.72, fract(g.z * 1.5)));
	else { s = vec3(0.7, 0.56, 0.38); float k = floor((g.y + 0.62) * 2.6); s = mix(s, vec3(0.2, 0.11, 0.06), step(-0.62, g.y) * step(fract((g.y + 0.62) * 2.6), 0.12)); s = mix(s, mix(vec3(0.5, 0.14, 0.1), vec3(0.18, 0.3, 0.34), h1(floor(g.z * 9.0) + k * 7.0 + id)), step(-0.62, g.y) * step(g.y, 0.5) * step(0.12, fract((g.y + 0.62) * 2.6)) * step(fract((g.y + 0.62) * 2.6), 0.45 + 0.4 * h1(floor(g.z * 9.0) + k)) * step(0.5, a)); }
	vec3 lamp = vec3((c - 0.5) * 1.4, 0.05, 1.7); vec3 e = g - lamp; s = s * s * 0.62 / (0.42 + dot(e, e) * 0.9); float tl = lamp.z / d.z; vec2 w = q.xy + d.xy * tl - lamp.xy; if (tl < t) s += vec3(1.3) * exp(-dot(w * vec2(1.5, 1.0), w * vec2(1.5, 1.0)) * 90.0);
	// whoever lives here. Nobody does in Low Weir
	float home = step(b, 0.72) * (1.0 - step(0.2, cor)) * step(5.5, p.y * room); float sp = 0.2 + 0.25 * c; float x = (b - 0.5) * 1.3 + sin(TIME * 0.17 * (0.7 + a) + id) * 0.55 + sin(TIME * 0.41 + id) * 0.15; float tp = sp * 2.0 / d.z;
	if (home > 0.5 && tp < t) { vec2 m = q.xy + d.xy * tp - vec2(x, 0.05 + 0.012 * sin(TIME * 1.7 + id)); float tall = (0.9 + 0.2 * h1(id + 1.3)) / room; m.y += (1.0 - 1.0 / room) * 1.25; m /= tall; float head = length((m - vec2(0.0, 0.1)) / vec2(0.1, 0.135)); float by = clamp((-0.04 - m.y) * 3.0, 0.0, 1.0); float body = abs(m.x) / (0.06 + 0.17 * sqrt(by)); float sil = max(smoothstep(1.06, 0.94, head), smoothstep(1.05, 0.93, body) * step(m.y, -0.02)); s = mix(s, s * 0.06 + vec3(0.012, 0.007, 0.004), sil); }
	// curtains
	vec3 cl = mix(vec3(0.72, 0.2, 0.12), vec3(0.8, 0.68, 0.45), step(0.45, h1(id + 5.0))) * (0.62 + 0.3 * sin(l.x * 46.0 + sin(l.y * 7.0 + id) * 1.4)); float drawn = step(0.8, c) * 0.5; s = mix(s, cl * cl * (0.42 + 0.25 * exp(-dot(l, l) * 6.0)), smoothstep(0.0, 0.02, abs(l.x) + drawn - 0.29 - 0.05 * sin(l.y * 5.0 + 1.0) * step(drawn, 0.1)) * step(room, 1.5));
	return s * mix(flame, vec3(1.0), 0.18);
}
void fragment() {
	if (!(dot(NORMAL, NORMAL) > 0.5)) { NORMAL = VIEW; }
#ifdef BOULDER
	vec3 on = normalize(ln); vec3 w = pow(abs(on), vec3(5.0)); w /= w.x + w.y + w.z; float close = smoothstep(16.0, 5.0, -VERTEX.z);
	vec4 a = about(alb, lp, w), n = about(nrm, lp, w); vec3 tilt = lean(nrm, lp, w);
	if (close > 0.0) { tilt = tilt * (1.0 - 0.35 * close) + lean(nrm, lp * 4.7 + 0.31, w) * 0.6 * close; a.rgb *= mix(1.0, clamp(about(alb, lp * 4.7 + 0.31, w).g * 25.9, 0.45, 1.9), close * 0.55); }
#else
	vec4 a = texture(alb, UV), n = texture(nrm, UV * weave);
#endif
	vec3 vc = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)); vec3 c = mix(vec3(1.0), a.rgb, textured) * vc * tint.rgb;
	float ao = COLOR.a, line; float cor = corrupt_edge(wp.xz, line); cor *= 1.0 - spared; line *= 1.0 - spared; vec4 ns = texture(world_noise, wp.xz * 0.11 + wp.y * 0.13); float big = texture(world_noise, vec2(wp.x + wp.z, wp.y) * 0.05).r;
	c *= own; c *= 0.82 + 0.36 * big; float rough = clamp(n.a * rough_mul, 0.04, 1.0);
	float up = smoothstep(0.35, 0.8, wn.y); float ms = moss * smoothstep(0.45, 0.7, big + up * 0.12 - 0.02); c = mix(c, vec3(0.055, 0.072, 0.03), ms * 0.6 * (1.0 - cor));
	float soak = wet * step(rough_mul, 1.25) * clamp(wn.y * 0.6 + 0.5, 0.0, 1.0); c *= 1.0 - soak * 0.3 * textured; rough = mix(rough, rough * 0.45, soak);
	vec3 d = vec3(dot(c, vec3(0.33))) * vec3(0.42, 0.4, 0.46); d = mix(d, vec3(0.018, 0.016, 0.022), smoothstep(0.45, 0.62, ns.r + (1.0 - clamp(wp.y * 0.03, 0.0, 0.3)) * 0.1)); c = mix(c, d, cor * 0.88 * (1.0 - step(0.5, glow)));
	vec3 em = vec3(0.0);
	if (glow > 0.0) { float fl = mix(0.88 + 0.12 * sin(TIME * 5.0 + wp.x * 3.0 + sin(TIME * 13.0 + wp.z)), 1.0, steady); vec3 g = mix(vc, soul_color.rgb, max(glow_soul, cor)); if (panes > 0.0) {
			vec2 q = UV * panes; vec2 k = vec2(q.x + q.y * 0.7, q.x - q.y * 0.7); vec2 cell = floor(k), e = abs(fract(k) - 0.5); vec2 w = fwidth(k) * 0.9 + 0.055; float lead = smoothstep(0.5 - w.x * 1.2, 0.5 - w.x * 0.4, e.x) + smoothstep(0.5 - w.y * 1.2, 0.5 - w.y * 0.4, e.y);
			float h = fract(sin(dot(cell, vec2(12.98, 78.23))) * 43758.5); g *= mix(vec3(1.0), vec3(0.62 + 0.6 * h, 0.7 + 0.34 * fract(h * 7.0), 0.6 + 0.6 * fract(h * 13.0)), 0.75) * (1.0 - 0.9 * clamp(lead, 0.0, 1.0));
			if (room > 0.5) { float far = distance(wp, CAMERA_POSITION_WORLD); if (far < 42.0) { vec3 ins = inside(wp / room, CAMERA_POSITION_WORLD / room, wn, at_pane / room, vc, cor); ins = mix(ins, soul_color.rgb * (0.16 + 0.8 * dot(ins, vec3(0.33))), cor) * (0.86 + 0.24 * h) * (1.0 - 0.9 * clamp(lead, 0.0, 1.0)); g = mix(ins, g, smoothstep(24.0, 42.0, far)); } } }
		if (stain > 0.5) {
			vec2 q = at_pane - vec2(0.0, 0.5); float R = length(q); float A = atan(q.x, q.y) / 6.2832 + 0.5; float sun = smoothstep(0.62, 0.58, R); float ray = 16.0; float band = floor(R * 1.1 + 0.25); float sg = A * ray + band * 0.5; float id = floor(sg) + band * 23.0; float k = h1(id);
			vec3 j = k < 0.24 ? vec3(0.85, 0.06, 0.05) : (k < 0.5 ? vec3(0.07, 0.16, 0.85) : (k < 0.68 ? vec3(1.0, 0.62, 0.12) : (k < 0.84 ? vec3(0.06, 0.5, 0.2) : vec3(0.5, 0.12, 0.7)))); j = mix(j, vec3(1.0, 0.82, 0.4), sun); float gold = step(0.5, fract(sg * 0.5)) * smoothstep(1.9, 0.8, R); j = mix(j, vec3(1.0, 0.7, 0.2), gold * (1.0 - sun) * 0.8);
			vec2 w = vec2(fwidth(sg) * 1.2 + 0.05 / max(R, 0.4), fwidth(R) * 1.2 + 0.025); float ld = max(smoothstep(w.x, w.x * 0.4, min(fract(sg), 1.0 - fract(sg))), smoothstep(w.y, w.y * 0.4, abs(fract(R * 1.1 + 0.25) - 0.0) / 1.1)); ld = max(ld, smoothstep(0.05, 0.02, abs(R - 0.6)));
			vec2 dq = vec2(q.x + q.y * 0.6, q.x - q.y * 0.6) * 2.4; vec2 de = abs(fract(dq) - 0.5); float fine = smoothstep(0.44, 0.49, max(de.x, de.y)) * 0.45; g = j * (0.75 + 0.5 * texture(world_noise, at_pane * 0.35).r) * (0.85 + 0.3 * h1(dot(floor(dq), vec2(3.0, 7.0)))) * (1.0 - max(ld * 0.95, fine)); }
		em = g * glow * fl * (0.7 + 0.5 * a.r); c *= 0.3;
		if (cap > 0.5) { float under = clamp(0.5 - wn.y * 0.6, 0.0, 1.0), rim = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 2.5), dot_ = smoothstep(0.60, 0.68, texture(world_noise, wp.xz * 1.9 + wp.y).g) * step(0.1, wn.y); em *= 0.07 + 0.95 * under * under + 0.45 * rim + 0.55 * dot_; c = g * 0.16; } }
	else if (cor + line > 0.01) { // it comes up out of the ground, and climbs
		vec3 an = abs(wn); vec2 v = curse(an.y > 0.75 ? wp.xz : (an.x > an.z ? wp.zy : wp.xy) + vec2(floor(foot.x) * 1.7, -foot.y)); float high = wp.y - foot.y; v *= smoothstep(3.4, 0.3, high + (big - 0.5) * 4.0);
		c *= 1.0 - 0.75 * v.y * cor; em = soul_color.rgb * (v.x * (cor + line * 2.0) * 0.8 + v.y * v.y * cor * 0.03);
	}
#ifdef BOULDER
	tilt -= on * dot(on, tilt); on = normalize(on + tilt * bump); NORMAL = normalize(ax * on.x + ay * on.y + az * on.z);
#else
	NORMAL_MAP = vec3(n.xy, 1.0); NORMAL_MAP_DEPTH = bump * textured;
#endif
	ALBEDO = c * mix(0.5, 1.0, ao); AO = ao; AO_LIGHT_AFFECT = 0.4; ROUGHNESS = mix(0.75, rough, textured); METALLIC = metal; SPECULAR = 0.4; EMISSION = em;
}
