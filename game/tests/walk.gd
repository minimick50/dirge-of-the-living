extends Node
# walks like a player (no teleport): along every road, then from the road network to every point of interest
var main: Node
func step_to(p: Vector3, t: Vector3, secs: float, r := 2.0) -> Array:
	## simple human steering: go straight, slide round whatever is in the way
	var tm := 0.0; var best := 1e9; var stuck := 0.0; var side := 1.0; var det := 0.0
	while tm < secs:
		var d := Vector2(t.x - p.x, t.z - p.z); var L := d.length()
		if L < r: return [true, p, tm]
		var dir := d / L
		if det > 0: dir = dir.rotated(side * 1.25); det -= .05
		var o := p; p = main.world.walk(p, dir * 4.9 * .05, .45); tm += .05
		if Vector2(p.x - o.x, p.z - o.z).length() < .09: stuck += .05
		else: stuck = maxf(0, stuck - .02)
		if stuck > .3: stuck = 0; det = randf_range(.6, 2.2); side = -side if randf() < .5 else side
	return [false, p, tm]
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; seed(4); main.director.fast = true; await main.begin(true); main.state = "test"; var w: World = main.world; var bad := []
	print("wards block: ")
	for q in w.info.wards:
		var p: Vector3 = main.where(q.id); var rad := Vector3(p.x, 0, p.z).normalized(); var tn := Vector3(-rad.z, 0, rad.x); var a := w.ground(p - tn * 9); var r := step_to(a, w.ground(p + tn * 9), 8.0); print("   ", q.id, " closed: ", "LEAKS" if r[0] else "holds")
	# can a player climb around a closed ward? flood fill on a 3 m grid from the start
	# every cell remembers the exact spot a walker really stood on, so no height is gained for free
	var flood := func() -> Dictionary:
		var g: Vector3 = main.where("grave"); var seen := {Vector2i(roundi(g.x / 2), roundi(g.z / 2)): g}; var st := [Vector2i(roundi(g.x / 2), roundi(g.z / 2))]
		while st.size() > 0:
			var c: Vector2i = st.pop_back(); var a: Vector3 = seen[c]
			for n in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
				var q: Vector2i = c + n
				if seen.has(q) or absi(q.x) > 320 or absi(q.y) > 320: continue
				var b := a
				for k in 12: b = w.walk(b, Vector2(q.x * 2.0 - b.x, q.y * 2.0 - b.z).limit_length(.3), .45)
				if roundi(b.x / 2) == q.x and roundi(b.z / 2) == q.y: seen[q] = b; st.append(q)
		return seen
	var regs := func(s: Dictionary) -> Array:
		var c := [0, 0, 0, 0, 0, 0]
		for k in s: c[w.region_at(k.x * 2.0, k.y * 2.0)] += 1
		return c
	var s1 := {}; var names := ["none", "w1", "w2", "w3", "w4", "gate", "w6"]
	for nm in names:
		if nm != "none": w.remove(nm)
		var part: String = main.auto.get("part", ""); var ix: int = names.find(nm)
		if part != "" and {"a": ix > 1, "b": ix < 2 or ix > 3, "c": ix < 4}[part]: continue
		s1 = flood.call(); print("open up to %-5s cells reachable per land: " % nm, regs.call(s1)); _pic(s1, "user://reach_%s.png" % nm)
	if main.auto.get("part", "c") != "c": get_tree().quit(); return
	for t in main.things:
		var c := Vector2i(roundi(t.pos.x / 2), roundi(t.pos.z / 2)); var ok := false
		for i in range(-2, 3): for j in range(-2, 3): ok = ok or (s1.has(c + Vector2i(i, j)) and Vector2((c.x + i) * 2 - t.pos.x, (c.y + j) * 2 - t.pos.z).length() < t.r + .8)
		if not ok: bad.append(["thing", str(t.text.call() if t.text is Callable else t.text).left(40), Vector2(t.pos.x, t.pos.z)])
	for c in w.info.camps:
		var ok := false
		for i in range(-2, 3): for j in range(-2, 3): ok = ok or s1.has(Vector2i(roundi(c.x / 2) + i, roundi(c.z / 2) + j))
		if not ok: bad.append(["camp", c.id])
	for i in w.info.roads.size():
		var rd: Array = w.info.roads[i]; var p := w.at(rd[0][0], rd[0][1])
		for k in range(1, rd.size()):
			var r := step_to(p, w.at(rd[k][0], rd[k][1]), 14.0, 3.2); p = r[1]
			if not r[0]: bad.append(["road", i, k, Vector2(rd[k][0], rd[k][1])]); p = w.at(rd[k][0], rd[k][1])
	print("problems: ", bad.size()); for b in bad: print("   ", b)
	get_tree().quit()

func _pic(s: Dictionary, f: String):
	var im: Image = (load("res://data/map.webp") as Texture2D).get_image(); im.convert(Image.FORMAT_RGB8); im.resize(1280, 1280)
	for k in s: for i in 2: for j in 2: var x := clampi(k.x * 2 + 640 + i, 0, 1279); var y := clampi(k.y * 2 + 640 + j, 0, 1279); im.set_pixel(x, y, im.get_pixel(x, y).lerp(Color(0, 1, .4), .5))
	im.resize(800, 800); im.save_png(f)
