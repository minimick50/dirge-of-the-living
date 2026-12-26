shader_type spatial;
render_mode cull_disabled;
instance uniform float flap = 0.0; instance uniform float ph = 0.0; uniform vec4 col : source_color = vec4(0.02, 0.02, 0.025, 1.0);
void vertex() { float w = abs(VERTEX.x); float fold = 1.0 - flap; float a = sin(TIME * 17.0 + ph * 6.28) * flap; VERTEX.y += a * w * 1.15 - w * w * 0.5 * flap; VERTEX.x *= mix(0.22, 1.0, flap); VERTEX.z -= w * fold * 0.5; VERTEX.y -= w * fold * 0.22; }
void fragment() { ALBEDO = col.rgb; ROUGHNESS = 0.6; SPECULAR = 0.3; }
