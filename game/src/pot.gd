class_name Pot extends Control
## The top of the brew, looked at from above. What is on the top is what is underneath.

signal turned
var at := Vector2.ZERO; var road := PackedVector2Array(); var trail := PackedVector2Array(); var put: Array = []; var form := 0; var ground := false; var stirring := false; var spoilt := 0; var into := -1; var water := 2; var t := 0.0; var seen := PackedByteArray(); var flash := 0.0; var over := ""; var done := false
const R := 372.0; const PACE := .30
func _init() -> void: custom_minimum_size = Vector2(R * 2 + 44, R * 2 + 44); mouse_filter = Control.MOUSE_FILTER_IGNORE; process_mode = Node.PROCESS_MODE_ALWAYS; trail.append(Vector2.ZERO); _load()
func _load() -> void:
	seen.resize(Herbal.GRID * Herbal.GRID); var M: Array = Game.flags.get("br_map", []); for y in mini(M.size(), Herbal.GRID): for x in Herbal.GRID: seen[y * Herbal.GRID + x] = int(int(M[y]) >> x & 1)
	look(Vector2.ZERO, .19)
func store() -> void:
	var M := []
	for y in Herbal.GRID:
		var b := 0; for x in Herbal.GRID: b |= int(seen[y * Herbal.GRID + x]) << x
		M.append(b)
	Game.flags["br_map"] = M
func look(p: Vector2, r: float) -> void:
	## it clears as you go over it, and it stays clear
	var G := Herbal.GRID; var c := (p + Vector2.ONE) * .5 * G; var n := ceili(r * G * .5)
	for y in range(maxi(0, int(c.y) - n), mini(G, int(c.y) + n + 1)): for x in range(maxi(0, int(c.x) - n), mini(G, int(c.x) + n + 1)): if Vector2(x + .5, y + .5).distance_to(c) < r * G * .5: seen[y * G + x] = 1
func clear_at(p: Vector2) -> bool: var c := Vector2i((p + Vector2.ONE) * .5 * Herbal.GRID); return c.x >= 0 and c.y >= 0 and c.x < Herbal.GRID and c.y < Herbal.GRID and seen[c.y * Herbal.GRID + c.x] == 1
func share() -> float:
	var n := 0; for q in seen: n += q
	return clampf(n / (PI * .25 * seen.size()), 0, 1)
func add(k: String) -> bool:
	if done or put.size() >= Herbal.FULL: return false
	put.append([k, int(ground)]); var o := road[-1] if not road.is_empty() else at; for q in Herbal.road(k, ground): road.append(o + q)
	flash = 1.0; return true
func thin() -> void:
	## a little more water, and it all comes back towards the middle
	if water <= 0 or done: return
	water -= 1; put.append(["~", 0]); road = PackedVector2Array(); for i in range(1, 15): road.append(at.lerp(at * .6, i / 14.0))
func stir(dt: float) -> void:
	var go := PACE * dt
	while go > 0 and not road.is_empty() and not done:
		var v := road[0] - at; var L := v.length()
		if L <= go: at = road[0]; road.remove_at(0); go -= L
		else: at += v / L * go; go = 0.0
		if trail.is_empty() or trail[-1].distance_to(at) > .012: trail.append(at); look(at, .17); _touch()
func _touch() -> void:
	var n := -1; for i in Herbal.SCUM.size(): if at.distance_to(Vector2(Herbal.SCUM[i][0], Herbal.SCUM[i][1])) < Herbal.SCUM[i][2]: n = i
	if n >= 0 and into != n: spoilt += 1; flash = 1.0; Game.main.brew.catching(spoilt)
	into = n
	if at.length() > 1.0: spoilt = 9; at = at.limit_length(1.0); road = PackedVector2Array()
func what() -> Array:
	## what it would be, if you took it off now, and how good
	if spoilt >= 3: return ["soup", 1]
	for k in Herbal.MAKES:
		var d := at.distance_to(Vector2(Herbal.MAKES[k].at[0], Herbal.MAKES[k].at[1])); if d > Herbal.NEAR[0]: continue
		return [k, clampi((3 if d < Herbal.NEAR[2] else (2 if d < Herbal.NEAR[1] else 1)) - spoilt, 1, 3)]
	return ["soup", 1]
func _process(dt: float) -> void:
	t += dt; flash = maxf(0, flash - dt * 1.6)
	if stirring and not road.is_empty(): stir(dt); turned.emit()
	var w: String = what()[0] if at != Vector2.ZERO else ""; if w == "soup": w = ""
	if w != over: over = w; turned.emit()
	queue_redraw()
func pt(p: Vector2) -> Vector2: return size * .5 + Vector2(p.x, -p.y) * R
func _draw() -> void:
	var c := size * .5; var base: Color = [Color(.035, .085, .085), Color(.10, .075, .022), Color(.105, .018, .02)][form]; var lit: Color = [Color(.16, .34, .32), Color(.40, .29, .10), Color(.40, .08, .07)][form]
	draw_circle(c, R + 20, Color(.09, .09, .1)); draw_arc(c, R + 15, 0, TAU, 96, Color(.24, .24, .27), 9, true); draw_arc(c, R + 19, PI * 1.1, PI * 1.65, 40, Color(.42, .42, .46, .8), 3, true); draw_circle(c, R + 6, Color(.02, .02, .022)); draw_circle(c, R, base)
	var G := Herbal.GRID; var s := R * 2.0 / G
	for y in G: for x in G: if seen[y * G + x] == 1: var q := Vector2((x + .5) / G * 2 - 1, (y + .5) / G * 2 - 1); if q.length() < .97: var z := s * 2.5; draw_texture_rect(Fx.soft, Rect2(pt(q) - Vector2(z, z) * .5, Vector2(z, z)), false, Color(lit, .17 + .05 * sin(t * .9 + x * .7 + y * .5)))
	for i in 5: var a := t * (.1 + .02 * i) + i * 1.3; draw_arc(c, R * (.25 + .16 * i), a, a + 1.7, 30, Color(1, 1, 1, .035), 2.0, true)
	var F := UI.font("Cinzel", 600); for q in [["Hot", Vector2(0, .93)], ["Cold", Vector2(0, -.95)], ["Still", Vector2(-.92, 0)], ["Quick", Vector2(.91, 0)]]: draw_string(F, pt(q[1]) + Vector2(-50, 6), q[0], HORIZONTAL_ALIGNMENT_CENTER, 100, 17, Color(.86, .8, .66, .55))
	for q in Herbal.SCUM:
		var p := Vector2(q[0], q[1]); if not clear_at(p): continue
		for i in 7: var a := i * .9 + sin(t * .3 + i) * .1; var r: float = q[2] * R; draw_circle(pt(p) + Vector2(cos(a), sin(a)) * r * .5, r * (.42 + .1 * sin(i * 2.3)), Color(.62, .57, .43, .32))
		draw_arc(pt(p), q[2] * R, 0, TAU, 36, Color(.85, .8, .62, .35), 1.5, true)
	for k in Herbal.MAKES:
		var M: Dictionary = Herbal.MAKES[k]; var p := Vector2(M.at[0], M.at[1]); if p.length() > 1.0 or not clear_at(p): continue
		var kn: bool = Game.main.brew.known().has(k); var o := pt(p); var g: float = .5 + .18 * sin(t * 1.7 + p.x * 9.0); draw_texture_rect(Fx.soft, Rect2(o - Vector2(66, 66), Vector2(132, 132)), false, Color(M.c, g)); for i in 3: draw_arc(o, Herbal.NEAR[i] * R, 0, TAU, 40, Color(M.c, [.22, .34, .7][i]), 1.5 if i < 2 else 2.0, true)
		draw_string_outline(F, o + Vector2(-90, 7), M.n if kn else "?", HORIZONTAL_ALIGNMENT_CENTER, 180, 19 if kn else 28, 6, Color(0, 0, 0, .8)); draw_string(F, o + Vector2(-90, 7), M.n if kn else "?", HORIZONTAL_ALIGNMENT_CENTER, 180, 19 if kn else 28, Color(1, 1, 1, .92))
	if trail.size() > 1:
		var q := PackedVector2Array(); for p in trail: q.append(pt(p))
		draw_polyline(q, Color(.95, .92, .8, .5), 3.0, true)
	var last := at
	for i in road.size():
		if i % 2 == 0: draw_line(pt(last), pt(road[i]), Color(1, .95, .75, .85), 2.2, true)
		last = road[i]
	if not road.is_empty(): draw_arc(pt(road[-1]), 9, 0, TAU, 20, Color(1, .95, .75, .85), 2.0, true)
	var m := pt(at); for i in 9: var u := fmod(t * (.5 + .07 * i) + i * .37, 1.0); var a := i * 2.4; draw_arc(m + Vector2(cos(a), sin(a)) * (8 + 13 * u), 2.0 + 4.0 * u, 0, TAU, 12, Color(1, 1, .9, .5 * (1.0 - u)), 1.2, true)
	draw_circle(m, 8.0 + 5.0 * flash, Color(1, .96, .8)); draw_circle(m, 4.5, base)
