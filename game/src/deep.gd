class_name Deep extends Node3D
## Under the ground: the six barrows, the Long Stair, and the room where echoes are kept.
## Floors are laid out from six-metre tiles, far off the edge of the map, one at a time.

const X0 := 3000.0
const Y := 40.0
const T := 6.0
const W := 15
const NC := 45  # two-metre cells, for finding the way
const DIRS := [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]
const INF_ := 9999

var main: Node; var on := false; var kind := ""; var which := 0; var level := 1; var depth := 0; var theme := 0; var door := Vector3.ZERO; var busy := false
var grid := PackedInt32Array(); var rooms: Array = []; var gates := {}; var walk := PackedByteArray(); var flow := PackedInt32Array(); var flow_from := -1; var flow_t := 0.0; var seen_ := PackedByteArray()
var goal := ""; var lamps: Array = []; var warden: Unit; var boss: Unit; var plates: Array = []; var gone_down := false; var key := false;  # somebody down here has been given it
var vows: Array = []; var night := -1; var night_t := 0.0; var gifts: Array = []; var tints := {}; var follow: OmniLight3D; var start_at := Vector3.ZERO; var stair_at := Vector3.ZERO; 
func _ready() -> void: process_mode = Node.PROCESS_MODE_PAUSABLE
func tile(i: int, j: int) -> Vector3: return Vector3(X0 + (i - W / 2) * T, Y, (j - W / 2) * T)
func get_(i: int, j: int) -> int: return grid[j * W + i] if i >= 0 and j >= 0 and i < W and j < W else 0
func title() -> String: return {"barrow": "The Barrow of %s" % Data.SIX[which % 6][0], "stair": "The Long Stair", "echo": "The Hall of Echoes", "seventh": "The Seventh Grave", "nave": "The Cathedral of the Dawn", "stacks": "The Library, After Hours", "lakebed": "Low Weir", "shut": main.tallow.title() if main.tallow.on else "Tallowcross", "wyrm": Crypt.NAME[which % 6], "hall": "The Hall of the Defeated", "cellar": Data.CELLARS[which][0] if kind == "cellar" else ""}[kind]
func boon(k: String) -> float:
	var t := 0.0
	for g in gifts: t += float(Data.GIFTS[g][2].get(k, 0.0))
	return t

# ------------------------------------------------------------------ in and out
func enter(k: String, i := 0, from := 1) -> void:
	if busy or on or main.dying or main.director.on: return
	if not main.necro.siege.is_empty() or not main.raid.on.is_empty() or main.fight_hold > 0: Game.toast.emit("Not while you are fighting", "warn"); return
	vows = (Game.flags.get("vows", []) as Array).duplicate() if k == "echo" else []; night = 0 if k == "echo" and from == 5 else -1; night_t = 0.0; busy = true; kind = k; which = i; door = Game.player.global_position; gifts = []; Game.player.dismount(); Game.player.control = false; Sfx.ui("ward_break", -8); await main.hud.fade(1, .7).finished
	main.stand_down(); on = true; main.world.under = {"barrow": i, "stair": 0, "echo": 4, "seventh": 0, "nave": 4, "stacks": 3, "lakebed": 0, "hall": 0, "shut": 5, "wyrm": i % 6, "cellar": i / 3}[k]; await floor_(from); busy = false
	if k == "wyrm": main.crypt.begin()
	if k == "cellar": main.cellar.begin()
	if k == "nave": await main.nave.begin()
	if k == "lakebed": main.below.begin()
	if k == "shut": main.tallow.begin()
	if k == "stacks": await main.stacks.begin()
	if k == "stair" and from > 1: for q in mini((from - 1) / 5 * 2, 6): await main.menu.gift(offer())
	if k == "stair" and not Game.has("ls_met"): Game.put("ls_met"); main.director.voice("ls_first")
	if k == "barrow" and not Game.has("sx_met"): Game.put("sx_met"); main.director.voice("sx_first")
func leave(quiet := false) -> void:
	## back up into the weather
	if not on or busy: return
	busy = true; if not quiet: Game.player.control = false; await main.hud.fade(1, .7).finished
	main.borrow.back(true); main.crypt.clear(); clear(); on = false; main.nave.clear(); main.stacks.clear(); main.below.clear(); main.trophies.clear(); main.tallow.clear(); main.cellar.clear(); main.world.under = -1; gifts = []; var extra := 0
	while Game.used() > Game.command() and not Game.roster.is_empty(): var e: Dictionary = Game.roster.filter(func(q): return not q.has("bound"))[-1]; Field.dismiss(e); extra += 1
	if extra > 0: Game.toast.emit("%d of them stayed below" % extra, "")
	var p: Player = Game.player; main.atmos.override = {}; main.atmos.sun.visible = true; main.wild.visible = true; Game.changed.emit()
	if not quiet: p.global_position = main.world.ground(door); p.vel_now = Vector3.ZERO; Field.muster(p.global_position); main.region = -1; main.atmos.update(p.global_position, 1, true); p.control = true; main.hud.fade(0, 1.0); Game.save_game()
	busy = false
func vow(k: String) -> bool: return on and kind == "echo" and k in vows
func alone() -> bool: return vow("alone") or kind == "wyrm"
func descend() -> void:
	if busy: return
	busy = true; Game.player.control = false; Sfx.ui("ward_break", -10); await main.hud.fade(1, .6).finished; var last := depth
	if kind == "stair":
		Game.put("stair_best", maxi(int(Game.flags.get("stair_best", 0)), last)); var pay := 40 + 12 * Game.level + 10 * last; Game.souls += pay; Game.gain(int(Data.need(Game.level) * .04)); Game.toast.emit("Level %d is behind you.   +%d souls" % [last, pay], "soul")
		if last % 5 == 0: Game.put("stair_from", maxi(int(Game.flags.get("stair_from", 1)), last + 1))
		main.hud.black.color.a = 1.0; await main.menu.gift(offer())
	await floor_(depth + 1); busy = false
	if kind == "stair" and depth in [5, 10, 15] and not Game.has("ls_%d" % depth): Game.put("ls_%d" % depth); main.director.voice("ls_%d" % depth)
func offer() -> Array:
	var pool: Array = Data.GIFTS.keys().filter(func(g): return gifts.count(g) < 2); pool.shuffle(); return pool.slice(0, 3)
func clear() -> void:
	for u in Field.units.duplicate(): if u.team == Data.HUMAN or u.temp or not u.entry.has("id"): u.remove()
	for c in Field.corpses.duplicate(): c.remove()
	for n in get_children(): n.queue_free()
	main.world.remove("deep"); main.world.open.erase("deep"); main.things = main.things.filter(func(t): return not t.has("deep")); if Game.player and Game.player.near.has("deep"): Game.player.near = {}
	lamps = []; plates = []; rooms = []; gates = {}; warden = null; boss = null; follow = null; flow_from = -1; gone_down = false; key = false
	for id in main.world.marks.keys(): if (id as String).begins_with("rib"): main.world.remove(id); main.world.open.erase(id)

# ------------------------------------------------------------------ laying out a floor
func floor_(n: int) -> void:
	main.borrow.back(true)
	clear(); depth = n; var p: Player = Game.player; theme = {"barrow": which, "stair": (n - 1) / 5 % 6, "echo": 4, "seventh": 0, "nave": 4, "stacks": 3, "lakebed": 0, "hall": 0, "shut": 5, "wyrm": which % 6, "cellar": which / 3}[kind]; main.world.under = theme
	level = {"barrow": maxi(int(Data.SIX[which % 6][3]), Game.level - 3), "cellar": maxi([2, 6, 11, 16, 21, 14][which / 3 % 6], Game.level - 3), "stair": Game.level - 1 + (n - 1) / 2, "echo": Game.level + 1, "seventh": Game.level, "nave": maxi(24, Game.level), "stacks": maxi(16, Game.level), "lakebed": Game.level, "wyrm": maxi(Crypt.LV[which % 6], Game.level - 2), "shut": maxi(Shut.LV + 1, Game.level), "hall": Game.level}[kind]
	if kind == "echo": level += int(Game.flags.get("echo_" + echo_kind(), 0))
	var plan := "maze"
	if kind == "echo" or kind == "stair" and n % 5 == 0: plan = "arena"
	elif kind == "seventh" or kind == "barrow" and n == 3: plan = "tomb"
	elif kind == "cellar": plan = "cellar"
	elif kind == "wyrm": plan = "wyrm"
	if kind == "nave": plan = "nave"; grid.resize(W * W); grid.fill(0); _room(Rect2i(5, 1, 5, 12)); main.nave.build(); follow = OmniLight3D.new(); follow.light_color = Color(.7, .85, .8); follow.light_energy = 1.0; follow.omni_range = 13; add_child(follow); _cells()
	if kind == "stacks": plan = "stacks"; grid.resize(W * W); grid.fill(0); _room(Rect2i(5, 3, 5, 9)); main.stacks.build(); follow = OmniLight3D.new(); follow.light_color = Color(.8, .8, 1); follow.light_energy = .8; follow.omni_range = 10; add_child(follow); _cells()
	if kind == "lakebed": plan = "lakebed"; grid.resize(W * W); grid.fill(0); _room(Rect2i(1, 0, 13, 15)); main.below.build(); follow = OmniLight3D.new(); follow.light_color = Color(.6, 1, .9); follow.light_energy = 1.1; follow.omni_range = 12; add_child(follow); _cells()
	if kind == "hall": plan = "hall"; grid.resize(W * W); grid.fill(0); _room(Rect2i(5, 3, 5, 9)); main.trophies.build(); _cells()
	if kind == "shut": plan = "shut"; grid.resize(W * W); grid.fill(0); _room(Rect2i(0, 0, W, W)); main.tallow.build(); follow = OmniLight3D.new(); follow.light_color = Color(.8, .95, .7); follow.light_energy = .7; follow.omni_range = 11; add_child(follow); _cells()
	for t in 9 if not plan in ["nave", "stacks", "lakebed", "hall", "shut"] else 0:
		grid.resize(W * W); grid.fill(0)
		if plan == "maze": _maze()
		elif plan == "wyrm": main.crypt.layout()
		elif plan == "arena": _room(Rect2i(5, 4, 5, 5)); _room(Rect2i(7, 11, 1, 2)); _path(Vector2i(7, 11), Vector2i(7, 8))
		else: _room(Rect2i(6, 5, 3, 3)); _room(Rect2i(7, 10, 1, 2)); _path(Vector2i(7, 10), Vector2i(7, 7))
		if plan != "maze": rooms.reverse()
		_build(plan); _cells(); if plan != "maze" or t == 8 or _fair(): break
		clear()
	if plan == "arena": _foe_boss(rooms[1].mid)
	main.wild.visible = false; main.atmos.sun.visible = false
	if plan == "nave": main.nave.air()
	elif plan == "stacks": main.stacks.air()
	elif plan == "lakebed": main.below.air()
	elif plan == "hall": main.trophies.air()
	elif plan == "shut": main.tallow.air()
	else: air()
	main.atmos.update(start_at, 1, true)
	p.global_position = start_at; p.vel_now = Vector3.ZERO; p.yaw = PI if plan == "maze" else 0.0; p.facing = p.yaw + PI; Field.rally(); if (plan != "stacks" or main.stacks.over) and not alone(): Field.muster(start_at)
	else:
		for u in Field.allies(): u.remove()
	main.fight_hold = 0.0
	Sfx.play_music("lamp" if plan == "lakebed" else "title" if plan == "hall" else "vigil" if plan == "wyrm" else "tallow" if plan == "shut" else "under" if not plan in ["nave", "stacks"] else ("stacks" if plan == "stacks" else ("softly" if main.nave.over else "hymn")), 1.5); for a in ["night", "field", "forest", "wind", "city", "dead"]: Sfx.ambience(a, a == "dead")
	await get_tree().create_timer(.25, false).timeout; p.control = true; main.hud.fade(0, 1.2)
	if kind == "nave" and not Game.has("nave_met") or kind == "stacks" and not Game.has("stacks_met"): return  # somebody is about to speak
	main.hud.banner(title(), ["", "The first level", "The second level", "The last of it"][mini(n, 3)] if kind == "barrow" else ("Level %d" % n if kind == "stair" else (Shut.SUBS[clampi(n, 1, 5)] if kind == "shut" else "")), Crypt.SUB[which % 6] if kind == "wyrm" else Data.CELLARS[which][1] if kind == "cellar" else ("Necromancer level %d" % level if not kind in ["seventh", "nave", "stacks", "lakebed", "hall"] else "The other side of it" if kind == "lakebed" else ""), 2.6)
func _fair() -> bool:
	## no corner of any room walled off by its own furniture
	for m in rooms:
		var r: Rect2i = m.r; var a := 0; var b := 0; var o := tile(r.position.x, r.position.y) - Vector3(2, 0, 2)
		for i in r.size.x * 3: for j in r.size.y * 3: var k := cell(o + Vector3(i * 2, 0, j * 2)); if walk[k]: a += 1; b += int(flow[k] < INF_)
		if b < a * .9: return false
	return true
func air_again() -> void:
	## whatever it was like down here before somebody changed it
	if kind == "nave": main.nave.air()
	elif kind == "shut": main.tallow.air()
	else: air()
func air() -> void:
	var c: Array = Data.UNDER[theme]; main.atmos.override = Atmos.profile(-1, {"top": Color(.004, .005, .007), "hor": Color(.006, .008, .01), "cloud": Color(.01, .01, .012), "sunc": Color(0, 0, 0), "e": 0.0, "amb": c[2], "ae": 1.55 if kind != "wyrm" else 2.5, "fog": c[3], "fd": .013, "cov": 0.0, "st": 0.0, "au": 0.0, "di": 0.0})
func _room(r: Rect2i) -> void:
	for i in range(r.position.x, r.end.x): for j in range(r.position.y, r.end.y): grid[j * W + i] = rooms.size() + 2
	rooms.append({"r": r, "c": r.position + r.size / 2, "out": false, "use": ""})
func _maze() -> void:
	var want := mini(6 + depth / 4 + (1 if kind == "barrow" else 0), 9); var tries := 0
	while rooms.size() < want and tries < 220:
		tries += 1; var s := Vector2i(randi_range(2, 4), randi_range(2, 4)); var q := Vector2i(randi_range(0, W - s.x), randi_range(0, W - s.y)); var r := Rect2i(q, s); var ok := true
		for o in rooms: if (o.r as Rect2i).grow(1).intersects(r): ok = false; break
		if ok: _room(r)
	# every room joined to its nearest neighbour already joined, then one way round so that nobody can be cornered for ever
	var inn := [0]
	while inn.size() < rooms.size():
		var bd := 1e9; var a := 0; var b := 0
		for i in inn: for k in rooms.size(): if not k in inn: var d: float = Vector2(rooms[i].c - rooms[k].c).length(); if d < bd: bd = d; a = i; b = k
		_path(rooms[a].c, rooms[b].c); inn.append(b)
	for x in 2: var a := randi() % rooms.size(); var b := randi() % rooms.size(); if a != b: _path(rooms[a].c, rooms[b].c)
	# you arrive as far from the way down as the place allows
	var far := 0; var best := [0, 1]
	for i in rooms.size():
		var d := _steps(rooms[i].c)
		for k in rooms.size(): var q: Vector2i = rooms[k].c; if d[q.y * W + q.x] > far and d[q.y * W + q.x] < INF_: far = d[q.y * W + q.x]; best = [i, k]
	var A: Dictionary = rooms[best[0]]; var B: Dictionary = rooms[best[1]]; A.use = "start"; B.use = "stair"; var rest_ := rooms.filter(func(r): return r.use == ""); rooms = [A] + rest_ + [B]
func _path(a: Vector2i, b: Vector2i) -> void:
	var p := a; var first := randf() < .5
	while p != b:
		var q := p
		if first and p.x != b.x or not first and p.y == b.y: q.x += signi(b.x - p.x)
		else: q.y += signi(b.y - p.y)
		if get_(q.x, q.y) == 0: grid[q.y * W + q.x] = 1
		if get_(p.x, p.y) != get_(q.x, q.y): gates[_key(p, q)] = true
		p = q
func _key(a: Vector2i, b: Vector2i) -> int: var u := a.y * W + a.x; var v := b.y * W + b.x; return mini(u, v) * 1000 + maxi(u, v)
func opened(a: Vector2i, b: Vector2i) -> bool:
	var u := get_(a.x, a.y); var v := get_(b.x, b.y); return u > 0 and v > 0 and (u == v or gates.has(_key(a, b)))
func _steps(from: Vector2i) -> PackedInt32Array:
	var d := PackedInt32Array(); d.resize(W * W); d.fill(INF_); d[from.y * W + from.x] = 0; var q := [from]; var h := 0
	while h < q.size():
		var p: Vector2i = q[h]; h += 1
		for s in DIRS: var n: Vector2i = p + s; if opened(p, n) and d[n.y * W + n.x] == INF_: d[n.y * W + n.x] = d[p.y * W + p.x] + 1; q.append(n)
	return d

# ------------------------------------------------------------------ raising it
var lots := {}; var heard := {}  # what is there, and what of it makes a sound
func put(n: String, p: Vector3, yaw := 0.0, s := 1.0, solid := 0.0) -> void:
	if not lots.has(n): lots[n] = []
	lots[n].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), p))
	if solid > 0: main.world.add_circle(p.x, p.z, solid, Y + 3.0, "deep")
func glow(p: Vector3, c: Color, e := 1.6, r := 11.0) -> OmniLight3D:
	e *= 2.4; r *= 1.25
	var l := OmniLight3D.new(); l.light_color = c; l.light_energy = e; l.omni_range = r; l.omni_attenuation = 1.3; l.distance_fade_enabled = true; l.distance_fade_begin = 34; l.distance_fade_length = 10; add_child(l); l.global_position = p; return l
func thing(p: Vector3, r: float, t: Variant, f: Callable, on_ := func(): return true, c := Color(.4, 1, .75)) -> void: main.thing(p, r, t, f, on_, c)["deep"] = true
func _build(plan: String) -> void:
	lots = {}; var wd: World = main.world; var tm: Array = Data.UNDER[theme]; goal = "lamps" if rooms.size() >= 5 and randf() < .55 else "warden"
	for i in W: for j in W:
		var v := get_(i, j); if v == 0: continue
		var a := Vector2i(i, j); var c := tile(i, j); var pit: bool = plan == "maze" and rooms[-1].use == "stair" and a == rooms[-1].c
		if not pit and not (plan == "wyrm" and main.crypt.bare(a)): put("dg_floor", c, (randi() % 4) * PI / 2)
		for s in 4:
			var d: Vector2i = DIRS[s]; var b := a + d; var e := c + Vector3(d.x, 0, d.y) * T / 2; var yaw := atan2(-d.x, -d.y); var u := get_(b.x, b.y)
			if opened(a, b):
				if u != v and (d.x + d.y) > 0: put("dg_arch", e, yaw); for m in [-1, 1]: wd.add_box(e.x + cos(yaw) * 2.68 * m, e.z - sin(yaw) * 2.68 * m, .4, .62, yaw, Y + 9, "deep")
				continue
			if u > 0 and (d.x + d.y) < 0: continue  # the other side has already built this one
			var back := Vector3(d.x, 0, d.y) * (.4 if u == 0 else 0.0); var niche: bool = u == 0 and randf() < tm[5]
			put("dg_niche" if niche else "dg_wall", e if u == 0 else e - Vector3(d.x, 0, d.y) * .4, yaw); wd.add_box(e.x + back.x, e.z + back.z, 3.05, .5 if u == 0 else .62, yaw, Y + 9, "deep")
			if not niche and randf() < .3 and tm[4] != "": put(tm[4], e, yaw)
		if v == 1:
			var ns: bool = opened(a, a + DIRS[0]) and opened(a, a + DIRS[2]); var ew: bool = opened(a, a + DIRS[1]) and opened(a, a + DIRS[3])
			if ns != ew:
				put("dg_rib", c, 0.0 if ns else PI / 2)
				if randf() < .24 and depth > 0 and plan == "maze": put("dg_plate", c); plates.append({"p": c, "t": 0.0})
				elif randf() < .4: put("dg_candles", c + (Vector3(2.1, 0, 0) if ns else Vector3(0, 0, 2.1)), randf() * 6); glow(c + Vector3(0, 1.5, 0), tm[1], 1.0, 7)
	for i in rooms.size(): _furnish(rooms[i], i, plan)
	heard = {}; for n in lots: _draw(n, lots[n]); if Hum.THINGS.has(n): heard[n] = lots[n]
	lots = {}; follow = OmniLight3D.new(); follow.light_color = Color(.55, .95, .8); follow.light_energy = 1.7; follow.omni_range = 15; follow.shadow_enabled = Settings.quality >= 1; follow.omni_shadow_mode = OmniLight3D.SHADOW_CUBE; follow.shadow_bias = .06; add_child(follow)
func _draw(n: String, ts: Array) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = _mesh(n); mm.instance_count = ts.size()
	for i in ts.size(): mm.set_instance_transform(i, (ts[i] as Transform3D).translated(-Vector3(X0, Y, 0)))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.lod_bias = Mats.bias(n); add_child(mi); mi.global_position = Vector3(X0, Y, 0)
	if n in ["dg_floor", "dg_candles", "dg_plate"]: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
func _mesh(n: String) -> Mesh:
	## the same stone, quarried from whichever hill this is
	var k := "%s%d" % [n, theme]; if tints.has(k): return tints[k]
	var me: Mesh = Mats.prop_mesh(n).duplicate(); var tint: Color = Data.UNDER[theme][0]
	for i in me.get_surface_count():
		var m: ShaderMaterial = me.surface_get_material(i)
		if m == Mats.world("stone") or m == Mats.world("slab"):
			var q := "m%s%d" % ["a" if m == Mats.world("stone") else "b", theme]
			if not tints.has(q): var d: ShaderMaterial = m.duplicate(); var t: Variant = m.get_shader_parameter("tint"); d.set_shader_parameter("tint", (t if t is Color else Color(1, 1, 1)) * tint); d.set_shader_parameter("moss", .3 if theme in [1, 2] else 0.0); tints[q] = d
			me.surface_set_material(i, tints[q])
	tints[k] = me; return me
func _lamp(p: Vector3, yaw: float) -> Dictionary:
	put("dg_lamp", p, yaw, 1.0, .5); var g := Mats.prop("dg_light"); add_child(g); g.global_position = p; g.rotation.y = yaw; return {"p": p, "g": g, "l": glow(p + Vector3(0, 2.9, 0), Color(1, .8, .46), 2.4, 14), "lit": true}
func dark(l: Dictionary) -> void: l.lit = false; l.g.queue_free(); l.l.light_color = Color(.35, 1, .7); l.l.light_energy = .5; Fx.burst(l.p + Vector3(0, 2.8, 0), {"n": 30, "col": Fx.HOLY, "speed": 3.0, "size": .2, "grav": -2.0, "life": .8}); Sfx.at("ice", l.p, -4)
func _corners(r: Rect2i, inset: float) -> Array:
	var a := tile(r.position.x, r.position.y) - Vector3(1, 0, 1) * (T / 2 - inset); var b := tile(r.end.x - 1, r.end.y - 1) + Vector3(1, 0, 1) * (T / 2 - inset); return [a, Vector3(b.x, Y, a.z), b, Vector3(a.x, Y, b.z)]
func _furnish(m: Dictionary, i: int, plan: String) -> void:
	var r: Rect2i = m.r; var c := (tile(r.position.x, r.position.y) + tile(r.end.x - 1, r.end.y - 1)) / 2; var tm: Array = Data.UNDER[theme]; var K := _corners(r, 1.3); m["mid"] = c; var big := r.size.x >= 3 and r.size.y >= 3
	if plan == "wyrm": if i == 0: main.crypt.furnish()
	if plan == "wyrm": return
	if i == 0:
		start_at = tile(m.c.x, m.c.y) if plan == "maze" else tile(7, 11); var s: Vector3 = K[0] if plan == "maze" else tile(7, r.end.y - 1) + Vector3(0, 0, .4)
		glow(s + Vector3(0, 3, 0), Color(.6, .72, .95), 1.2, 9)
		if plan != "maze": put("dg_up", tile(7, r.end.y - 1), PI); main.world.add_box(tile(7, r.end.y - 1).x, tile(7, r.end.y - 1).z + .8, 2.4, 2.4, 0, Y + 4.7, "deep"); start_at.z = minf(start_at.z, tile(7, r.end.y - 1).z - 5.4)  # clear of the steps, with room behind you to be seen from
		else: _against(m, "dg_up")
		thing(start_at if plan == "maze" else tile(7, r.end.y - 1), 3.6, "Climb back up   (leave)", func(): leave(), func(): return main.fight_hold <= 0, Color(.6, .72, .95)); return
	if plan == "tomb": _tomb(c, K); return
	if plan == "cellar": main.cellar.furnish(self, which, c, K); return
	if plan == "arena":
		for q in 4: put("dg_pillar", K[q] + (c - K[q]).limit_length(3.4), 0, 1.0, .85)
		for q in 4: glow(K[q] + (c - K[q]).limit_length(2.0) + Vector3(0, 2.2, 0), tm[1] if kind == "stair" else Color(.7, .85, 1), 3.6, 17); put("dg_candles", K[q], q); put("dg_urns", K[q].lerp(K[(q + 1) % 4], .3), q, 1.0, .5)
		return
	if big: for q in 4: put("dg_pillar", K[q] + (c - K[q]).normalized() * 4.6, 0, 1.0, .85)
	if m.use == "stair":
		put("dg_stair", tile(m.c.x, m.c.y)); stair_at = tile(m.c.x, m.c.y); main.world.add_box(stair_at.x, stair_at.z, 2.95, 2.95, 0, Y + 1.0, "deep"); glow(stair_at + Vector3(0, .8, 0), Color(.3, 1, .7), 1.6, 9)
		thing(stair_at, 5.2, func(): return "Go down" if way_open() else ("Go down   (the lamps are still lit)" if goal == "lamps" else "Go down   (the warden has the key)"), func(): if way_open(): descend() else: Sfx.ui("deny"))
	else:
		var roll := randf()
		if roll < .4: for q in 3 if big else 2: put("dg_sarc", c + Vector3((q - 1) * 3.0 if r.size.x >= r.size.y else 0.0, 0, 0 if r.size.x >= r.size.y else (q - 1) * 3.0), 0 if r.size.x >= r.size.y else PI / 2, 1.0, .85)
		elif roll < .7: put("dg_rubble", c + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), randf() * 6, 1.0, 1.2)
		elif roll < .85 and big: put("bone_pile", c, 0, 1.7, 1.0)
	for q in 4: if randf() < .6: put("dg_urns" if randf() < .55 else "dg_candles", K[q], randf() * 6)
	glow(c + Vector3(0, 3.2, 0), tm[1], 1.9, 13); put("dg_candles", K[1], 1.0)
	if m.use == "" and randf() < (.6 if kind == "barrow" else .42): _chest(K[2] + (c - K[2]).normalized() * .9, atan2(c.x - K[2].x, c.z - K[2].z))
	if goal == "lamps" and i in [1, 2, 3] and m.use == "": lamps.append(_lamp(c + (K[3] - c) * .45, 0)); var l: Dictionary = lamps[-1]; thing(l.p, 2.8, "Put out the lamp", func(): dark(l); Game.gain(10 + 4 * level); Game.toast.emit("%d still lit" % left() if left() > 0 else "The way down is open", "quest"), func(): return l.lit, Color(1, .8, .4))
func _against(m: Dictionary, n: String) -> void:
	## with its back to a real wall, not to a doorway
	var r: Rect2i = m.r
	for i in range(r.position.x, r.end.x):
		for s in [2, 0]:
			var a := Vector2i(i, r.position.y if s == 2 else r.end.y - 1); var d: Vector2i = DIRS[s]
			if not opened(a, a + d) and get_(a.x + d.x, a.y + d.y) == 0: var c := tile(a.x, a.y) + Vector3(d.x, 0, d.y) * .2; put(n, c, atan2(-d.x, -d.y)); main.world.add_box(c.x + d.x * 1.5, c.z + d.y * 1.5, 2.4, 1.6, 0, Y + 3, "deep"); start_at = tile(a.x, a.y) - Vector3(d.x, 0, d.y) * 3.4; return
func _chest(p: Vector3, yaw: float) -> void:
	var c := Mats.prop("chest"); add_child(c); c.global_position = p; c.rotation.y = yaw; main.world.add_circle(p.x, p.z, .7, Y + 1, "deep"); glow(p + Vector3(0, 1, 0), Color(.5, 1, .75), .5, 4); var st := {"shut": true}
	thing(p, 2.6, "Open the chest", func(): st.shut = false; loot(p); c.queue_free(), func(): return st.shut, Color(.75, .72, .6))
func loot(p: Vector3, better := false) -> void:
	Sfx.at("chest", p); Fx.soul(p + Vector3.UP, 30); var n := 30 + 9 * level; Game.souls += n; Game.toast.emit("+%d souls" % n, "soul"); var pool: Array = Data.ITEMS.keys().filter(func(k): return not k in Game.bag and Data.ITEMS[k].get("deep", false) and Data.ITEMS[k].q <= 1 + level / 8 + int(better))
	if not pool.is_empty() and (better or randf() < .3): Game.give(pool.pick_random())

# ------------------------------------------------------------------ what waits there
func echo_kind() -> String: return ["hale", "elowen", "bram", "ysolde", "cassian"][which]
func _foe_boss(c: Vector3) -> void:
	var k: String = echo_kind() if kind == "echo" else ["vigilant", "abbess", "reliquary", "kennel", "lampwright"][(depth / 5 - 1) % 5]
	boss = Field.spawn(k, c, Data.HUMAN, level); boss.rotation.y = 0; boss.mhp *= 1.0 + (.3 * int(Game.flags.get("echo_" + k, 0)) if kind == "echo" else .06 * (depth / 5 - 1)); boss.hp = boss.mhp; boss.dmg *= .78 if kind == "stair" else .9; goal = "boss"; boss.restless = vow("sleepless")
	if night >= 0: boss.mhp *= .72; boss.hp = boss.mhp
	if kind == "echo": boss.puppet.param("rim", Color(.6, .8, 1, .8)); boss.puppet.param("livery", Color(.55, .65, .9))
	stair_at = c + Vector3(0, 0, -9)
func _wake_boss() -> void:
	(boss as Boss).active = true; boss.awake = true; main.hud.boss = boss; main.hud.boss_n.text = boss.def.n if kind != "echo" else "An echo of " + boss.def.n; main.hud.boss_t.text = boss.def.get("sub", "What the stones remember"); Sfx.play_music("boss", .8)
	main.hall.begin(boss); main.hall.name_()
	if vow("late"): (boss as Boss).turn_over(1)
	if kind == "stair" and Sfx.lines.has("vg_" + boss.kind): main.director.voice("vg_" + boss.kind)
func _tomb(c: Vector3, K: Array) -> void:
	goal = "tomb"; put("dg_tomb", c + Vector3(0, 0, -4.6)); main.world.add_box(c.x, c.z - 5.2, 1.9, 1.3, 0, Y + 4, "deep"); glow(c + Vector3(0, 3, -2.6), Data.UNDER[theme][1] if kind == "barrow" else Color(.6, .45, 1), 2.6, 14)
	for q in 4: put("dg_candles", K[q], q); put("dg_pillar", K[q] + (c - K[q]).normalized() * 3.2, 0, .9, .8)
	thing(c + Vector3(0, 0, -3), 4.0, "Draw the seven nails" if kind == "barrow" else "Look inside", func(): _open(c + Vector3(0, 0, -3.4)), func(): return not gone_down and not main.director.pending_)
func _open(p: Vector3) -> void:
	if kind == "barrow": main.director.sleeper(which, p)
	else: main.director.seventh(p)
func done() -> void:
	## whoever was in the coffin is not in it now
	gone_down = true; Game.toast.emit("The way back up is quiet", "quest")
func _people(m: Dictionary, i: int) -> void:
	m.out = true; var n := mini(2 + randi() % 2 + int((m.r as Rect2i).get_area() > 6) + depth / (6 if kind == "stair" else 2), 6); var pool: String = Data.UNDER[theme][6]; var R: Rect2i = m.r
	for k in n:
		var q := tile(R.position.x, R.position.y) + Vector3(randf_range(-1.6, (R.size.x - 1) * T + 1.6), 0, randf_range(-1.6, (R.size.y - 1) * T + 1.6)); var s: Vector2 = main.world.settle(Vector2(q.x, q.z), .6); if flow[cell(Vector3(s.x, Y, s.y))] >= INF_: s = Vector2(m.mid.x, m.mid.z) + Vector2(randf_range(-2, 2), randf_range(-2, 2)); s = main.world.settle(s, .6)
		var l := pool[randi() % pool.length()]
		if l == "G" and level < 8: l = "g"
		var u := Field.spawn(Data.LETTER[l], Vector3(s.x, Y, s.y), Data.HUMAN, maxi(1, level)); u.worth = .6 if kind == "barrow" else .35; u.rotation.y = randf() * TAU
		if k == 0 and m.use == "stair" and goal == "warden": u.make_elite(Data.person("guard" if u.kind in ["hound", "sentinel"] else u.kind).name, Data.TRAITS.keys().pick_random()); u.person["epi"] = "had the key"; warden = u; key = true
func left() -> int: return lamps.filter(func(l): return l.lit).size()
func way_open() -> bool: return left() == 0 if goal == "lamps" else (key and (not is_instance_valid(warden) or warden.dead or warden.gone) if goal == "warden" else gone_down)
func objective() -> String:
	match goal:
		"nave": return main.nave.objective()
		"shut": return main.tallow.objective()
		"stacks": return main.stacks.objective()
		"wyrm": return main.crypt.objective()
		"lakebed": return main.below.objective()
		"hall": return ""
		"lamps": return "Put out the lamps of the Vigil   %d left" % left() if left() > 0 else "Find the way down"
		"warden": return "Find the warden, and take the key" if not way_open() else "Find the way down"
		"boss": return "" if gone_down else "Put it down"
		"tomb": return "" if gone_down else ("Draw the seven nails" if kind == "barrow" else "Look inside")
	return ""
func on_died(u: Unit) -> void:
	if kind == "nave": main.nave.on_died(u); return
	if kind == "shut": main.tallow.on_died(u); return
	if u == warden: Game.toast.emit("The warden drops a key", "quest"); Sfx.ui("chest", -4)
	if u != boss or boss == null: return
	if night >= 0 and night < 4: _next(); return
	gone_down = true; var c := boss.global_position; Engine.time_scale = .3; await get_tree().create_timer(.5, true, false, true).timeout; Engine.time_scale = 1.0; main.hud.boss = null; Sfx.play_music("under", 3); Fx.pillar(c, Fx.SOUL, 16, 2.0, 2.0)
	if kind == "echo":
		if night == 4: _all_five(); return
		var k := echo_kind(); var n := int(Game.flags.get("echo_" + k, 0)) + 1; Game.put("echo_" + k, n); var pay := int((150 + 60 * Game.level + 80 * n) * (1.0 + .6 * vows.size())); _kept(k); Game.souls += pay; Game.toast.emit("The echo fades.   +%d souls" % pay, "soul"); if n == 1: Game.points += 1; Game.toast.emit("+1 skill point", "soul")
		if n in [1, 3]: loot(c, true)
	else: loot(c, true); if not Game.has("deep%d" % depth): Game.put("deep%d" % depth); Game.points += 1; Game.toast.emit("+1 skill point", "soul")
	if kind == "stair": var s := Mats.prop("dg_stair"); add_child(s); s.global_position = stair_at + Vector3(0, .02, 0); s.scale = Vector3(.8, .8, .8); main.world.add_box(stair_at.x, stair_at.z, 2.4, 2.4, 0, Y + 1, "deep"); Fx.dust(stair_at, 3, 40); Fx.shake(.6); Sfx.at("quake", stair_at, -2); glow(stair_at + Vector3(0, 1.4, 0), Color(.3, 1, .7), 2.0, 9); thing(stair_at, 4.6, "Go down", func(): descend()); _cells()
	Game.save_game()

func _kept(k: String) -> void:
	## every vow counts once for each of them
	var had := kept(); for v in vows: if not Game.has("vw_%s_%s" % [k, v]): Game.put("vw_%s_%s" % [k, v])
	if kept() > had: Game.toast.emit("%d of 20 vows kept" % kept(), "quest")
	if vows.size() == 4 and not "re23" in Game.bag: Game.give("re23"); Game.points += 1; Game.toast.emit("+1 skill point", "soul")
static func kept() -> int: return Game.flags.keys().filter(func(q): return (q as String).begins_with("vw_")).size()
func _next() -> void:
	## there are five of them, and it is still early
	var c := boss.global_position; Fx.slow(.3, .5); Fx.pillar(c, Fx.SOUL, 14, 1.6, 1.6); main.hall.over(); boss.vanish(); boss = null; night += 1; which = night; var p: Player = Game.player; p.heal(Game.max_hp() * .4); p.ess = Game.max_ess(); for u in Field.allies(): u.heal(u.mhp * .5)
	Game.toast.emit("%d of 5" % night, "soul"); await get_tree().create_timer(3.4, false).timeout; if not on or p.dead: return
	Fx.sigil(rooms[1].mid, 5, .8, 1.4, Fx.HOLY); Sfx.at("choir_hit", rooms[1].mid, 2); await get_tree().create_timer(1.3, false).timeout; if not on or p.dead: return
	_foe_boss(rooms[1].mid); Fx.pillar(boss.global_position, Fx.HOLY, 14, 1.4, 1.2); _wake_boss()
func _all_five() -> void:
	var best := int(Game.flags.get("night_best", 0)); var s := int(night_t); Game.put("night_n", int(Game.flags.get("night_n", 0)) + 1); if best == 0 or s < best: Game.put("night_best", s)
	var pay := int((900 + 260 * Game.level) * (1.0 + .6 * vows.size())); Game.souls += pay; Game.toast.emit("All five, in %d:%02d.   +%d souls" % [s / 60, s % 60, pay], "soul"); main.director.voice("nt_end")
	if not "ch31" in Game.bag: Game.give("ch31"); Game.points += 2; Game.toast.emit("+2 skill points", "soul")
	Game.save_game()

# ------------------------------------------------------------------ each frame
func update(dt: float) -> void:
	if night >= 0 and boss: night_t += dt
	var p: Player = Game.player; var pp := p.global_position; if follow: follow.global_position = pp + Vector3(sin(p.yaw) * 1.6, 3.6, cos(p.yaw) * 1.6)
	flow_t -= dt; var c := cell(pp)
	if flow_t <= 0 and c != flow_from: flow_t = .22; _flow(c)
	if kind == "nave": main.nave.update(dt); return
	if kind == "shut": main.tallow.update(dt); return
	if kind == "wyrm": main.crypt.tick(dt); return
	if kind == "stacks": main.stacks.update(dt); return
	if kind == "lakebed": main.below.update(dt); return
	if kind == "hall": main.trophies.update(dt); return
	if kind == "cellar": main.cellar.update(dt)
	for i in range(1, rooms.size()):
		var m: Dictionary = rooms[i]
		if not m.out and goal != "boss" and goal != "tomb" and goal != "cellar" and (m.mid as Vector3).distance_to(pp) < 27: _people(m, i)
	if boss and is_instance_valid(boss) and not boss.dead and not (boss as Boss).active and (pp.distance_to(boss.global_position) < 17 or boss.hp < boss.mhp): _wake_boss()
	for q in plates:
		q.t -= dt
		if q.t <= 0:
			var hit := pp.distance_to(q.p) < 2.4
			if not hit: for u in Field.units: if u.team == Data.UNDEAD and not u.dead and u.global_position.distance_squared_to(q.p) < 4.4: hit = true; break
			if hit: q.t = 5.0; _flare(q.p)
	var foes := 0
	for u in Field.units: if u.team == Data.HUMAN and not u.dead and u.awake and u.global_position.distance_squared_to(pp) < 900: foes += 1
	if foes > 0: main.fight_hold = 3.0
	if boss == null or gone_down: Sfx.play_music("battle" if main.fight_hold > 0 and foes > 1 or main.fight_hold > 0 and Sfx.cur == "battle" else "under", 1.4)
func _flare(p: Vector3) -> void:
	## a sun-plate: the Vigil sets them where the dead like to walk
	Fx.telegraph(p, 2.7, .85, Color(1, .8, .35)); Sfx.at("holy_small", p); await get_tree().create_timer(.85, false).timeout
	if not on: return
	Fx.pillar(p, Fx.HOLY, 7, 1.6, .7); Fx.holy(p + Vector3.UP, 30); Fx.light(p + Vector3.UP * 2, Fx.HOLY, 7, .5, 12); Sfx.at("holy", p, -3); Field.harm(p, Data.HUMAN, 2.7, Data.dmg("guard", level) * 2.0, self, {"knock": 5.0})

# ------------------------------------------------------------------ finding the way
func cell(p: Vector3) -> int: var i := int((p.x - X0 + NC) / 2.0); var j := int((p.z + NC) / 2.0); return clampi(j, 0, NC - 1) * NC + clampi(i, 0, NC - 1)
func spot(k: int) -> Vector3: return Vector3(X0 - NC + (k % NC) * 2.0 + 1.0, Y, -NC + (k / NC) * 2.0 + 1.0)
func _cells() -> void:
	walk.resize(NC * NC); seen_.resize(NC * NC); seen_.fill(0)
	for k in NC * NC: var q := spot(k); var i := int((q.x - X0 + NC) / T); var j := int((q.z + NC) / T); walk[k] = int(get_(i, j) > 0 and main.world.push(Vector2(q.x, q.z), .5).distance_squared_to(Vector2(q.x, q.z)) < .003)
	flow_from = -1; _flow(cell(start_at))
func _flow(from: int) -> void:
	flow_from = from; flow.resize(NC * NC); flow.fill(INF_); flow[from] = 0; var q := PackedInt32Array([from]); var h := 0
	while h < q.size():
		var k := q[h]; h += 1; var d := flow[k] + 1; var x := k % NC
		if x > 0 and walk[k - 1] and flow[k - 1] > d: flow[k - 1] = d; q.append(k - 1)
		if x < NC - 1 and walk[k + 1] and flow[k + 1] > d: flow[k + 1] = d; q.append(k + 1)
		if k >= NC and walk[k - NC] and flow[k - NC] > d: flow[k - NC] = d; q.append(k - NC)
		if k < NC * (NC - 1) and walk[k + NC] and flow[k + NC] > d: flow[k + NC] = d; q.append(k + NC)
		if d < 9: seen_[k] = 1
func near(p: Vector3) -> Vector3:
	## the nearest place that can be walked to
	if walk.is_empty(): return p
	var k := cell(p); if walk[k] and flow[k] < INF_: var s: Vector2 = main.world.push(Vector2(p.x, p.z), .5); return Vector3(s.x, Y, s.y)
	var bd := 1e9; var to := k
	for q in NC * NC: if walk[q] and flow[q] < INF_: var d := spot(q).distance_squared_to(p); if d < bd: bd = d; to = q
	return spot(to) + Vector3(randf_range(-.15, .15), 0, randf_range(-.15, .15))
func sees(a: Vector3, b: Vector3) -> bool:
	## a clear lane as wide as a pair of shoulders, not just a line
	if kind == "wyrm": return main.world.clear(a + Vector3(0, 1.3, 0), b + Vector3(0, 1.3, 0), .8)  # they can see across a hole
	var d := Vector3(b.x - a.x, 0, b.z - a.z); var L := d.length(); if L < 1.0: return true
	var side := Vector3(d.z, 0, -d.x) / L * .5; var n := int(L / .8) + 1
	for i in range(1, n): var q := a + d * (float(i) / n); if walk[cell(q + side)] == 0 or walk[cell(q - side)] == 0: return false
	return true
func steer(a: Vector3, b: Vector3, yours: bool) -> Vector3:
	## straight there if nothing is in the way; otherwise the way the necromancer went
	if walk[cell(b)] == 0 and not yours: return b
	if walk[cell(b)] == 0: b = Game.player.global_position + (b - Game.player.global_position) * .3
	if sees(a, b): return b
	var k := cell(a); var best := flow[k]; var to := k; var x := k % NC; var y := k / NC
	for i in range(maxi(x - 1, 0), mini(x + 2, NC)): for j in range(maxi(y - 1, 0), mini(y + 2, NC)):
		var q := j * NC + i
		if flow[q] < best and (i == x or j == y or walk[y * NC + i] and walk[j * NC + x]): best = flow[q]; to = q
	return spot(to) if to != k else b
func markers() -> Array:
	if kind == "nave": return main.nave.markers()
	if kind == "shut": return main.tallow.markers()
	if kind == "stacks": return main.stacks.markers()
	if kind == "lakebed": return main.below.markers()
	if kind == "hall": return []
	var o := []; if way_open() and goal != "tomb" and kind != "echo": o.append({"pos": stair_at, "col": Color(.4, 1, .75), "s": 8.0})
	elif goal == "lamps":
		for l in lamps: if l.lit: o.append({"pos": l.p, "col": Color(1, .8, .4), "s": 6.0})
	elif goal == "warden" and stair_at != Vector3.ZERO: o.append({"pos": stair_at, "col": Color(1, .5, .3), "s": 6.0})
	return o
