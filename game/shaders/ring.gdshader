shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 col : source_color = vec4(0.2, 1.0, 0.6, 1.0); uniform int mode = 0; // 0 wave 1 telegraph 2 sigil
uniform sampler2D noise_t : repeat_enable, filter_linear_mipmap;
instance uniform float k = 0.0; instance uniform float a = 1.0; instance uniform float inner = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p); float n = texture(noise_t, UV * 1.7 + TIME * 0.05).r; float v = 0.0;
	if (mode == 0) { // a wave: a hard bright front, fire dragged along behind it, and the ground cracking as it goes by
		float t = atan(p.y, p.x) / 6.2832; float d = k * 0.95 - r; float w = texture(noise_t, vec2(t * 5.0, r * 0.35 - k * 0.5)).r * 0.6 + texture(noise_t, vec2(t * 11.0, r * 0.7 - k * 0.9)).g * 0.4; float c = 1.0 - abs(texture(noise_t, UV * 1.3).r - 0.5) * 2.0;
		v = exp(-abs(d) * 46.0) * 1.3 + step(0.0, d) * smoothstep(0.55 * w, 0.0, d) * (0.25 + 0.6 * w) + step(0.0, d) * pow(c, 22.0) * 0.9 * smoothstep(0.7, 0.0, d); v *= pow(1.0 - k, 0.8) * smoothstep(1.0, 0.94, r); }
	else if (mode == 1) { v = smoothstep(0.035, 0.0, abs(r - 0.96)) * 1.3 + step(r, k) * step(r, 0.96) * (0.25 + 0.3 * n) + step(r, 0.96) * 0.09 + smoothstep(0.05, 0.0, abs(r - k)) * step(r, 0.96) * 0.8; v = v * step(inner, r) + smoothstep(0.03, 0.0, abs(r - inner)) * step(0.01, inner); }
	else { float t = atan(p.y, p.x); float s = smoothstep(0.02, 0.0, abs(r - 0.94)) + smoothstep(0.014, 0.0, abs(r - 0.78)) + smoothstep(0.012, 0.0, abs(r - 0.4)); for (int i = 0; i < 7; i++) { float q = float(i) / 7.0 * 6.283 + TIME * 0.15; float q2 = q + 6.283 * 3.0 / 7.0; vec2 A = vec2(cos(q), sin(q)) * 0.78, B = vec2(cos(q2), sin(q2)) * 0.78; vec2 ba = B - A, pa = p - A; float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0); s += smoothstep(0.013, 0.0, length(pa - ba * h)) * 0.7; } float g = step(0.5, fract(t * 7.0)) * step(0.55, texture(noise_t, vec2(floor(t * 14.0) * 0.13, 0.3)).r) * step(0.81, r) * step(r, 0.91); v = (s + g * 0.7) * (0.6 + n * 0.8) * smoothstep(0.0, 0.25, k - r * 0.6 + 0.1); v += smoothstep(1.0, 0.0, r) * 0.13; }
	ALBEDO = col.rgb * 2.2; ALPHA = clamp(v * a, 0.0, 1.0);
}
