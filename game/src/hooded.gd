class_name Hooded extends Control
## What time it is, and whether anybody has looked at you twice. And, when there is music, where to put your feet.

var hour := 0.0; var sus := 0.0; var ear := -1.0; var steps: Array = []; var beat := 0.0; var good := 0; var flash := 0.0
const ARROW := {"up": [Vector2(0, -1), "W"], "down": [Vector2(0, 1), "S"], "left": [Vector2(-1, 0), "A"], "right": [Vector2(1, 0), "D"]}
func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE; visible = false; set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
func _process(dt: float) -> void: flash = maxf(0, flash - dt * 2.5); if visible: queue_redraw()
func _draw() -> void:
	var c := Vector2(size.x * .5, 128); var F := UI.font("Cinzel", 600); var h := fmod(hour, 4.0); var W := 150.0
	draw_arc(c, 46, PI, TAU, 30, Color(.6, .5, .35, .55), 1.5, true); draw_line(c - Vector2(62, 0), c + Vector2(62, 0), Color(.6, .5, .35, .55), 1.5, true)
	var day := h < 3.0; var k := h / 3.0 if day else (h - 3.0); var a := PI + k * PI; var q := c + Vector2(cos(a), sin(a)) * 46.0
	if day: draw_circle(q, 7, Color(1, .82, .4)); for i in 8: var u := Vector2.from_angle(i * TAU / 8.0); draw_line(q + u * 9.5, q + u * 13.0, Color(1, .82, .4, .8), 1.5, true)
	else: draw_circle(q, 7, Color(.82, .9, 1.0)); draw_circle(q + Vector2(3.4, -2.2), 6, Color(.05, .06, .1))
	draw_string_outline(F, c + Vector2(-100, 20), Census.HOURS[int(h)], HORIZONTAL_ALIGNMENT_CENTER, 200, 17, 6, Color(0, 0, 0, .8)); draw_string(F, c + Vector2(-100, 20), Census.HOURS[int(h)], HORIZONTAL_ALIGNMENT_CENTER, 200, 17, Color(.9, .84, .7))
	if sus > 2.0:
		var y := c.y + 32; var col := Color(.95, .82, .5).lerp(Color(1, .25, .15), clampf((sus - 35.0) / 50.0, 0, 1)); draw_rect(Rect2(c.x - W * .5 - 1, y - 1, W + 2, 8), Color(.02, .02, .03, .85)); draw_rect(Rect2(c.x - W * .5, y, W * clampf(sus / 100.0, 0, 1), 6), col)
		var t: String = "Somebody has looked at you" if sus < 35 else ("They are talking about you" if sus < 70 else "Stand still. Say something kind"); var G := UI.font("CormorantGaramond", 600); draw_string_outline(G, Vector2(c.x - 200, y + 26), t, HORIZONTAL_ALIGNMENT_CENTER, 400, 20, 6, Color(0, 0, 0, .8)); draw_string(G, Vector2(c.x - 200, y + 26), t, HORIZONTAL_ALIGNMENT_CENTER, 400, 20, col)
	if ear >= 0:
		var y := size.y * .5 + 70; draw_arc(Vector2(c.x, y), 15, 0, TAU, 28, Color(.03, .04, .05, .8), 5, true); draw_arc(Vector2(c.x, y), 15, -PI / 2, -PI / 2 + TAU * clampf(ear, 0, 1), 28, Color(.7, .88, 1.0), 4, true); var G := UI.font("CormorantGaramond", 600); draw_string_outline(G, Vector2(c.x - 200, y + 42), "Listening", HORIZONTAL_ALIGNMENT_CENTER, 400, 21, 6, Color(0, 0, 0, .8)); draw_string(G, Vector2(c.x - 200, y + 42), "Listening", HORIZONTAL_ALIGNMENT_CENTER, 400, 21, Color(.8, .92, 1.0))
	if not steps.is_empty():
		var o := Vector2(c.x - 210, size.y - 330); draw_rect(Rect2(o.x - 30, o.y - 34, 560, 68), Color(.02, .025, .03, .78)); draw_arc(o, 27, 0, TAU, 32, Color(1, .86, .5).lerp(Color(.45, 1, .72), flash), 3.0 + flash * 3.0, true)
		for s in steps:
			var x: float = o.x + (float(s.t) - beat) * 170.0; if x < o.x - 28 or x > o.x + 515: continue
			var col := Color(.45, 1.0, .72) if s.got == 1 else (Color(.9, .3, .22) if s.got == 2 else Color(.94, .9, .8)); var u: Vector2 = ARROW[s.k][0]; var n := Vector2(-u.y, u.x); var z := Vector2(x, o.y); draw_colored_polygon(PackedVector2Array([z + u * 17, z - u * 8 + n * 14, z - u * 8 - n * 14]), col); draw_line(z - u * 8, z - u * 16, col, 6)
			draw_string(F, z + Vector2(-20, 32), ARROW[s.k][1], HORIZONTAL_ALIGNMENT_CENTER, 40, 14, Color(col, .8))
