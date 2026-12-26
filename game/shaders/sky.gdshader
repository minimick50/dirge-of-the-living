shader_type sky;
render_mode use_quarter_res_pass;
uniform vec4 top : source_color = vec4(0.05, 0.08, 0.14, 1.0); uniform vec4 horizon : source_color = vec4(0.4, 0.35, 0.3, 1.0); uniform vec4 cloud : source_color = vec4(0.5, 0.45, 0.42, 1.0); uniform vec4 sunc : source_color = vec4(1.0, 0.8, 0.5, 1.0);
uniform float cover = 0.5; uniform float stars = 0.0; uniform float aurora = 0.0; uniform int folds = 18; uniform float disc = 1.0; uniform float t_off = 0.0; uniform sampler2D figures : filter_linear, repeat_disable; uniform float figured = 0.0; uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable; uniform vec4 soul : source_color = vec4(0.2, 1.0, 0.6, 1.0);
float fb(vec2 p) { return texture(noise_t, p).r * 0.55 + texture(noise_t, p * 2.7 + 0.3).r * 0.3 + texture(noise_t, p * 6.1 + 0.7).g * 0.15; }
// curtains of light: long folds that wander across the sky and never close on themselves, looked up through from underneath, a layer at a time
vec3 curtains(vec3 d, float y, float jog) {
	vec3 sum = vec3(0.0); vec2 q0 = d.xz / (y + 0.20) * 1.25; float t = TIME * 0.006 + t_off * 0.3; 
	float gap = length(q0) * 0.62 / float(folds) * 4.6, blur = log2(max(1.0, abs(q0.x) * 0.62 / float(folds) * 0.21 * 512.0)) + 1.0; jog = 0.5 + (jog - 0.5) * 0.3; // no sheet is thinner than the way to the next one, and no ray
	for (int i = 0; i < folds; i++) {
		float u = (float(i) + jog) / float(folds); vec2 q = q0 * (1.0 + 0.62 * u); float fold = (texture(noise_t, vec2(q.x * 0.031 + t * 0.5, 0.31 + t * 0.21)).r - 0.5) * 5.2 + (texture(noise_t, vec2(q.x * 0.115 - t * 0.7, 0.77)).r - 0.5) * 1.3;
		float w = (q.y + fold) / 2.6, id = floor(w), off = (fract(w) - 0.5) * 2.6; vec2 r = textureLod(noise_t, vec2(q.x * 0.21 + id * 0.37, t * 1.3 + id * 0.19), blur).rg; float there = smoothstep(0.40, 0.62, texture(noise_t, vec2(q.x * 0.042 + id * 0.23, id * 0.41 + t * 0.8)).r);
		float thin = 0.20 + 0.10 * r.x, wide = max(thin, gap), sheet = smoothstep(wide, 0.0, abs(off)) * thin / wide; sum += mix(soul.rgb, mix(soul.rgb, vec3(0.42, 0.20, 0.85), 0.85), smoothstep(0.15, 0.85, u)) * sheet * there * (0.25 + 1.15 * smoothstep(0.38, 0.66, r.y)) * pow(1.0 - u, 1.35);
	}
	return sum * 4.23 / float(folds) * smoothstep(0.02, 0.16, y) * smoothstep(1.02, 0.55, y);
}
void sky() {
	vec3 d = EYEDIR; float y = max(d.y, 0.0); vec3 c = mix(horizon.rgb, top.rgb, pow(clamp(y * 1.25, 0.0, 1.0), 0.48)); float sd = max(dot(d, LIGHT0_DIRECTION), 0.0);
	if (AT_QUARTER_RES_PASS) {
		vec2 p = d.xz / (y + 0.16) * 0.085; float tm = TIME * 0.0022 + t_off; float n = fb(p + vec2(tm, tm * 0.4)); float n2 = fb(p * 1.02 + vec2(tm, tm * 0.4) + LIGHT0_DIRECTION.xz * 0.012); float k = smoothstep(1.0 - cover - 0.22, 1.0 - cover + 0.2, n) * smoothstep(0.0, 0.1, d.y); float li = clamp((n - n2) * 5.0 + 0.55, 0.0, 1.4);
		COLOR = cloud.rgb * (0.35 + li * 0.8) + sunc.rgb * pow(sd, 9.0) * 0.6 * li * disc; ALPHA = k;
		if (aurora > 0.01) COLOR = COLOR * k + curtains(d, y, fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))))) * aurora * (1.0 - k); // behind the clouds, and drawn as small as they are
	} else {
		c += sunc.rgb * (pow(sd, 6.0) * 0.16 + pow(sd, 60.0) * 0.3) * disc;
		if (stars > 0.01) { vec2 q = d.xz / (y + 0.3) * 3.2; float s = texture(noise_t, q).g * texture(noise_t, q * 1.7 + 0.2).g; vec2 g = floor(q * 60.0); float r = fract(sin(dot(g, vec2(12.98, 78.23))) * 43758.5); vec2 f = fract(q * 60.0) - 0.5; c += vec3(0.8, 0.9, 1.0) * step(0.972 - 0.045 * max(stars - 1.0, 0.0), r) * smoothstep(0.22, 0.0, length(f)) * stars * (0.5 + 0.5 * sin(TIME * 2.0 + r * 60.0)) * smoothstep(0.02, 0.25, y); }
		c += sunc.rgb * smoothstep(0.99925, 0.99965, dot(d, LIGHT0_DIRECTION)) * 5.0 * disc; vec4 q = QUARTER_RES_COLOR; c = aurora > 0.01 ? c * (1.0 - q.a) + q.rgb : mix(c, q.rgb, q.a); if (figured > 0.0) { vec2 q2 = vec2(atan(d.x, d.z) / 6.28318 + 0.5, 1.0 - (asin(clamp(d.y, 0.0, 1.0)) - 0.2) / 0.85); if (q2.y > 0.0 && q2.y < 1.0) c += mix(vec3(0.85, 0.95, 1.0), soul.rgb, 0.55) * texture(figures, q2).r * figured * (0.55 + 0.5 * min(stars, 1.0)) * (1.0 - q.a * 0.55) * (0.88 + 0.12 * sin(TIME * 1.3 + q2.x * 70.0)); } COLOR = mix(horizon.rgb * 0.55, c, smoothstep(-0.12, 0.02, d.y));
	}
}
