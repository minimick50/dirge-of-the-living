shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
// light coming down through a great deal of water: the top of it seen from underneath, and what it does to the floor
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable; uniform vec3 col : source_color = vec3(0.4, 0.8, 0.8); uniform float amount = 1.0; uniform float size = 0.05; uniform float sharp = 6.0;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float net(vec2 p, float t) { float a = texture(noise_t, p + vec2(t, t * 0.6)).r; float b = texture(noise_t, p * 1.3 - vec2(t * 0.7, -t)).r; return pow(clamp(1.0 - abs(a - b) * 3.2, 0.0, 1.0), sharp); }
void fragment() { vec2 p = w.xz * size; float k = net(p, TIME * 0.012) + 0.5 * net(p * 2.1 + 0.4, TIME * 0.02); float d = length(w.xz - CAMERA_POSITION_WORLD.xz); ALBEDO = col * k * amount; ALPHA = clamp(k, 0.0, 1.0) * smoothstep(46.0, 12.0, d) * smoothstep(38.0, 26.0, max(abs(w.x - 3000.0), abs(w.z) - 6.0)); }
