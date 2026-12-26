shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx;
#include "res://shaders/world.gdshaderinc"
// Water that somebody has built something for. falling: UV is across a stream and down it in metres, UV2 how far down it is, from 0 to 1.
// Otherwise it stands in a basin: UV is where, in metres from the middle of it, UV2 how far out the streams come down, and how many there are.
uniform float falling = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float n2(vec2 p) { return texture(world_noise, p).g; }
void fragment() {
	float line; float cor = corrupt_edge(wp.xz, line); float t = TIME; float fr = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 3.0);
	vec3 clear = mix(vec3(0.42, 0.60, 0.66), vec3(0.03, 0.05, 0.045), cor), white = mix(vec3(0.92, 0.97, 1.0), vec3(0.30, 0.42, 0.34), cor);
	if (falling > 0.5) {
		float v = UV2.x, side = abs(UV.x * 2.0 - 1.0); float s = n2(vec2(UV.x * 0.23 + wp.x * 0.31, UV.y * 0.055 - t * 0.21)), f = n2(vec2(UV.x * 0.55 + wp.z * 0.17, UV.y * 0.16 - t * 0.47)), d = n2(vec2(UV.x * 0.9 + 0.3, UV.y * 0.42 - t * 0.98));
		float strand = smoothstep(0.34, 0.66, s * 0.6 + f * 0.4); float torn = smoothstep(0.35, 1.0, v); float a = (1.0 - smoothstep(0.55 - torn * 0.25, 1.0, side + (f - 0.5) * 0.9 * torn)) * mix(0.62, 0.30 + 0.8 * strand, 0.35 + 0.65 * torn);
		a *= mix(1.0, smoothstep(0.30, 0.52, d * 0.55 + f * 0.45 + (1.0 - torn) * 0.4), torn); float foam = clamp(strand * 0.55 + torn * smoothstep(0.45, 0.62, f) * 0.8 + smoothstep(0.9, 1.0, v) * 0.6, 0.0, 1.0);
		ALBEDO = mix(clear, white, foam); ALPHA = clamp(a + fr * 0.15, 0.0, 0.92) * smoothstep(0.0, 0.03, v); ROUGHNESS = mix(0.06, 0.5, foam); SPECULAR = 0.7;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((s - 0.5) * 1.6, (f - 0.5) * 0.7, (d - 0.5) * 1.6, 0.0)).xyz); EMISSION = soul_color.rgb * cor * foam * 0.25;
	} else {
		vec2 p = UV; float r = length(p); vec2 g = vec2(0.0); float foam = 0.0; float n = max(UV2.y, 1.0), w = 6.28318 / n; float a0 = atan(p.x, p.y) - 0.2;
		for (int k = -1; k <= 1; k++) { // the three streams nearest to here
			float a = (floor(a0 / w + 0.5) + float(k)) * w + 0.2; vec2 c = vec2(sin(a), cos(a)) * UV2.x, q = p - c; float e = length(q) + 0.001; float near = exp(-e * 2.3); g += q / e * cos(e * 21.0 - t * 8.5 + float(k) * 1.7) * near; foam += smoothstep(0.34, 0.05, e + (n2(q * 0.9 + t * 0.13) - 0.5) * 0.5);
		}
		vec2 m = vec2(n2(wp.xz * 0.21 + t * vec2(0.013, 0.021)), n2(wp.zx * 0.19 - t * vec2(0.017, 0.011))) - 0.5; g = g * 0.34 + m * 0.35; foam = clamp(foam, 0.0, 1.0) * (0.45 + 0.75 * n2(p * 0.7 - t * 0.09));
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(g.x, 1.0, g.y)), 0.0)).xyz); ALBEDO = mix(clear * vec3(0.24, 0.34, 0.36), white, clamp(foam, 0.0, 0.9)); ROUGHNESS = mix(0.04, 0.6, foam); SPECULAR = 0.75; METALLIC = 0.0;
		ALPHA = mix(0.80, 0.96, max(foam, fr)); EMISSION = soul_color.rgb * cor * 0.05;
	}
}
