shader_type canvas_item;
uniform float hurt = 0.0; uniform float low = 0.0; uniform sampler2D noise_t : repeat_enable;
void fragment() { vec2 p = UV * 2.0 - 1.0; float r = dot(p * vec2(0.82, 0.86), p * vec2(0.82, 0.86)); float n = texture(noise_t, UV * 1.4 + TIME * 0.02).r; float v = smoothstep(0.55, 1.5, r); float b = smoothstep(0.35, 1.2, r + n * 0.35 - 0.2) * max(hurt, low * (0.55 + 0.25 * sin(TIME * 4.5))); COLOR = vec4(vec3(0.38, 0.0, 0.01) * min(1.0, b * 2.0), clamp(v * 0.55 + b * 0.8, 0.0, 0.95)); }
