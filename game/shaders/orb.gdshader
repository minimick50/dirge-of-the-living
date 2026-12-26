shader_type canvas_item;
uniform float level = 1.0; uniform float ghost = 1.0; uniform float shield = 0.0; uniform vec4 col : source_color = vec4(0.7, 0.05, 0.05, 1.0); uniform vec4 col2 : source_color = vec4(0.25, 0.0, 0.02, 1.0); uniform sampler2D noise_t : repeat_enable, filter_linear_mipmap;
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p); if (r > 1.0) discard; float y = 1.0 - UV.y; float fillr = 0.86;
	vec2 q = p / fillr; float z = sqrt(max(0.0, 1.0 - dot(q, q))); vec2 uv = q / (1.0 + z) * 0.6; float n = texture(noise_t, uv + vec2(TIME * 0.02, -TIME * 0.035)).r; float n2 = texture(noise_t, uv * 1.9 - vec2(TIME * 0.03, TIME * 0.02)).g;
	float lv = (level * 2.0 - 1.0) * 0.98 + sin(q.x * 5.0 + TIME * 1.6) * 0.018 * step(0.02, level) * step(level, 0.99); float gl = (ghost * 2.0 - 1.0) * 0.98; vec3 c = vec3(0.012, 0.014, 0.018);
	if (r < fillr) { if (-q.y < lv) { c = mix(col2.rgb, col.rgb, smoothstep(0.28, 0.75, n * 0.6 + n2 * 0.4 + (z - 0.6) * 0.5)); c += col.rgb * smoothstep(0.05, 0.0, lv + q.y) * 0.9; c *= 0.5 + z * 0.85; } else if (-q.y < gl) c = col.rgb * 0.22 + vec3(0.12); c += vec3(0.5) * pow(max(0.0, 1.0 - length(q - vec2(-0.36, -0.46)) * 2.1), 2.0) * 0.55; c += shield * vec3(0.8, 0.72, 0.55) * smoothstep(0.72, 1.0, length(q)); }
	else { float a = atan(p.y, p.x); float b = (r - fillr) / (1.0 - fillr); float kn = 0.5 + 0.5 * cos(a * 24.0); vec3 m = mix(vec3(0.16, 0.145, 0.13), vec3(0.5, 0.45, 0.36), (1.0 - abs(b * 2.0 - 1.0)) * (0.4 + 0.5 * kn) * (0.7 + 0.3 * p.y * -1.0 + 0.3)); c = m; }
	COLOR = vec4(c, smoothstep(1.0, 0.985, r));
}
