shader_type canvas_item;
uniform float k = 0.0; uniform float dry = 0.0;
void fragment() { vec2 p = UV * 2.0 - 1.0; float a = fract(atan(p.x, -p.y) / 6.28318 + 1.0); float d = step(a, k); COLOR = vec4(mix(vec3(0.0), vec3(0.05, 0.0, 0.02), dry), max(d * 0.72, dry * 0.5)); }
