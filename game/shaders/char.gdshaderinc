global uniform vec4 eye_line; // your head, and whether anybody is looking at it
uniform sampler2D nrm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_t : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask_t : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform int kind = 0; // 0 plain 1 skin 2 cloth 3 eye 4 hair 5 glow 6 void 7 ghost 8 rune 9 coat
uniform float metal = 0.0;
uniform float rough_mul = 1.0;
uniform float tile = 3.0;
uniform float bump = 1.0;
uniform float tatter = 0.0;
uniform float glow = 0.0;
instance uniform float undeath : hint_range(0.0, 1.0) = 0.0;
instance uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
instance uniform float seed = 0.0; // who is blinking. Below nought: nobody, any more
instance uniform float vary = 0.0; // who this is, when it is nobody in particular
instance uniform float seat = 0.0; // how high the thing is that they are sitting on. Nought: standing up
instance uniform float flash : hint_range(0.0, 1.0) = 0.0;
instance uniform vec4 soul : source_color = vec4(0.25, 1.0, 0.62, 1.0);
instance uniform vec4 rim : source_color = vec4(0.0, 0.0, 0.0, 0.0);
instance uniform vec4 livery : source_color = vec4(1.0, 1.0, 1.0, 1.0);
instance uniform vec4 dye : source_color = vec4(1.0, 1.0, 1.0, 1.0);
varying vec3 vpos; varying vec3 vnor;

void vertex() {
	if (kind == 2 || kind == 7) {
		float h = UV2.x * UV2.x;
		vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float a = sin(TIME * 2.3 + w.x * 1.7 + VERTEX.y * 5.0) + 0.5 * sin(TIME * 3.9 + w.z * 2.1 + VERTEX.x * 9.0);
		VERTEX += normalize(vec3(VERTEX.x, 0.0, VERTEX.z + 0.0005)) * a * h * (kind == 7 ? 0.05 : 0.016); // away from the body and back to it. Never along the normal: the inside of a sleeve has the opposite one, and came out through the outside
	}
	vpos = VERTEX; vnor = NORMAL;
	if (seat > 0.0) { // whatever would be inside the bench lies on top of it, or hangs over the nearest edge
		float up = seat - VERTEX.y, front = 0.2 - VERTEX.z, back = 0.2 + VERTEX.z;
		if (up > 0.0 && front > 0.0 && back > 0.0) { if (up * 0.45 < min(front, back)) VERTEX.y = seat + 0.018 * exp(-up * 9.0); else if (front < back) VERTEX.z = 0.2 + 0.018 * exp(-front * 9.0); else VERTEX.z = -0.2 - 0.018 * exp(-back * 9.0); }
	}
}
// a lock of the coat, on the plane that p is in, lying along d. What comes back: how it leans across, along, and how light it is
vec3 lock(vec2 p, vec2 d) { vec2 e = vec2(-d.y, d.x); vec4 t = texture(nrm, vec2(dot(p, e), dot(p, d)) * tile); vec2 s = t.xy * 2.0 - 1.0; s /= sqrt(max(1.0 - dot(s, s), 0.1)); return vec3(e * s.x - d * s.y, t.a); }

float sun(vec2 p) {
	float r = length(p), a = atan(p.x, p.y);
	float ray = smoothstep(0.02, -0.02, r - mix(0.17, 0.42, pow(abs(cos(a * 4.0)), 7.0)) - 0.06 * pow(abs(sin(a * 4.0)), 9.0));
	float disc = smoothstep(0.155, 0.145, r); float ring = smoothstep(0.012, 0.0, abs(r - 0.185));
	return max(disc, ray * step(0.2, r)) * (1.0 - ring * 0.3);
}

void fragment() {
	vec3 col = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)) * dye.rgb; if (kind == 2) { col *= livery.rgb; }
	float ao = COLOR.a;
	if (vary > 0.0) {
		vec3 h = fract(vec3(vary * 91.7, vary * 413.3, vary * 1709.1));
		if (kind == 1) col *= mix(mix(vec3(1.12, 1.08, 1.06), vec3(0.98, 0.86, 0.76), smoothstep(0.0, 0.7, h.x)), vec3(0.46, 0.34, 0.27), smoothstep(0.72, 0.98, h.x));
		else if (kind == 4) { float l = dot(col, vec3(0.33)); col = mix(col, (h.y < 0.3 ? vec3(0.7, 0.45, 0.2) : (h.y < 0.5 ? vec3(0.85, 0.3, 0.1) : (h.y < 0.8 ? vec3(0.12, 0.08, 0.06) : vec3(0.62, 0.6, 0.58)))) * (0.12 + l * 1.2), 0.75 * smoothstep(0.02, 0.05, h.z)); }
		else if (kind == 2 && vary > 1.0 && UV2.y < 0.5) { // whatever they had that was clean
			float l = dot(col, vec3(0.33)); int d = int(h.z * 7.99); vec3 w = d == 0 ? vec3(0.95, 0.28, 0.2) : (d == 1 ? vec3(0.3, 0.42, 0.85) : (d == 2 ? vec3(0.95, 0.72, 0.28) : (d == 3 ? vec3(0.42, 0.66, 0.3) : (d == 4 ? vec3(0.62, 0.34, 0.6) : (d == 5 ? vec3(1.0, 0.92, 0.76) : (d == 6 ? vec3(0.5, 0.36, 0.26) : vec3(0.4, 0.62, 0.62))))))); col = mix(col, w * (0.05 + l * 1.7), 0.8 * smoothstep(0.42, 0.2, l)) * (0.8 + 0.4 * h.y);
		} else if (kind == 2) col *= UV2.y > 0.5 ? vec3(0.84 + 0.3 * h.y) : mix(vec3(1.0), h.z < 0.25 ? vec3(0.62, 0.78, 1.0) : (h.z < 0.5 ? vec3(1.22, 0.98, 0.7) : (h.z < 0.75 ? vec3(0.78, 1.0, 0.72) : vec3(0.74, 0.7, 0.72))), 0.7) * (0.78 + 0.44 * h.y);
		else if (kind == 0) col *= metal > 0.5 ? vec3(0.8 + 0.34 * h.y) : mix(vec3(0.74, 0.76, 0.8), vec3(1.24, 1.08, 0.9), h.y);
	}
	vec2 uw = UV; vec3 hairs = vec3(0.0); float light_ = 0.5;
	if (kind == 9) { // coat.py says where this was before the beast moved, and how much of a leg it is
		vec3 q = vec3(UV, UV2.x), w = pow(abs(normalize(vnor)), vec3(3.0)); w /= w.x + w.y + w.z; uw = vec2(q.z + q.x * 0.7, q.y) * 2.2;
		vec3 s = mix(lock(q.zy, vec2(-0.93, -0.367)), lock(q.zy + 0.31, vec2(-0.12, -0.993)), smoothstep(0.25, 0.75, UV2.y)), t = lock(q.xz + 0.53, vec2(0.0, -1.0)), f = lock(q.xy + 0.17, vec2(0.0, -1.0));
		hairs = vec3(0.0, s.y, s.x) * w.x + vec3(t.x, 0.0, t.y) * w.y + vec3(f.x, f.y, 0.0) * w.z; light_ = s.z * w.x + t.z * w.y + f.z * w.z;
	}
	vec4 nz = texture(noise_t, uw * 0.7);
	vec4 nb = texture(noise_t, uw * 0.23 + 0.37);
	vec4 nt = kind == 9 ? vec4(0.5, 0.5, 1.0, 0.92) : texture(nrm, UV * tile);
	if (kind == 9) { col *= mix(0.42, 1.62, light_) * (0.80 + 0.40 * nb.r); }
	float ud = undeath;
	float rough = clamp(nt.a * rough_mul, 0.05, 1.0), mt = metal, sp = 0.5;
	vec3 em = vec3(0.0); float al = 1.0;
	vec3 N = vec3(nt.xy, 1.0);
	float front = smoothstep(ud * 1.35 - 0.28, ud * 1.35 - 0.02, nb.r * 0.6 + nz.r * 0.4 + 0.02); // 1 alive, 0 dead
	float rot = 1.0 - front;
	float edge = (1.0 - abs(front * 2.0 - 1.0)) * step(0.001, ud) * step(ud, 0.995);
	if (kind == 1) {
		vec4 m = texture(mask_t, UV); nt = texture(nrm, UV * 7.0); N = vec3(nt.xy, 1.0);
		col *= 0.8 + 0.4 * m.a; rough = 0.52;
		col = mix(col, col * vec3(0.92, 0.48, 0.44), m.r * 0.75);
		vec3 hr = vec3(0.045, 0.03, 0.02);
		col = mix(col, hr, m.g * 0.88); col = mix(col, col * 0.62 + hr * 0.2, m.b * 0.4);
		col *= mix(vec3(1.0), vec3(1.06, 0.93, 0.9), nz.g);
		vec3 dead = mix(vec3(0.17, 0.2, 0.135), vec3(0.27, 0.27, 0.22), nz.r) * (0.55 + 0.6 * m.a);
		dead = mix(dead, vec3(0.085, 0.02, 0.018), smoothstep(0.6, 0.72, nb.r + (nz.g - 0.5) * 0.3) * 0.85);
		dead = mix(dead, vec3(0.05, 0.045, 0.06), clamp(m.r * 1.6 + m.g, 0.0, 1.0) * 0.75);
		float vein = smoothstep(0.86, 0.99, 1.0 - texture(noise_t, UV * 2.6).b) * 0.6;
		dead = mix(dead, vec3(0.06, 0.08, 0.075), vein);
		col = mix(col, dead, rot); rough = mix(rough, 0.68, rot);
		em += soul.rgb * vein * rot * 0.10;
	} else if (kind == 3) {
		float tt = TIME + seed * 97.0, cell = floor(tt / 3.1), look = floor(tt / 1.9); vec2 hh = fract(sin(vec2(cell, look) * 12.9898 + seed * 78.233) * 43758.5453); float ph = fract(tt / 3.1) * 3.1 - hh.x * 2.7;
		float lid = seed < 0.0 ? 0.74 : smoothstep(0.0, 0.07, ph) * (1.0 - smoothstep(0.11, 0.24, ph)) * step(ud, 0.35); vec2 at = UV - 0.5 - vec2((hh.y - 0.5) * 0.13, (fract(hh.y * 7.3) - 0.5) * 0.05) * step(0.0, seed) * step(ud, 0.35);
		float r = length(at) * 2.0;
		vec3 eye = mix(vec3(0.62, 0.58, 0.54), col, smoothstep(0.46, 0.4, r)); eye = mix(eye, vec3(0.008), smoothstep(0.21, 0.17, r)); eye *= 1.0 - smoothstep(0.6, 1.0, r) * 0.6;
		col = mix(eye, vec3(0.02), step(0.35, ud)); float shut = smoothstep(-0.02, 0.03, (UV.y - 0.5) - mix(0.5, -0.5, lid)); shut *= step(0.01, lid); col = mix(col, UV2.y * vec3(1.0, 0.68, 0.56) * mix(0.42, 0.12, smoothstep(0.1, 0.0, abs((UV.y - 0.5) - mix(0.5, -0.5, lid)))), shut); rough = mix(0.08, 0.6, shut); N = vec3(0.5, 0.5, 1.0); ao = 1.0;
		em += soul.rgb * smoothstep(0.35, 0.9, ud) * smoothstep(0.75, 0.1, r) * 5.5;
	} else if (kind == 4 && UV2.y > 0.5) { // a lock of hair
		vec4 h = texture(nrm, UV); float t = UV2.x; if (h.g < 0.36 + ud * 0.16 * t) discard;
		col *= mix(0.40, 1.95, h.r) * mix(0.74, 1.08, smoothstep(0.0, 0.5, t)); col = mix(col, vec3(dot(col, vec3(0.33))) * 0.6 + 0.02, rot * 0.75); rough = 0.50; sp = 0.34; N = vec3(mix(0.5, h.b, 0.9), 0.5 + (h.r - 0.45) * 0.7, 1.0); ao = mix(ao, 1.0, 0.72);
	} else if (kind == 4) { // the skin under it
		float s = texture(noise_t, vec2(UV.x * 1.9, UV.y * 0.09)).g * 0.6 + texture(noise_t, vec2(UV.x * 4.7, UV.y * 0.17)).g * 0.4;
		if (s < 0.18 + UV2.x * 0.42 + ud * 0.07) discard;
		col *= 0.4 + s * 1.5; col = mix(col, vec3(dot(col, vec3(0.33))) * 0.6 + 0.02, rot * 0.75); rough = 0.55; N = vec3(0.5 + (s - 0.5) * 0.6, 0.5, 1.0); ao = mix(ao, 1.0, 0.4);
	} else if (kind == 5) {
		vec3 c = mix(col, soul.rgb, step(0.5, tatter)); em += c * glow * (0.86 + 0.14 * sin(TIME * 3.0 + vpos.y * 9.0)); col *= 0.2; ao = 1.0;
	} else if (kind == 6) { col = vec3(0.0); rough = 1.0; sp = 0.0;
	} else {
		col *= 0.72 + nz.r * 0.55;
		if (UV2.y > 0.5 && kind != 9) { float s = sun((UV - vec2(0.5, 0.5)) * 1.15); col = mix(col, vec3(0.72, 0.42, 0.1), s * 0.92); mt = s * 0.5 * front; }
		float grime = smoothstep(0.42, 0.8, nb.r + (kind == 9 ? 0.0 : UV2.x * 0.32)); col = mix(col, col * vec3(0.42, 0.36, 0.3), grime * 0.65);
		if (kind == 2 || kind == 7) {
			float h = UV2.x; float cut = max(tatter, ud * 0.62) ;
			float tn = nb.r * 0.65 + nz.g * 0.35;
			if (h > 0.0 && tn < (h - 0.74) * 3.1 * cut + (kind == 7 ? 0.12 : 0.0)) discard;
			if (cut > 0.3 && texture(noise_t, UV * 0.41 + 0.6).r * 0.75 + nz.g * 0.25 < 0.285 * smoothstep(0.0, 0.5, cut)) discard;
		}
		vec3 dead = kind == 0 && metal > 0.5 ? mix(col * 0.22, vec3(0.105, 0.055, 0.032), smoothstep(0.38, 0.68, nz.r + nb.g * 0.2)) : mix(col * vec3(0.33, 0.31, 0.31), vec3(0.05, 0.012, 0.01), smoothstep(0.56, 0.7, nb.r) * 0.8);
		col = mix(col, dead, rot); mt = mix(mt, mt * 0.55, rot); rough = mix(rough, min(1.0, rough + 0.28), rot);
		if (kind == 8) { vec2 q = vec2(UV.x * 3.0, UV.y * 2.2); float g = smoothstep(0.9, 0.985, 1.0 - texture(noise_t, q * vec2(0.42, 0.3)).b) * smoothstep(0.5, 0.3, abs(UV.x - 0.5)); em += soul.rgb * g * (0.8 + 0.5 * sin(TIME * 1.6 - UV.y * 6.0)); }
		if (kind == 7) { float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0); em += soul.rgb * (f * 0.55 + 0.03) * (0.6 + nz.r); al = clamp(0.5 + f * 0.6 + nz.r * 0.35 - UV2.x * 0.75, 0.0, 1.0); }
	}
	if (dissolve > 0.001) { float d = nb.r * 0.5 + nz.r * 0.5; float t = dissolve * 1.12 - 0.06; if (d < t) discard; em += soul.rgb * smoothstep(0.07, 0.0, d - t) * 6.0; }
	if (eye_line.w > 0.5 && !IN_SHADOW_PASS) { // whoever stands right at the lens thins out: you, with your back to a wall, or one of yours
		float nr = smoothstep(0.55, 1.65, length(VERTEX)); if (nr < 1.0 && fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) + 0.01 > nr) discard;
	}
	em += soul.rgb * pow(edge, 2.0) * 1.7;
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * (1.0 - 0.92 * smoothstep(0.18, 0.80, length(fwidth(NORMAL)))); // an edge thinner than a pixel has no light along it: it came as a row of dashes
	em += rim.rgb * rim.a * fr * (0.5 + 0.5 * ao);
	em += vec3(1.0, 0.75, 0.6) * flash * (col * 1.6 + 0.03 + fr * 1.5); // a light along the edges and more of their own colour, never a coat of paint
	if (kind == 9) { // and a soft light round the edge, where you look along the tips
		vec3 g = normalize(vnor); hairs -= g * dot(g, hairs); NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(g + hairs * 0.75 * bump, 0.0)).xyz); col += col * fr * 1.3; sp = 0.25;
	}
	NORMAL_MAP = vec3(N.x, N.y, 1.0); NORMAL_MAP_DEPTH = bump;
	ALBEDO = col * mix(0.45, 1.0, ao); AO = ao; AO_LIGHT_AFFECT = 0.35; ROUGHNESS = rough; METALLIC = mt; SPECULAR = sp; EMISSION = em;
#ifdef GHOST
	ALPHA = al;
#endif
}
