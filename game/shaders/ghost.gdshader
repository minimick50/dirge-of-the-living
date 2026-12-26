shader_type spatial;
render_mode unshaded, cull_back, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// a thing made of light: bright at the edges, and coming apart
uniform vec4 col : source_color = vec4(0.2, 1.0, 0.6, 1.0); uniform float body = 0.25; uniform float face = 0.0; uniform sampler2D noise_t : repeat_enable, filter_linear_mipmap;
instance uniform float a = 1.0;
varying vec3 vp;
void vertex() { vp = VERTEX; }
void fragment() {
	float e = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0); float n = texture(noise_t, vp.xy * 0.45 + vec2(vp.z * 0.3, -TIME * 0.35)).r; float v = pow(e, 2.2) * 1.5 + body * (0.4 + n); v *= smoothstep(1.0 - a, 1.25 - a, n + 0.12);
	if (face > 0.5) { vec3 q = vec3(abs(vp.x), vp.y, vp.z); v *= smoothstep(0.085, 0.15, length((q - vec3(0.18, -0.045, 0.4)) * vec3(1.0, 1.1, 0.7))) * smoothstep(0.03, 0.075, length((q - vec3(0.0, -0.17, 0.45)) * vec3(1.3, 0.8, 0.7))) * smoothstep(-0.3, 0.05, vp.z); }
	ALBEDO = mix(col.rgb, vec3(1.0), pow(e, 5.0) * 0.35) * 1.7; ALPHA = clamp(v * smoothstep(0.0, 0.3, a), 0.0, 1.0);
}
