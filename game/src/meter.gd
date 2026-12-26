class_name Meter extends Control
## the one gauge every game by the lake is played on: a needle, the part of the dial it had better be in, and how far you have got

var v := 0.0; var lo := .8; var hi := 1.0; var far := -1.0; var head := ""; var foot := ""; var bad := false; var loop := PackedVector2Array(); var loop_col := Color.WHITE; var dots: Array = []  # [where on the screen, what colour, how big]
func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE; visible = false
func show_(h: String, f: String) -> void: head = h; foot = f; visible = true; far = -1.0; lo = 2.0; hi = 2.0; v = 0.0; bad = false; dots = []; loop = PackedVector2Array()
func _process(_dt: float) -> void: if visible: queue_redraw()
func _draw() -> void:
	if loop.size() > 2: var q := PackedVector2Array(); for c in loop: q.append(c - global_position); if q.size() == loop.size(): draw_polyline(q, Color(0, 0, 0, .5), 6.0, true); draw_polyline(q, loop_col, 3.0, true)
	for q in dots: var c: Vector2 = q[0] - global_position; var s: float = q[2]; draw_colored_polygon(PackedVector2Array([c + Vector2(-s, -s * 1.3), c + Vector2(s, -s * 1.3), c]), q[1])
	var w := size.x; var F := UI.font("Cinzel", 600); var G := UI.font("CormorantGaramond", 600)
	draw_string_outline(F, Vector2(-300, 26), head, HORIZONTAL_ALIGNMENT_CENTER, w + 600, 26, 8, Color(0, 0, 0, .8)); draw_string(F, Vector2(-300, 26), head, HORIZONTAL_ALIGNMENT_CENTER, w + 600, 26, UI.GOLD)
	if lo <= 1.0:
		draw_rect(Rect2(0, 40, w, 20), Color(.03, .03, .04, .9)); draw_rect(Rect2(lo * w, 40, (hi - lo) * w, 20), Color(.2, .75, .5, .75)); draw_rect(Rect2(0, 40, w, 20), Color(.45, .38, .27), false, 2.0)
		var x := clampf(v, 0, 1) * w; draw_rect(Rect2(x - 3, 35, 6, 30), Color(1, .4, .3) if bad else Color(1, .97, .86))
	if far >= 0: draw_rect(Rect2(0, 68, w, 6), Color(.03, .03, .04, .9)); draw_rect(Rect2(0, 68, w * clampf(far, 0, 1), 6), UI.SOUL)
	draw_string_outline(G, Vector2(-300, 98), foot, HORIZONTAL_ALIGNMENT_CENTER, w + 600, 22, 7, Color(0, 0, 0, .8)); draw_string(G, Vector2(-300, 98), foot, HORIZONTAL_ALIGNMENT_CENTER, w + 600, 22, UI.INK)
