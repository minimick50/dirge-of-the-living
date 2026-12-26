shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
uniform sampler2D noise_t : repeat_enable, filter_linear_mipmap; uniform vec4 col : source_color = vec4(1.0, 0.68, 0.25, 1.0); uniform float bust = 0.0; uniform float near = 0.0;
uniform vec2 size = vec2(44.0, 24.0); uniform float ground = -9.5; // in metres, from the middle of it
float ln(float d, float w, float px) { return smoothstep(w + px, w, d) * min(1.0, w * 2.0 / px + 0.35); } // a line, as thin as it is, and no thinner than the eye can hold
void fragment() {
	vec2 p = (UV - 0.5) * vec2(size.x, -size.y); float px = length(fwidth(p)) * 0.7; float h = p.y - ground; float t = TIME;
	float slow = texture(noise_t, p * vec2(0.020, 0.012) + vec2(t * 0.004, -t * 0.011)).r, fold = texture(noise_t, vec2(p.x * 0.060 + slow * 0.10, h * 0.0035 - t * 0.006)).r, thread = texture(noise_t, vec2(p.x * 0.17 + slow * 0.12, h * 0.005 - t * 0.013)).r;
	float veil = 0.05 + 0.34 * exp(-max(h, 0.0) * 0.20) + 0.30 * smoothstep(0.34, 0.74, fold * 0.55 + thread * 0.45) * exp(-max(h, 0.0) * 0.055); // it stands on the ground, and hangs in folds
	vec2 c = vec2(p.x, h - 5.6); float r = length(c), a = atan(c.x, c.y), turn = t * 0.035; float open = smoothstep(5.6, 6.6, r); // the lattice keeps clear of the sun
	vec2 k = vec2(p.x + p.y * 0.62, p.x - p.y * 0.62) / 2.2; vec2 g = abs(fract(k) - 0.5) * 2.2 * 0.85; vec2 id = floor(k); float wave = smoothstep(0.40, 0.66, texture(noise_t, p * 0.014 + vec2(-t * 0.010, t * 0.007)).r);
	float lead = max(ln(1.1 * 0.85 - g.x, 0.018, px), ln(1.1 * 0.85 - g.y, 0.018, px)); float knot = ln(length(1.1 * 0.85 - g), 0.10, px); float lat = (lead * 0.55 + knot) * (0.10 + 0.90 * wave) * open;
	float s = ln(abs(r - 3.0), 0.045, px) + ln(abs(r - 3.62), 0.03, px) + ln(abs(r - 1.05), 0.03, px) * 0.8;
	float n24 = a / 6.28318 * 24.0 + turn * 2.4; float ia = mod(floor(n24), 24.0), fa = (fract(n24) - 0.5) * 6.28318 / 24.0 * 3.31, y = r - 3.31; // two rings, and between them the hours of a day: a stroke for each, a bead for every third, as on a sundial
	float glyph = mod(ia, 3.0) < 0.5 ? ln(length(vec2(fa, y)), 0.075, px) : ln(abs(fa), 0.018, px) * step(abs(y), 0.12);
	float ra = a / 6.28318 * 16.0 - turn * 2.0; float odd = mod(floor(ra + 0.5), 2.0), da = abs(fract(ra + 0.5) - 0.5) * 6.28318 / 16.0 * r, L = odd > 0.5 ? 1.05 : 2.05, w = 0.30 * (1.0 - clamp((r - 3.75) / L, 0.0, 1.0)); // sixteen rays, a long one and a short one
	float ray = step(3.72, r) * step(r, 3.75 + L + 0.1) * (ln(abs(da - w), 0.022, px) + 0.16 * step(da, w)); float spoke = step(1.05, r) * step(r, 3.0) * 0.55 * (ln(abs(r - 1.05 - 1.82 * pow(abs(cos(a * 4.0 - turn)), 0.7)) * 0.55, 0.018, px) + ln(abs(r - 1.05 - 1.05 * pow(abs(sin(a * 4.0 - turn)), 0.7)) * 0.6, 0.014, px));
	float eye = exp(-r * r * 0.55) * 0.55; float beat = 0.82 + 0.18 * sin(t * 0.9); float sun = (s + glyph * 0.9 + ray + spoke) * beat + eye;
	float mote = smoothstep(0.80, 0.86, texture(noise_t, p * 0.31 + vec2(slow * 0.2, -t * 0.045)).g) * 0.5 * (0.3 + wave);
	float v = veil + lat * 0.75 + sun * 0.95 + mote; float e = smoothstep(0.0, 0.10, UV.x) * smoothstep(1.0, 0.90, UV.x) * smoothstep(0.0, 0.40, UV.y); float crack = step(bust, texture(noise_t, p * 0.055).g * 1.05), rim = bust > 0.0 ? smoothstep(0.10, 0.0, texture(noise_t, p * 0.055).g * 1.05 - bust) : 0.0;
	ALBEDO = mix(col.rgb, vec3(1.0, 0.93, 0.78), clamp(sun * 0.35 + rim, 0.0, 0.8)) * (1.35 + near * 1.2 + bust); ALPHA = clamp((v + rim) * e * crack, 0.0, 1.0);
}
