shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// a beam of light seen from the side: brightest near the lamp, gone at the far end, and soft at its edges
varying float along; instance uniform vec4 tint : source_color = vec4(1.0, 0.84, 0.55, 1.0); instance uniform float bold = 0.0;
void vertex() { along = UV.y; }
void fragment() { float e = abs(dot(normalize(NORMAL), VIEW)); float k = mix(pow(e, 2.2), 0.25 + pow(e, 0.8), bold) * pow(along, 2.6) * smoothstep(0.0, 6.0, length(VERTEX)); ALBEDO = tint.rgb * 0.85; ALPHA = clamp(k * (0.34 + 0.2 * bold), 0.0, 1.0); }
