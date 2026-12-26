shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D noise_t : repeat_enable, filter_linear_mipmap; uniform vec4 col : source_color = vec4(0.2, 1.0, 0.6, 1.0); uniform float len = 1.0; uniform float up = 0.0;
instance uniform float a = 1.0;
void fragment() {
	float n = texture(noise_t, vec2(UV.x * 1.0, UV.y * len * 0.22 - TIME * 1.6)).r; float n2 = texture(noise_t, vec2(UV.x * 2.0 + 0.4, UV.y * len * 0.5 - TIME * 2.7)).g; float e = abs(dot(NORMAL, VIEW)); float v = pow(e, 1.6) * smoothstep(0.32, 0.72, n * 0.6 + n2 * 0.5) + pow(e, 7.0) * 0.8; float bright = 2.6; if (up > 0.5) { // shafts of light going up, and room between them: whoever is standing in it can be seen
		float s = texture(noise_t, vec2(UV.x * 3.0, UV.y * len * 0.012 - TIME * 0.16)).g, s2 = texture(noise_t, vec2(UV.x * 7.0 + 0.3, UV.y * len * 0.02 - TIME * 0.31)).r; v = (pow(smoothstep(0.44, 0.68, s * 0.5 + s2 * 0.5), 1.5) * 0.9 + 0.05) * smoothstep(0.02, 0.55, e); bright = 1.15; }
	ALBEDO = mix(col.rgb, vec3(1.0), up > 0.5 ? 0.0 : pow(e, 9.0) * 0.6) * bright; ALPHA = clamp(v * a * mix(1.0, pow(1.0 - UV.y, 0.0) * smoothstep(0.0, 0.7, UV.y), up), 0.0, 1.0); }
