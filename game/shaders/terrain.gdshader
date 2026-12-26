shader_type spatial;
render_mode cull_back;
#include "res://shaders/world.gdshaderinc"
uniform sampler2D height_t : filter_linear, repeat_disable;
uniform sampler2D splat0 : filter_linear, repeat_disable;
uniform sampler2D splat1 : filter_linear, repeat_disable;
uniform sampler2D biome : filter_linear, repeat_disable;
uniform sampler2DArray alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float hn = 1025.0;
varying vec3 wp;

vec2 huv(vec2 xz) { return (xz / world_size + 0.5) * (hn - 1.0) / hn + 0.5 / hn; }
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 1.0)).xyz;
	w.y = textureLod(height_t, huv(w.xz), 0.0).r + VERTEX.y;
	wp = w; VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}
const float ROUGH[6] = {0.93, 0.92, 0.85, 1.0, 0.72, 0.95}; // grass dirt rock snow cobble ash; snow carries its own
void layer(float l, vec2 uv, float w, inout vec3 c, inout vec4 n, inout float tw, inout float hmax) {
	if (w < 0.012) return;
	vec4 a = texture(alb, vec3(uv, l)); float k = pow(w, 1.2) * (0.25 + a.a * 1.5); k *= k;
	c += a.rgb * k; n += texture(nrm, vec3(uv, l)) * vec4(1.0, 1.0, 1.0, ROUGH[int(l)]) * k; tw += k;
}
void fragment() {
	float e = world_size / (hn - 1.0); vec2 u = huv(wp.xz); float s = 1.0 / hn;
	float dist = length(VERTEX), wide = clamp(dist / 130.0, 1.0, 5.0); s *= wide; e *= wide; // from far off you see the shape of a mountain, not of its stones
	float hl = texture(height_t, u - vec2(s, 0)).r, hr = texture(height_t, u + vec2(s, 0)).r, hd = texture(height_t, u - vec2(0, s)).r, hu = texture(height_t, u + vec2(0, s)).r;
	vec3 gn = normalize(vec3(hl - hr, 2.0 * e, hd - hu));
	vec4 s0 = texture(splat0, u), s1 = texture(splat1, u), bm = texture(biome, u);
	float det = texture(world_noise, wp.xz * 0.017).r;
	float line; float cor = corrupt_edge(wp.xz, line);
	float rock = clamp(max(s0.g, smoothstep(0.86, 0.68, gn.y)), 0.0, 1.0);
	float worn = texture(world_noise, wp.xz * 0.036 + 0.2).r * 0.62 + det * 0.38; float cob = s0.a * (1.0 - rock) * smoothstep(0.30, 0.45, worn + (s0.a - 0.75) * 0.5); float gone = (s0.a * (1.0 - rock) - cob); float hollow = ((hl + hr + hd + hu) * 0.25 - wp.y) / e; float high = smoothstep(76.0, 132.0, wp.y + (det - 0.5) * 60.0) * smoothstep(-0.12, 0.22, hollow * 1.6 + (gn.y - 0.52) * 0.8) * (1.0 - s1.r); float snow = max(s0.b, high) * (1.0 - cob * 0.65), dirt = max(s0.r * (1.0 - rock) * (1.0 - cob), gone);
	float ash = s1.r * (1.0 - rock) * (1.0 - cob) * (1.0 - dirt * 0.5);
	float gr = clamp(1.0 - dirt - rock - cob - ash - snow, 0.0, 1.0);
	vec3 c = vec3(0.0); vec4 n = vec4(0.0); float tw = 0.0, hm = 0.0; vec2 p = wp.xz;
	float field = smoothstep(0.38, 0.56, s1.g) * gr * smoothstep(0.24, 0.52, det + 0.12); // under the wheat it is earth, with something green in it here and there
	layer(0.0, p * 0.23, gr * (1.0 - 0.82 * field), c, n, tw, hm);
	if (tw > 0.0) { c *= mix(vec3(1.0), bm.rgb * 1.8, 0.85) * (0.75 + det * 0.5); }
	layer(1.0, p * 0.21, max(dirt, max(s1.b * gr * 0.55, field * 0.9)), c, n, tw, hm);
	layer(3.0, p * 0.16, snow * (1.0 - rock * 0.75 * (1.0 - high)), c, n, tw, hm);
	layer(4.0, p * 0.36, cob, c, n, tw, hm);
	if (cob > 0.02) { float shade = texture(world_noise, wp.xz * 0.013 + 0.55).r; c *= mix(vec3(1.0), mix(vec3(0.62, 0.62, 0.68), vec3(1.22, 1.16, 1.04), smoothstep(0.32, 0.68, shade)) * mix(vec3(1.0), vec3(0.72, 0.92, 0.62), smoothstep(0.52, 0.4, worn) * 0.7), cob); }
	layer(5.0, p * 0.13, ash, c, n, tw, hm);
	if (rock > 0.012 && dist > 170.0) layer(2.0, (abs(gn.x) > abs(gn.z) ? wp.zy : wp.xy) * 0.09, rock * 1.2, c, n, tw, hm); // too far off to see from which side it is laid on
	else if (rock > 0.012) { vec3 bl = pow(abs(gn), vec3(4.0)); bl /= bl.x + bl.y + bl.z; layer(2.0, wp.zy * vec2(0.09, 0.09), rock * bl.x * 1.4, c, n, tw, hm); layer(2.0, wp.xy * vec2(0.09, 0.09), rock * bl.z * 1.4, c, n, tw, hm); layer(2.0, p * 0.09, rock * bl.y, c, n, tw, hm); }
	c /= max(tw, 1e-4); n /= max(tw, 1e-4); c = mix(c, vec3(0.40, 0.265, 0.085) * (0.7 + 0.6 * det), field * 0.62 * smoothstep(14.0, 70.0, dist)); // and from further off the crop is all there is to see
	if (rock > 0.05) { // the same stone again, four and a half times as large: a wall has great shapes on it as well as small ones, and no pattern
		vec2 r1 = (abs(gn.x) > abs(gn.z) ? wp.zy : wp.xy) * vec2(0.021, 0.0165) + det * 0.03; float mean = textureLod(alb, vec3(0.5, 0.5, 2.0), 12.0).g; float a = texture(alb, vec3(r1, 2.0)).g / mean, b = texture(alb, vec3(r1 * 0.27 + 0.4, 2.0)).g / mean;
		c *= mix(1.0, clamp(pow(a, 1.5) * (0.35 + 0.65 * b), 0.42, 1.75), rock * 0.85); n.xyz = mix(n.xyz, texture(nrm, vec3(r1, 2.0)).xyz, rock * mix(0.35, 0.8, smoothstep(12.0, 90.0, dist)));
	}
	float bed = texture(world_noise, vec2(wp.y * 0.024 + det * 0.07, (wp.x + wp.z) * 0.0016)).r; c *= mix(vec3(1.0), mix(vec3(0.62, 0.6, 0.62), vec3(1.32, 1.24, 1.14), smoothstep(0.3, 0.7, bed)) * mix(vec3(1.0), bm.rgb * 1.7, 0.45), rock * (1.0 - snow * 0.7)); // the beds the rock was laid down in
	if (ash > 0.02) { // burnt black where it was hot, grey where it was not, and white where the wind has put it down
		float fire = smoothstep(0.44, 0.60, texture(world_noise, wp.xz * 0.0068 + 0.61).r); float g = dot(c, vec3(0.33)); vec3 cold = vec3(g) * vec3(1.42, 1.46, 1.62); float drift = smoothstep(0.50, 0.70, texture(world_noise, wp.xz * vec2(0.031, 0.013) + 0.4).r * 0.75 + det * 0.25) * smoothstep(0.80, 0.95, gn.y) * (1.0 - fire);
		c = mix(c, mix(cold, vec3(0.30, 0.295, 0.31) * (0.7 + g * 2.2), drift * 0.75), ash * 0.85 * (1.0 - fire)); n.a = mix(n.a, 0.98, drift * ash);
	}
	float tr = smoothstep(0.1, 0.75, trodden(wp.xz) * (0.75 + det * 0.6)); vec2 dent = vec2(0.0); if (snow + ash > 0.05) dent = vec2(trodden(wp.xz + vec2(0.2, 0.0)) - trodden(wp.xz - vec2(0.2, 0.0)), trodden(wp.xz + vec2(0.0, 0.2)) - trodden(wp.xz - vec2(0.0, 0.2))) * (snow * 1.5 + ash * 0.8);
	c *= mix(vec3(1.0), snow * vec3(0.55, 0.64, 0.78) + ash * vec3(0.5, 0.45, 0.42) + (1.0 - snow - ash) * mix(vec3(1.0), vec3(0.74, 0.69, 0.6), gr), tr * clamp(snow + ash + gr, 0.0, 1.0));
	float macro = 0.8 + 0.4 * texture(world_noise, wp.xz * 0.0043).r; c *= macro;
	vec3 em = vec3(0.0); float rough = n.a;
	vec3 dead = mix(vec3(dot(c, vec3(0.3, 0.5, 0.2))) * vec3(0.74, 0.71, 0.80), vec3(0.05, 0.048, 0.06), smoothstep(0.35, 0.75, det) * 0.6);
	c = mix(c, dead, cor * 0.9);
	if (cor + line > 0.01) { // it has got into the ground: black where it runs, and a light going along it
		vec2 v = curse(wp.xz) * smoothstep(0.32, 0.50, texture(world_noise, wp.xz * 0.017 + 0.3).r) * (1.0 - rock * 0.7); c *= 1.0 - min(1.1 * v.y + 0.28 * smoothstep(0.42, 0.62, worn), 0.70) * cor; em += soul_color.rgb * ((v.x + v.y * v.y * 0.24 * smoothstep(10.0, 55.0, dist)) * (cor + line * 2.5) * 0.85 + v.y * v.y * cor * 0.035 + line * 0.10 * (0.3 + det));
	}
	float ember = smoothstep(0.52, 0.72, texture(world_noise, wp.xz * 0.0068 + 0.61).r) * s1.r * (1.0 - cor) * (1.0 - s0.r * 0.8) * (1.0 - rock * 0.93), ice = smoothstep(0.3, 0.75, s0.b) * smoothstep(1.3, 0.75, wp.y);
	if (ember + ice > 0.01) {
		vec4 k = cracked(wp.xz); float live = 0.30 + 0.70 * smoothstep(0.34, 0.66, texture(world_noise, wp.xz * 0.019 + vec2(TIME * 0.0031, -TIME * 0.0023)).r); // the fire under the Ashfields never quite went out
		c *= mix(1.0, (0.62 + 0.62 * k.b) * (1.0 - 0.75 * smoothstep(0.02, 0.35, k.r)) * (1.0 - 0.45 * k.g) * (1.0 - 0.5 * k.a), ember);
		em += (vec3(1.0, 0.17, 0.02) * k.r * k.r * 1.5 + vec3(1.0, 0.56, 0.17) * smoothstep(0.62, 1.0, k.r) * 3.0 + vec3(1.0, 0.15, 0.015) * k.g * k.g * 0.9 + vec3(0.55, 0.05, 0.0) * k.a * 0.10) * ember * live * (0.8 + 0.2 * sin(TIME * 0.7 + det * 22.0));
		vec3 icec = mix(vec3(0.055, 0.125, 0.175), vec3(0.24, 0.37, 0.45), smoothstep(0.3, 0.75, det) * 0.6 + k.b * 0.4) + vec3(0.42, 0.50, 0.56) * (smoothstep(0.35, 1.0, k.r) * 0.55 + k.r * k.r * 0.22 + k.g * k.g * 0.34 + k.a * 0.10); float sno = smoothstep(0.56, 0.7, texture(world_noise, wp.xz * 0.021).r); c = mix(c, mix(icec, c, sno), ice); rough = mix(rough, mix(0.13 + 0.45 * smoothstep(0.2, 0.8, k.r), rough, sno), ice);
	}
	float pud = s0.a * smoothstep(0.33, 0.27, worn) * smoothstep(0.9, 0.98, gn.y) * (1.0 - s0.b) * (1.0 - s1.r); c *= 1.0 - pud * 0.55; rough = mix(rough, 0.05, pud); n.xyz = mix(n.xyz, vec3(0.5, 0.5, 1.0), pud * 0.95);
	float shore = smoothstep(1.4, 0.0, wp.y) * (1.0 - ice); c *= mix(1.0, 0.45, shore); rough = mix(rough, 0.18, shore * 0.8);
	if (wet > 0.01) { // it soaks in, and then it lies in the hollows
		float soak = wet * (1.0 - snow) * (1.0 - shore); c *= 1.0 - soak * (0.2 + 0.24 * (dirt + cob)); rough = mix(rough, 0.42, soak * (0.35 + 0.5 * max(cob, dirt)));
		float low = smoothstep(0.455 + 0.05 * (1.0 - wet), 0.40, texture(world_noise, wp.xz * 0.052 + 0.4).r * 0.7 + det * 0.3) * smoothstep(0.93, 0.985, gn.y) * soak * clamp(dirt * 1.3 + cob + gr * 0.35, 0.0, 1.0); c *= 1.0 - low * 0.5; rough = mix(rough, 0.04, low);
		vec2 cell = floor(wp.xz * 2.2), q = fract(wp.xz * 2.2) - 0.5; float hh = fract(sin(dot(cell, vec2(12.98, 78.23))) * 43758.5); float tk = fract(TIME * (0.9 + hh * 0.5) + hh * 7.0); float rr = length(q - (vec2(hh, fract(hh * 7.3)) - 0.5) * 0.5); float ripple = sin((rr - tk * 0.45) * 60.0) * smoothstep(0.06, 0.0, abs(rr - tk * 0.45)) * (1.0 - tk);
		n.xyz = mix(n.xyz, vec3(0.5 + ripple * normalize(q + 1e-3) * 0.22, 1.0), low * 0.97);
	}
	vec3 tn = n.xyz * 2.0 - 1.0; vec3 wn = normalize(vec3(gn.x + tn.x * 0.75 + dent.x, gn.y, gn.z - tn.y * 0.75 + dent.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	c *= mix(1.0, clamp(1.0 - hollow * 1.9, 0.38, 1.6), rock * smoothstep(12.0, 40.0, wp.y)) * exp(min(haze * dist * 0.85, 2.3) * smoothstep(18.0, 75.0, wp.y) * rock); // gullies are dark, crests are not, and the haze lies in the valleys: the light and shade of the heights come through it
	ALBEDO = c; ROUGHNESS = rough; SPECULAR = 0.35; EMISSION = em; METALLIC = 0.0;
}
