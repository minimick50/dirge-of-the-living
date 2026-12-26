class_name Village extends Node
## You take your dead out of a place, and leave the gate open, and the living come back to it. Then you put your hood up, and go and say good morning.
## Nobody is made to do anything. You find out what they would walk out of the last house for, and you tell them that it is there.

const SLOT := 92.0; const EDGE := 51.0; const N := 108
var main: Node; var on := -1; var slot := 0; var t := 0.0; var sus := 0.0; var busy := false; var folk := {}; var kids := {}; var herd: Array = []; var watch: Array = []; var bits: Array = []; var bits_: Array = []; var acts: Array = []
var grid: AStarGrid2D; var org := Vector2.ZERO; var set_ := {}; var cloak: Puppet; var carry := ""; var task := {}; var ear := {}; var hot := {}; var ui: Hooded; var think := 0.0; var refuse_t := 0.0; var hold_q := 0.0; var said := {}; var plan: Array = []; var smoke: Array = []; var glows: Array = []; var free_ := false; var ball := {}; var cur := -1; var knock := 0.0; var natter := 8.0; var lamps := {}; var was := {}; var tie_t := 0.0; var chat_t := 40.0; static var foot := {}

# ------------------------------------------------------------------ who is where, and what you know about them
func P(v: int) -> Dictionary: return Census.PLACE[v]
func mid(v: int) -> Vector3: return main.where(P(v).at) + P(v).off
func at(v: int, x: float, z: float) -> Vector3: var c := mid(v); return main.world.at(c.x + x, c.z + z)
func gate(v: int) -> Vector3: var g: Vector2 = P(v).gate; return at(v, g.x, g.y)
func flag(k: String) -> int: return int(Game.flags.get(k, 0))
func open_(v: int) -> bool: return Game.has("fallen%d" % P(v).land)
func lived(v: int) -> bool: return open_(v) and flag("vl_%d" % v) == 1
func lives(t: String) -> bool: return range(4).any(func(v): return P(v).at == t and lived(v))
func ended(v: int) -> bool: return flag("vl_%d" % v) == 2
func st(id: String) -> int: return flag("vp_" + id)  # 0 about, 1 coming tonight, 2 yours, 3 dead, 4 sent home
func ids(v: int) -> Array: return Census.FOLK.keys().filter(func(k): return Census.FOLK[k].v == v)
func left(v: int) -> Array: return ids(v).filter(func(k): return st(k) < 2)
func gone(v: int) -> Array: return ids(v).filter(func(k): return st(k) in [2, 3])
func spared(v: int) -> int: return ids(v).filter(func(k): return st(k) == 4).size()
func dosed(k: String) -> void:
	## it does not take long to get round
	if k == "sleep": for g in watch: g.a.play("knees_idle", .7, .8); g.l.text = ""; var a: Puppet = g.a; get_tree().create_timer(5.0, false).timeout.connect(func(): if is_instance_valid(a): a.queue_free())
	if k == "sleep": watch = []
	sus = 0.0
func cheer(v: int) -> int: return 0 if main.brew.in_well(v) == "quick" else dread(v)
func dread(v: int) -> int: var n := gone(v).size() * 8 / ids(v).size(); return 0 if n == 0 else (1 if n < 3 else (2 if n < 5 else 3))
func knows(id: String, i: int) -> bool: return flag("vf_" + id) & (1 << i) != 0
func known(id: String) -> int: var f := flag("vf_" + id); return (f & 1) + ((f >> 1) & 1) + ((f >> 2) & 1)
func all_known() -> int: return Census.FOLK.keys().filter(func(k): return known(k) == 3).size()
func taken() -> int: return Census.FOLK.keys().filter(func(k): return st(k) == 2).size()
func mercy() -> int: return Census.FOLK.keys().filter(func(k): return st(k) == 4).size()
func day(v: int) -> int: return flag("vday_%d" % v)
func learn(id: String, i: int) -> void:
	if knows(id, i): return
	Game.flags["vf_" + id] = flag("vf_" + id) | (1 << i); Game.gain(12 + 5 * Game.level); Sfx.ui("page", -8); var q: Dictionary = Census.FOLK[id]; Game.toast.emit("%s   %d of 3" % [q.n, known(id)], "quest"); main.hud.hint("%s\n%s" % [q.n, q.k[i]], 9.0); Game.quest_changed.emit()
func quiet_ok() -> bool: return on < 0 and not main.deep.on and main.boss_live == "" and main.raid.on.is_empty() and main.necro.siege.is_empty() and main.battle.st == Battle.NONE and not main.streets.on and main.stay.on < 0
func markers() -> Array:
	var o := []; var p: Vector3 = main.player.global_position
	if on >= 0:
		for q in acts: if q.on.call(): o.append({"pos": q.pos, "col": Color(1, .85, .45), "s": 7.0})
		if slot == 3: for id in folk: if st(id) == 1: o.append({"pos": gate(on), "col": Color(.45, 1, .72), "s": 9.0}); break
		if ear.is_empty(): var h := _heard(); if not h.is_empty(): o.append({"pos": at(on, h.at[0], h.at[1]), "col": Color(.7, .88, 1.0), "s": 6.0})
		if task.has("back"): var w: Dictionary = _who(task.F.who); if not w.is_empty(): o.append({"pos": w.a.global_position, "col": Color(1, .85, .45), "s": 8.0})
		return o
	for v in 4: if open_(v) and not ended(v) and gate(v).distance_to(p) < 130.0: o.append({"pos": gate(v), "col": Color(.98, .82, .5), "s": 7.0})
	return o

# ------------------------------------------------------------------ the place itself
func reset() -> void: _pack(); was = {}; hot = {}; set_ = {}; lamps = {}; smoke = []; glows = []
func _lamp(v: int) -> void:
	## the last one on the road out. It is lit, which is odd, as there is nobody left to light it
	var g := gate(v); var c := mid(v); var f := Vector3(c.x - g.x, 0, c.z - g.z).normalized(); var s: Vector2 = main.world.settle(Vector2(g.x - f.z * 1.9, g.z + f.x * 1.9), .5); cur = -1; lamps[v] = _put("lamp_post", main.world.at(s.x, s.y), atan2(f.z, -f.x)); _solid("lamp_post", lamps[v].global_transform, "villamp%d" % v); _glow(s, Color(1, .74, .4), 2.4, 10.0, 2.7)
func place() -> void:
	set_ = {}; lamps = {}; for v in 4: main.world.remove("villamp%d" % v); main.world.open.erase("villamp%d" % v)
	smoke = []; glows = []
	for v in 4:
		main.world.remove("vil%d" % v); main.world.open.erase("vil%d" % v); var g := gate(v); main.places["vil%d" % v] = g; var n: String = P(v).n
		main.thing(g, 4.2, "Leave the gate of %s open   (take your dead out of it, and let the living come back)" % n, func(): open_gate(v), func(): return open_(v) and flag("vl_%d" % v) == 0 and quiet_ok(), Color(.98, .82, .5))
		main.thing(g, 4.2, func(): return "Put your hood up, and walk into %s   (%s, %d left)" % [n, (Census.HOURS[flag("vs_%d" % v) % 4] as String).to_lower(), left(v).size()], func(): begin(v), func(): return lived(v) and quiet_ok() and (hot.is_empty() or hot.get("calm", false)), Color(.98, .82, .5))
		if lived(v): _dress(v)
		elif Census.STOOD.has(v): market(v)
func _put(n: String, p: Vector3, yaw: float, keep: Array = []) -> Node3D: var m := Mats.prop(n); m.add_to_group("state"); main.add_child(m); m.global_transform = Transform3D(Basis(Vector3.UP, yaw), p); m.set_meta("vil", cur); keep.append(m); return m
func _solid(n: String, m: Transform3D, id: String) -> void:
	if foot.is_empty(): foot = JSON.parse_string(FileAccess.get_file_as_string("res://assets/footprints.json"))
	var f: Dictionary = foot.get(n, {}); var yaw := m.basis.get_euler().y
	for c in f.get("circles", []): var p := m * Vector3(c[0], 0, c[1]); main.world.add_circle(p.x, p.z, c[2], m.origin.y + f.h, id)
	for c in f.get("boxes", []): var p := m * Vector3(c[0], 0, c[1]); main.world.add_box(p.x, p.z, c[2], c[3], yaw + deg_to_rad(c[4]), m.origin.y + f.h, id)
func _dress(v: int) -> void:
	## what they brought back with them
	if Census.STOOD.has(v): market(v)
	var S := {}; var L := []; set_[v] = S; var id := "vil%d" % v; cur = v; main.world.remove(id); main.world.open.erase(id)
	for q in Census.THINGS[v]:
		var c := mid(v); var r: float = {"vl_table": 1.5, "vl_forge": 1.5, "vl_coop": 1.2, "vl_garden": 1.4, "vl_hives": 1.2, "bunting": .3, "washing": .4, "campfire": 1.0, "vl_flowers": .5}.get(q[1], 1.0 if not (q[1] as String).begins_with("vl_stall") else 1.4)
		var p: Vector2 = main.world.settle(Vector2(c.x + q[2], c.z + q[3]), r); var m := _put(q[1], main.world.at(p.x, p.y), deg_to_rad(q[4]), L); S[q[0]] = [m.global_transform, q[1]]; _solid(q[1], m.global_transform, id)
		if q[1] in ["campfire", "vl_forge", "vl_pot"]: glows.append([_glow(p, Color(1, .55, .24), 2.6 if q[1] == "campfire" else 1.6, 11.0 if q[1] == "campfire" else 6.0, 1.0 if q[1] == "campfire" else 1.2), true])
		elif q[1] in ["vl_table", "vl_desk"]: glows.append([_glow(p, Color(1, .72, .4), 1.0, 5.5, 1.5), false])
	for n in ["house_a", "house_b", "house_c", "cityhouse_a", "cityhouse_b"]:
		for T: Transform3D in main.world.spots.get(n, []):
			if smoke.size() > 26 or Vector2(T.origin.x - mid(v).x, T.origin.z - mid(v).z).length() > 44.0: continue
			var e := Fx.emitter({"n": 9, "loop": true, "col": Color(.78, .78, .8, .34), "speed": .7, "size": 1.5, "grav": .32, "life": 6.0, "add": false, "grow": true}); e.add_to_group("state"); main.add_child(e); e.global_position = T * Vector3(6.0 * .3, {"house_a": 7.2, "house_b": 9.6, "house_c": 6.6}.get(n, 12.8), -7.6 * .2); e.visibility_range_end = 130.0; e.emitting = true; e.set_meta("vil", v); smoke.append(e)
	var D := dread(v); for k in ids(v): if st(k) in [2, 3]: _ribbon(v, k)
	if D >= 1: var g := gate(v); var c := mid(v); var w := (Vector2(c.x - g.x, c.z - g.z)).normalized() * 17.0; var p: Vector2 = main.world.settle(Vector2(g.x + w.x, g.z + w.y), 1.0); var m := _put("vl_missing", main.world.at(p.x, p.y), atan2(-w.x, -w.y), L); _solid("vl_missing", m.global_transform, id)
	cur = -1
	if D >= 3: for k in 2: var g := gate(v); var c := mid(v); var w := (Vector2(c.x - g.x, c.z - g.z)).normalized().rotated(.3 if k == 0 else -.34) * (11.0 + k * 13.0); var p: Vector2 = main.world.settle(Vector2(g.x + w.x, g.z + w.y), 1.8); var m := _put("vl_packed", main.world.at(p.x, p.y), atan2(-w.x, -w.y) + k * .4, L); _solid("vl_packed", m.global_transform, id)
func fell(v: int) -> bool: return (Life.TOWNS[P(v).at][1] as Array).all(func(k): return Game.has("camp_" + k))
func market(v: int) -> void:
	## the day that you came, they had the tables out. Afterwards it all lies as it was left, until somebody comes back to put it straight
	var id := "was%d" % v; main.world.remove(id); main.world.open.erase(id); for n in was.get(v, {}).get("L", []): if is_instance_valid(n): n.queue_free()
	was.erase(v); if flag("vl_%d" % v) != 0: return
	var S := {}; var L: Array = []; var over := fell(v); cur = -2; var c := mid(v); was[v] = {"S": S, "L": L, "over": over}
	for q in Census.THINGS[v]:
		if not q[0] in Census.STOOD[v]: continue
		var k: String = q[1]; var r: float = {"vl_table": 1.5, "vl_garden": 1.4, "vl_hives": 1.2, "bunting": .3, "washing": .4, "campfire": 1.0, "vl_flowers": .5}.get(k, 1.0 if not k.begins_with("vl_stall") else 1.4); var p: Vector2 = main.world.settle(Vector2(c.x + q[2], c.z + q[3]), r)
		if over:
			if k in ["campfire", "washing"]: continue
			k = "vl_spilt" if k == "vl_table" else ("vl_torn" if k.begins_with("vl_stall") else k)
		var m := _put(k, main.world.at(p.x, p.y), deg_to_rad(q[4]), L); S[q[0]] = [m.global_transform, q[1]]; _solid(k, m.global_transform, id)
		if k == "campfire": L.append(_glow(p, Color(1, .55, .24), 2.4, 11.0, 1.0))
		elif v == 0 and k in ["vl_table", "vl_forge"]: L.append(_glow(p, Color(1, .72, .4) if k == "vl_table" else Color(1, .5, .2), 1.1, 6.0, 1.4))  # it is night there
func seat(t: String, i: int) -> Dictionary:
	## where the i-th of them is, when you first see the place, and what they are doing there
	for v in Census.ABOUT:
		if P(v).at != t or not was.has(v) or was[v].over or i >= Census.ABOUT[v].size(): continue
		var q: Array = Census.ABOUT[v][i]; var s: Array = was[v].S[q[0]]; var T: Transform3D = s[0]; var U: Array = Census.USE.get(s[1], [[0, 1.2, 180]]); var u: Array = [.4, 1.25, 180] if q[1] is String else U[int(q[1]) % U.size()]; return {"p": main.world.ground(T * Vector3(u[0], 0, u[1])), "yaw": T.basis.get_euler().y + deg_to_rad(u[2]), "clip": q[2], "R": q[3]}
	return {}
func _glow(p: Vector2, c: Color, e: float, r: float, y: float) -> OmniLight3D: var l := OmniLight3D.new(); l.light_color = c; l.light_energy = e; l.omni_range = r; l.distance_fade_enabled = true; l.distance_fade_begin = 60; l.distance_fade_length = 20; l.add_to_group("state"); main.add_child(l); l.global_position = main.world.at(p.x, p.y) + Vector3.UP * y; l.set_meta("e", e); l.set_meta("vil", cur); return l
func door(v: int, id: String) -> Array: var q: Array = Census.DOORS[v][int(Census.FOLK[id].home) % Census.DOORS[v].size()]; return [at(v, q[0], q[1]), deg_to_rad(q[2])]
func _ribbon(v: int, id: String) -> void:
	## there is one on the door of every house that is short of somebody
	var d := door(v, id); if said.has("rb%s" % str(d[0])): return
	said["rb%s" % str(d[0])] = 1; var f := Vector3(sin(d[1]), 0, cos(d[1])); var p: Vector3 = d[0]
	for i in 30: var q := p - f * i * .1; if main.world.inside(q.x, q.y + 1.2, q.z): p = q; break
	_put("vl_ribbon", p + f * .1 + Vector3.UP * 1.75, d[1])
func open_gate(v: int) -> void:
	## it is not a trap. It only looks like one from the outside
	busy = true; main.player.dismount(); main.player.control = false; await main.hud.fade(1, 1.0).finished; Game.flags["vl_%d" % v] = 1; Game.flags["vs_%d" % v] = 0; said = {}; _dress(v); main.world._t = 0; Game.quest_changed.emit(); busy = false; await begin(v, true)

# ------------------------------------------------------------------ going in
func begin(v: int, first := false) -> void:
	if busy or not quiet_ok() or main.dying or main.director.on: return
	if main.fight_hold > 0: Game.toast.emit("Not while you are fighting", "warn"); return
	busy = true; var p: Player = main.player; p.dismount(); p.control = false; if not first: await main.hud.fade(1, .7).finished
	_cool(); main.stand_down(); for u in Field.allies(): u.remove()
	on = v; slot = flag("vs_%d" % v) % 4; t = 0.0; sus = 0.0; task = {}; ear = {}; carry = ""; main.life.evt = 1e9; main.patrol = 1e9; var c := mid(v); main.world.cleanse(c.x, c.z, EDGE + 14.0); for k in ["rain", "snow", "ash", "bolt"]: Atmos.I.now[k] = 0.0
	Atmos.I.now["gust"] = .5; if not set_.has(v): _dress(v)
	_map(v); _hood(true); _cast(); benches(); var g := gate(v); p.global_position = g; p.vel_now = Vector3.ZERO; p.yaw = atan2(g.x - c.x, g.z - c.z); p.facing = p.yaw + PI; p.pitch = -.1; main.region = main.world.region_at(g.x, g.z); _air(0.0, true); main.atmos.update(g, 1, true); Sfx.play_music(P(v).mus, 2.0); for a in ["night", "field", "forest", "wind", "city", "dead"]: Sfx.ambience(a, a == "field")
	if ui == null or not is_instance_valid(ui): ui = Hooded.new(); main.hud.play.add_child(ui)
	ui.visible = true; ui.steps = []; ui.ear = -1.0; Game.changed.emit()
	if first: await main.director.homecoming(v); _air(0.0, true); main.atmos.update(p.global_position, 1, true)
	else: main.hud.fade(0, 1.0)
	busy = false; p.control = true; main.hud.banner(P(v).n, P(v).sub, "", 3.2); Game.save_game()
	if not Game.has("vil_met"): Game.put("vil_met"); main.director.voice("vm2"); main.hud.hint("Walk. Do not run near them, and keep away from the watch and the dog.\nE to talk. Stand still near two people who are talking, and you will hear it.\nFind out what somebody wants. Then tell them that it is out by the last lamp.", 17)
	elif dread(v) >= 2 and not Game.has("vil_dread"): Game.put("vil_dread"); main.director.voice("vm7")
func _hood(up: bool) -> void:
	var p: Player = main.player
	if up: cloak = Puppet.new(); p.add_child(cloak); cloak.setup("stranger"); cloak.param("rim", Color(1, .85, .6, .08)); cloak.play("idle", .8, 0)
	elif is_instance_valid(cloak): cloak.queue_free()
	if not up: cloak = null
	p.puppet.visible = not up; p.glow.visible = not up
	if not up: p.dress()
func _map(v: int) -> void:
	## where there is room to walk
	grid = AStarGrid2D.new(); grid.region = Rect2i(0, 0, N, N); grid.cell_size = Vector2.ONE; grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; grid.update(); var c := mid(v); org = Vector2(c.x - N * .5, c.z - N * .5); var W: World = main.world
	for i in N: for j in N:
		var q := org + Vector2(i + .5, j + .5); if W.push(q, .4).distance_squared_to(q) > .0009 or W.h(q.x, q.y) < 1.0 or W.grad(q.x, q.y).length() > .95: grid.set_point_solid(Vector2i(i, j))
	var got := {}; var Q := [_cell(gate(v))]; got[Q[0]] = 1  # and only what can be walked to from the road
	while not Q.is_empty():
		var q: Vector2i = Q.pop_back(); for u in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]: var z: Vector2i = q + u; if grid.is_in_boundsv(z) and not got.has(z) and not grid.is_point_solid(z): got[z] = 1; Q.append(z)
	for i in N: for j in N: if not got.has(Vector2i(i, j)): grid.set_point_solid(Vector2i(i, j))
func _cell(p: Vector3) -> Vector2i:
	var c := Vector2i(clampi(int(p.x - org.x), 0, N - 1), clampi(int(p.z - org.y), 0, N - 1)); if not grid.is_point_solid(c): return c
	for r in range(1, 9): for i in range(-r, r + 1): for j in range(-r, r + 1):
		if maxi(absi(i), absi(j)) != r: continue
		var q := c + Vector2i(i, j); if q.x >= 0 and q.y >= 0 and q.x < N and q.y < N and not grid.is_point_solid(q): return q
	return c
func way(a: Vector3, b: Vector3) -> Array:
	var L := grid.get_id_path(_cell(a), _cell(b)); var o := []
	for i in L.size(): if i == 0 or i == L.size() - 1 or L[i] - L[i - 1] != L[i + 1] - L[i]: o.append(main.world.at(org.x + L[i].x + .5, org.y + L[i].y + .5))
	if o.size() > 1: o.pop_front()
	o.append(b); return o

# ------------------------------------------------------------------ everybody, and what they are doing
func _use(v: int, n: String, seat: int) -> Array:
	if not set_[v].has(n): return [mid(v), 0.0]
	var q: Array = set_[v][n]; var T: Transform3D = q[0]; var U: Array = Census.USE.get(q[1], [[0, 1.2, 180]]); var s: Array = U[seat % U.size()]; var p := T * Vector3(s[0], 0, s[1]); return [main.world.ground(p), T.basis.get_euler().y + deg_to_rad(s[2])]
func _spot(v: int, q: Array) -> Dictionary:
	var a: Array; var i := 2
	if q[0] == "@": a = [at(v, q[1], q[2]), deg_to_rad(q[3])]; i = 4; var s: Vector2 = main.world.settle(Vector2(a[0].x, a[0].z), .45); a[0] = main.world.at(s.x, s.y)
	else: a = _use(v, q[0], int(q[1]))
	return {"p": a[0], "yaw": a[1], "clip": q[i], "R": q[i + 1] if q.size() > i + 1 else "", "L": q[i + 2] if q.size() > i + 2 else "", "home": false}
func _heard() -> Dictionary:
	if on < 0: return {}
	for h in Census.HEARD: if h.v == on and h.s == slot and not Game.has("vh_" + h.k) and (h.who as Array).all(func(k): return st(k) == 0 and folk.has(k)): return h
	return {}
func goal(id: String) -> Dictionary:
	var q: Dictionary = Census.FOLK[id]; var v: int = q.v; var h := _heard()
	if not h.is_empty() and id in h.who: var i: int = (h.who as Array).find(id); var a := at(v, h.at[0], h.at[1]); var s: Vector2 = main.world.settle(Vector2(a.x, a.z), .9); a = main.world.at(s.x, s.y); var side := Vector3(.72, 0, .2) * (1.0 if i == 0 else -1.0); return {"p": main.world.ground(a + side), "yaw": atan2(-side.x, -side.z), "clip": ["talk1", "talk2"][i], "R": "", "L": "", "home": false}
	if slot == 3:
		if st(id) == 1: var k := ids(v).filter(func(x): return st(x) == 1).find(id); var g := gate(v); var c := mid(v); var f := Vector3(c.x - g.x, 0, c.z - g.z).normalized(); var s: Vector2 = main.world.settle(Vector2(g.x + f.x * (4.0 + k * 1.6) + f.z * (k % 2) * 1.4, g.z + f.z * (4.0 + k * 1.6) - f.x * (k % 2) * 1.4), .5); return {"p": main.world.at(s.x, s.y), "yaw": atan2(-f.x, -f.z), "clip": "lantern", "R": "lantern", "L": "", "home": false}
		if q.has("night"): return {"p": at(v, q.night[0], q.night[1]), "yaw": deg_to_rad(q.night[2]), "clip": "lantern", "R": "lantern", "L": "", "home": false}
		var d := door(v, id); return {"p": d[0], "yaw": d[1] + PI, "clip": "idle", "R": "", "L": "", "home": true}
	if slot == 2 and cheer(v) >= 2:
		var L := left(v); var i := L.find(id); var f: Vector3 = (set_[v].get("fire", set_[v].get("pot", [Transform3D(Basis.IDENTITY, mid(v)), ""]))[0] as Transform3D).origin; var a := i * TAU / maxi(L.size(), 1) + .4; var p := f + Vector3(sin(a), 0, cos(a)) * 2.5; return {"p": main.world.ground(p), "yaw": a + PI, "clip": "pray" if i % 3 != 1 else "idle", "R": "", "L": "", "home": false}
	return _spot(v, q.day[slot])
func _tint(a: Puppet, q: Dictionary) -> void: a.param("rim", Color(1, .86, .62, .09)); a.param("dye", q.get("dye", Color(1, 1, 1)))
func _cast() -> void:
	folk = {}; kids = {}; herd = []; watch = []
	for id in ids(on):
		if st(id) in [2, 3] or st(id) == 4 and Census.FOLK[id].get("last", false): continue
		var q: Dictionary = Census.FOLK[id]; var a := Puppet.new(); main.add_child(a); a.setup(q.m); _tint(a, q); folk[id] = {"id": id, "a": a, "path": [], "goal": {}, "st": "at", "R": "", "L": ""}; var f: Dictionary = folk[id]
		f["thing"] = main.thing(a.global_position, 2.4, func(): return label(id), func(): talk(id), func(): return can(id)); _there(f, goal(id))
	for id in Census.KIDS:
		var q: Dictionary = Census.KIDS[id]; if q.v != on or slot == 3: continue
		_kid(id)
	for q in Census.BEASTS[on]:
		for i in q[1]: var c := at(on, q[2] + randf_range(-3, 3), q[3] + randf_range(-3, 3)); var s: Vector2 = main.world.settle(Vector2(c.x, c.z), .4); var b := Beast.add(main, q[0], main.world.at(s.x, s.y), q[4]); herd.append(b)
	var S := herd.filter(func(b): return b.kind == "sheep"); for b in S: b.flock = S
	var n: int = ([1, 2, 3, 4] if on != 2 else [0, 1, 2, 3])[dread(on)]; if on == 3: n += 1
	if main.brew.in_well(on) != "sleep": for i in n: _guard(i)
	_all()
func _kid(id: String) -> void:
	var q: Dictionary = Census.KIDS[id]; var a := Puppet.new(); main.add_child(a); a.setup(q.m); _tint(a, q); kids[id] = {"id": id, "a": a, "path": [], "goal": {}, "st": "at", "R": "", "L": ""}; var f: Dictionary = kids[id]
	f["thing"] = main.thing(a.global_position, 2.2, func(): return ("Tell %s that it is done" if _due(id) else "Speak to %s") % q.n, func(): talk_kid(id), func(): return not busy and ball.is_empty() and a.visible and f.st != "follow"); _there(f, _spot(on, q.day[mini(slot, 2)]))
func _guard(i: int) -> void:
	var a := Puppet.new(); main.add_child(a); a.setup(["guard", "guard_b", "guard_c", "guard_d"][i % 4], "lantern" if slot >= 2 else "sword"); a.param("livery", Data.LIVERY[P(on).land]); a.param("rim", Color(1, .86, .62, .09)); var L := Label3D.new(); L.font = UI.font("Cinzel", 700); L.font_size = 90; L.outline_size = 16; L.pixel_size = .005; L.billboard = BaseMaterial3D.BILLBOARD_ENABLED; L.no_depth_test = true; a.add_child(L); L.position.y = 2.3
	var c: Vector2 = main.world.settle(Vector2(mid(on).x + cos(i * 2.2) * 15.0, mid(on).z + sin(i * 2.2) * 15.0), .5); a.global_position = main.world.at(c.x, c.y); a.play("idle_guard", .9, 0); watch.append({"a": a, "path": [], "aw": 0.0, "rest": i * 1.5, "l": L, "sees": false, "w": "lantern" if slot >= 2 else "sword"})
func _hands(f: Dictionary, R: String, L: String) -> void:
	if f.R != R: f.a.hold(R, "R"); f.R = R
	if f.L != L: f.a.hold(L, "L"); f.L = L
func _there(f: Dictionary, g: Dictionary) -> void:
	## there, without the walking
	f.goal = g; f.path = []; f.st = "at"; f.a.global_position = g.p; f.a.rotation.y = g.yaw; f.a.visible = not g.home; _hands(f, g.R, g.L); f.a.play(g.clip, randf_range(.9, 1.05), 0); f.a.anim.advance(randf() * 1.4)
func _send(f: Dictionary, g: Dictionary) -> void:
	if f.a.global_position.distance_to(g.p) < .4 and not g.home: _there(f, g); return
	f.goal = g; f.path = way(f.a.global_position, g.p); f.st = "go"; f.a.visible = true; _hands(f, "lantern" if slot == 3 else "", "")
func _step(f: Dictionary, dt: float) -> void:
	var a: Puppet = f.a; if f.st != "go": return
	if f.path.is_empty():
		f.st = "at"; var g: Dictionary = f.goal; a.global_position = g.p; a.visible = not g.home; _hands(f, g.R, g.L); a.play(g.clip, randf_range(.9, 1.05), .35); a.rotation.y = g.yaw; return
	var to: Vector3 = f.path[0]; var v := to - a.global_position; v.y = 0; var L := v.length(); var sp: float = f.get("sp", 1.42)
	if L < .12: f.path.pop_front(); return
	a.global_position = main.world.ground(a.global_position + v / L * minf(sp * dt, L)); a.rotation.y = lerp_angle(a.rotation.y, atan2(v.x, v.z), 1.0 - exp(-dt * 7.0)); a.play("walk", sp / 1.27, .25)
func _lamps() -> void: for g in glows: if is_instance_valid(g[0]): g[0].light_energy = g[0].get_meta("e") * (1.0 if slot >= 2 else (.45 if g[1] else 0.0))
func _all() -> void:
	for id in folk: _there(folk[id], goal(id))
	for id in kids: kids[id].a.visible = slot < 3; if slot < 3: _there(kids[id], _spot(on, Census.KIDS[id].day[slot]))
	_lamps()
func _next(how := "") -> void:
	## the bell goes, and everybody puts down whatever it was
	t = 0.0; ear = {}
	if slot == 3 or how != "":
		busy = true; main.player.control = false; await main.hud.fade(1, .7).finished; if on < 0: return
		if slot == 3: _dawn()
		else: slot += 1
		_all(); _arms()
		sus = 0.0; _air(0.0, true); main.atmos.update(main.player.global_position, 1, true); main.hud.fade(0, .9); main.player.control = true; busy = false
	else:
		slot += 1
		for id in folk: _send(folk[id], goal(id))
		for id in kids:
			if kids[id].st == "follow": continue
			if slot < 3: _send(kids[id], _spot(on, Census.KIDS[id].day[slot]))
			else: var g := _spot(on, Census.KIDS[id].day[2]); g.p = at(on, Census.DOORS[on][1][0], Census.DOORS[on][1][1]); g.home = true; _send(kids[id], g)
		_arms(); _lamps()
	Game.flags["vs_%d" % on] = slot; main.hud.toast(Census.HOURS[slot], "quest"); Sfx.ui("bell", -20, 1.3); _tune(); if slot == 3 and folk.keys().any(func(k): return st(k) == 1): main.hud.hint("Somebody is putting their boots on. They will be out by the last lamp.", 8)
func _arms() -> void:
	for g in watch: if g.w != ("lantern" if slot >= 2 else "sword"): g.w = "lantern" if slot >= 2 else "sword"; g.a.hold(g.w, "R")
func _dawn() -> void:
	slot = 0; Game.flags["vs_%d" % on] = 0; Game.flags["vday_%d" % on] = day(on) + 1; var L := folk.keys().filter(func(k): return st(k) == 1); for k in L: Game.flags["vp_" + k] = 0
	if not L.is_empty(): Game.toast.emit("%s waited until the lamp went out, and went home" % " and ".join(L.map(func(k): return Census.FOLK[k].n)), "warn")
	if not task.is_empty(): _drop()
	Game.save_game()
func _tune() -> void: Sfx.play_music("sad" if slot == 3 or dread(on) >= 2 and slot == 2 else P(on).mus, 3.0)
func benches() -> void:
	var W: Array = [[3.0, 6.7], [0.0, 13.7], [.6, 6.2], [-1.0, 8.3]][on]; var wp := at(on, W[0], W[1]); var ws: Vector2 = main.world.settle(Vector2(wp.x, wp.z), .5); wp = main.world.at(ws.x, ws.y); var wv := on
	bits_.append(main.thing(wp, 2.0, func(): return "Pour a little of it into the %s   (%s)" % [["well", "well", "pot", "fountain"][wv], main.brew.name_(main.brew.ready_())], func(): main.brew.well(wv), func(): return on == wv and not busy and ball.is_empty() and task.is_empty() and main.brew.well_ok() and main.brew.in_well(wv) == "", Color(.6, 1, .6)))
	for n in set_[on]:
		if set_[on][n][1] != "vl_bench": continue
		var b := _use(on, n, 1); bits_.append(main.thing(b[0], 1.7, func(): return "Sit down, and wait for %s" % ["the afternoon", "the evening", "the night", "the morning"][slot], func(): sit(b), func(): return on >= 0 and not busy and ball.is_empty() and task.is_empty() and not folk.values().any(func(f): return f.a.visible and f.a.global_position.distance_to(b[0]) < .5)))
func sit(b: Array) -> void:
	## there is nothing the matter with sitting down
	if busy or not task.is_empty(): Game.toast.emit("You have said that you would do something", "warn"); return
	var p: Player = main.player; p.global_position = b[0]; p.facing = b[1]; if is_instance_valid(cloak): cloak.play("sit", 1.0, .3)
	_next("sat")
func _air(_dt: float, snap := false) -> void:
	var A: Dictionary = Census.SKY[slot]; var B: Dictionary = Census.SKY[(slot + 1) % 4]; var k := 0.0 if snap or slot == 3 else smoothstep(SLOT - 26.0, SLOT, t) * .6; var o := {}; for q in A: o[q] = lerp(A[q], B[q], k) if k > 0 and q != "az" else A[q]
	if on == 2: o["ae"] = o.ae * 1.5; o["e"] = o.e * 1.3; o["fd"] = o.fd * 1.25
	if dread(on) >= 2: o["cov"] = .85; o["e"] = o.e * .62; o["hor"] = (o.hor as Color).lerp(Color(.5, .52, .56), .5); o["fd"] = o.fd * 1.7
	o["v"] = .12; main.atmos.override = Atmos.profile(P(on).land, o)

# ------------------------------------------------------------------ every moment of it
func update(dt: float) -> void:
	if on < 0: return
	main.life.evt = 1e9; main.patrol = 1e9; var p: Player = main.player; var pp := p.global_position; refuse_t -= dt; _air(dt)
	if is_instance_valid(cloak):
		cloak.rotation.y = p.facing; var s := p.speed_now
		if not ball.is_empty(): pass
		elif s < .35:
			if cloak.current != "sit" or s > .05: cloak.play("idle", .8, .25)
		else: cloak.play("run" if s > 3.0 else "walk", clampf(s / (3.4 if s > 3.0 else 1.27), .6, 1.7), .2)
	for id in folk: var f: Dictionary = folk[id]; _step(f, dt); f.thing.pos = f.a.global_position; if f.st == "at" and f.goal.clip in ["idle", "idle_guard", "idle_staff", "lantern"] and f.a.global_position.distance_to(pp) < 3.4: _turn(f.a, pp, dt)
	for id in kids:
		if kids[id].st == "follow": _follow(kids[id], dt)
		else: _step(kids[id], dt)
	for id in kids: var f: Dictionary = kids[id]; f.thing.pos = f.a.global_position; if f.st == "at" and f.goal.get("clip", "") == "idle" and f.a.global_position.distance_to(pp) < 5.0: _turn(f.a, pp, dt)
	for b in herd: if is_instance_valid(b) and b.tick(dt, pp, p.speed_now > 3.2) and b.kind == "hound": sus += 7.0 * (1.0 + .3 * dread(on)); if randf() < .3: _mutter(pp, ["Quiet, you.", "What has got into that dog?", "He is never like this."])
	if busy: return
	if not ball.is_empty(): _dancing(dt); return
	knock -= dt; if knock <= 0: knock = 1.0; for id in folk: var f: Dictionary = folk[id]; if f.st == "at" and f.goal.clip == "hammer" and f.a.global_position.distance_to(pp) < 34.0: Sfx.at("anvil" if f.R == "sledge" else "block", f.a.global_position, -13, randf_range(.95, 1.06))
	t += dt; if t >= SLOT: _next(); return
	natter -= dt; if natter <= 0: natter = randf_range(8, 17); _hail(pp)
	_guards(dt, pp); _eyes(dt, p); _listen(dt, p); if not task.is_empty(): _errand(dt, p)
	ui.hour = slot + clampf(t / SLOT, 0, .999); ui.sus = sus
	var c := mid(on); var out := Vector2(pp.x - c.x, pp.z - c.z).length(); if out > EDGE: over()
	elif out > EDGE - 5.0 and not said.has("edge"): said["edge"] = 1; Game.toast.emit("That is the last of the houses. Any further, and you are going home", "")
	elif out < EDGE - 12.0: said.erase("edge")
func _turn(a: Puppet, p: Vector3, dt: float) -> void: var v := p - a.global_position; a.rotation.y = lerp_angle(a.rotation.y, atan2(v.x, v.z), 1.0 - exp(-dt * 3.0))
func _hail(p: Vector3) -> void:
	## whatever people say to somebody who is going past
	if not ear.is_empty() or sus > 45 or Sfx.speaking(): return
	var n: Array = folk.values().filter(func(f): return f.a.visible and st(f.id) < 2 and f.a.global_position.distance_to(p) < 9.0 and not (ear.has("h") and f.id in ear.h.who)); if n.is_empty(): return
	var L: Array = [["Morning.", "You are up early.", "Mind the step.", "It is going to be a fine one.", "Cold hands, have you?"], ["Afternoon.", "Hot, for the time of year.", "Sit down, if you are stopping.", "You are not from round here."], ["Evening.", "There is room at the table.", "Are you not hungry?", "You missed the one about the goose."], ["You should be indoors.", "Who is that?", "Good night, then."]][slot]
	var G := gone(on); if not G.is_empty() and randf() < .3 + .15 * dread(on): var w: Dictionary = Census.FOLK[G.pick_random()]; L = ["Have you seen %s?" % w.n, "%s has not been home." % w.n, "It is not like %s, to go off." % w.n, "You did not pass %s, on the road?" % w.n]
	elif dread(on) >= 2: L = ["Keep to the middle of the road.", "Is it still light?", "Do not go out by the lamp.", "We are going to my sister's, on Thursday."]
	var f: Dictionary = n.pick_random(); main.hud.shout(f.a, L.pick_random()); if dread(on) < 2 and f.st == "at" and f.goal.clip == "idle" and f.R == "": var w := f.a.play("wave", 1.0, .2, true) as float; get_tree().create_timer(w, false).timeout.connect(func(): if is_instance_valid(f.a) and f.st == "at" and f.a.current == "wave": f.a.play(f.goal.clip, 1.0, .3))
func _mutter(p: Vector3, L: Array) -> void: var n: Array = (folk.values() + kids.values()).filter(func(f): return f.a.visible and f.a.global_position.distance_to(p) < 12.0); if not n.is_empty(): main.hud.shout(n.pick_random().a, L.pick_random())
func _guards(dt: float, pp: Vector3) -> void:
	for g in watch:
		var a: Puppet = g.a; var v := pp - a.global_position; v.y = 0; var d := v.length(); var lit := 9.5 if slot < 3 else 7.0; g.sees = d < lit and (d < 1.4 or absf(angle_difference(a.rotation.y, atan2(v.x, v.z))) < .75) and main.world.clear(a.global_position + Vector3(0, 1.5, 0), pp + Vector3(0, 1.3, 0), .5); g.aw = clampf(g.aw + (dt * .8 if g.sees else -dt * .5), 0, 1); g.l.text = "" if g.aw < .12 else ("?" if sus < 60 else "!"); g.l.modulate = Color(1, .95, .8).lerp(Color(1, .25, .12), clampf(sus / 90.0, 0, 1))
		if g.sees and sus > 30: _turn(a, pp, dt); a.play("lantern" if slot >= 2 else "idle_guard", .9, .3); g.rest = 1.0; continue
		if g.path.is_empty():
			g.rest -= dt; a.play("lantern" if slot >= 2 else "idle_guard", .85, .3); if g.rest <= 0: g.rest = randf_range(2.5, 6.0); var c := mid(on); var q: Vector2 = main.world.settle(Vector2(c.x + randf_range(-24, 24), c.z + randf_range(-20, 20)), .6); g.path = way(a.global_position, main.world.at(q.x, q.y))
			continue
		var w: Vector3 = g.path[0] - a.global_position; w.y = 0; var L := w.length(); if L < .15: g.path.pop_front(); continue
		a.global_position = main.world.ground(a.global_position + w / L * minf(1.35 * dt, L)); a.rotation.y = lerp_angle(a.rotation.y, atan2(w.x, w.z), 1.0 - exp(-dt * 6.0)); a.play("walk", 1.06, .25)
func _eyes(dt: float, p: Player) -> void:
	## nobody minds a stranger. They mind one who is in a hurry
	var pp := p.global_position; var quick := p.speed_now > 3.2; var r := 0.0; var near := false; var pal := false
	for id in folk:
		if not folk[id].a.visible: continue
		var d: float = folk[id].a.global_position.distance_to(pp); near = near or d < 9.0; pal = pal or d < 3.8 and (known(id) >= 2 or st(id) == 4)
	for g in watch: if g.sees: var d: float = g.a.global_position.distance_to(pp); r += (17.0 if quick else 6.0) * clampf(1.25 - d / 10.0, .2, 1.0) * (.2 if pal and not quick else 1.0) * (.35 if p.speed_now < .3 else 1.0)
	if quick and near: r += 8.0
	r *= (1.0 + .35 * dread(on)) * pow(.84, spared(on)) * {"mend": .5, "shade": .3}.get(main.brew.in_well(on), 1.0); var was := sus; sus = clampf(sus + r * dt if r > .05 else sus - 5.5 * dt, 0, 100)
	if was < 35 and sus >= 35 and not said.has("s35"): said["s35"] = 1; main.hud.hint("They are beginning to look at you. Walk, or stand beside somebody who knows you.", 7)
	if was < 70 and sus >= 70: _mutter(pp, ["Who is that?", "Do you know him?", "He has not got any shoes on.", "Has anybody seen his face?", "He came the same week that they started going."]); Sfx.ui("deny", -14)
	if sus >= 100: found_out()

# ------------------------------------------------------------------ listening
func _listen(dt: float, p: Player) -> void:
	if ear.is_empty():
		var h := _heard(); ui.ear = -1.0; if h.is_empty(): return
		if not (h.who as Array).all(func(k): return folk[k].st == "at"): return
		var c := at(on, h.at[0], h.at[1]); var d := Vector2(p.global_position.x - c.x, p.global_position.z - c.z).length()
		if d > 9.0 or sus > 60 or p.speed_now > .6: said["ear"] = 0.0; return
		if d < 1.7: if not said.has("close"): said["close"] = 1; Game.toast.emit("They stop, and smile, and wait for you to go past", "")
		if d < 1.7: return
		said["ear"] = float(said.get("ear", 0.0)) + dt; ui.ear = said.ear / 1.2; if said.ear > 1.2: ear = {"h": h, "i": -1, "t": 0.0, "c": c}
		return
	ear.t -= dt; var h: Dictionary = ear.h; ui.ear = clampf((float(ear.i) + 1.0) / h.n, 0, 1)
	if Vector2(p.global_position.x - ear.c.x, p.global_position.z - ear.c.z).length() > 11.0: ear = {}; said["ear"] = 0.0; main.director.hush_(); Game.toast.emit("You did not hear the end of it", ""); return
	if ear.t > 0: return
	ear.i += 1
	if ear.i >= int(h.n): Game.put("vh_" + h.k); for q in h.learn: learn(q[0], q[1])
	if ear.i >= int(h.n): ear = {}; ui.ear = -1.0; return
	var id: String = h.k + "abc"[ear.i]; var l: Dictionary = Sfx.lines.get(id, {"who": "", "text": ""}); var L := Sfx.say(id); if L <= 0: L = 2.0
	main.hud.subtitle(l.who, l.text, L + .5); ear.t = L + .45 if not main.director.fast else .05; for k in h.who: folk[k].a.play("talk1" if Census.FOLK[k].n == l.who else "idle", .95, .3)

# ------------------------------------------------------------------ talking
func _who(id: String) -> Dictionary: return folk.get(id, kids.get(id, {}))
func _due(id: String) -> bool: return task.has("back") and task.F.who == id
func _gets(id: String) -> bool: return not task.is_empty() and task.F.t == "touch" and id in task.get("todo", [])
func can(id: String) -> bool:
	if busy or not ball.is_empty() or not folk.has(id) or not folk[id].a.visible: return false
	return st(id) != 1 or slot != 3 or folk[id].st == "at"
func label(id: String) -> String:
	var q: Dictionary = Census.FOLK[id]; var n: String = q.n if Game.has("vm_" + id) else q.what
	if st(id) == 1 and slot == 3: return "Walk on a little way with %s" % n
	if _due(id): return "Tell %s that it is done" % n
	if _gets(id): return "Give it to %s" % n
	if q.get("last", false) and left(on).size() == 1: return "Sit down with %s" % n
	return "Speak to %s" % n
func pick(q: String, O: Array) -> int:
	if main.director.fast: return clampi(int(plan.pop_front()) if not plan.is_empty() else O.size() - 1, 0, O.size() - 1)
	return await main.director.answer(q, O)
func _face(f: Dictionary) -> Dictionary: busy = true; ear = {}; return await main.director.stop_and_talk(f.a, f.goal.get("clip", "idle") in ["sit", "sup", "sew"])
func _part(f: Dictionary) -> void:
	await main.director.close(false); if on >= 0: _air(0.0); if f.has("a") and is_instance_valid(f.a) and f.st == "at" and not f.goal.is_empty(): f.a.play(f.goal.clip, 1.0, .4); f.a.rotation.y = f.goal.yaw
	busy = false; main.player.use_cd = .6
func grief(id: String) -> bool:
	## whoever it was that they had, they have not got any longer
	return Census.TIES.any(func(q): return q[2] != "friend" and id in [q[0], q[1]] and st(q[1] if q[0] == id else q[0]) in [2, 3])
func talk(id: String) -> void:
	if busy or on < 0: return
	if st(id) == 1 and slot == 3: await walk_out(id); return
	var D: Director = main.director; var q: Dictionary = Census.FOLK[id]; var f: Dictionary = folk[id]; var S := await _face(f); var last: bool = q.get("last", false); var L := "v" + id
	if last and left(on).size() == 1: await _last(id, S, f); return
	if _due(id): await D.tell(task.F.end); _paid(); await _part(f); return
	if _gets(id): await _give(id, S); await _part(f); return
	if not Game.has("vm_" + id): Game.put("vm_" + id); await D.said(S, L + "a"); learn(id, 0)
	if main.brew.in_well(on) == "truth" and known(id) < 3 and not last: var k := 2 if not knows(id, 2) else 1; await D.tell("%s looks surprised, and tells you." % q.n); learn(id, k)
	elif grief(id) and not Game.has("vg_" + id) and Sfx.lines.has(L + "g"): Game.put("vg_" + id); await D.said(S, L + "g")
	elif st(id) == 4: await D.tell("%s nods to you, and says to whoever is passing that you are a cousin." % q.n)
	var after := ""
	while true:
		var O := []; var A := []
		if not Game.has("vb_" + id): O.append("Ask about %s" % ("somebody else" if not Game.has("vm_" + q.about) else Census.FOLK[q.about].n)); A.append("b")
		for k in Census.FAVOUR: if Census.FAVOUR[k].who == id and not Game.has("vq_" + k) and task.is_empty() and slot < 3: O.append(Census.FAVOUR[k].yes); A.append("f" + k)
		if q.has("bones") and slot in [1, 2] and not knows(id, 2): O.append("Play at bones"); A.append("n")
		if q.has("dance") and slot == 2 and cheer(on) < 2 and not knows(id, 2): O.append("Ask for a dance"); A.append("d")
		if not last and st(id) == 0 and known(id) > 0 and slot < 3 and flag("vx_" + id) != day(on) + 1: O.append("Tell %s something" % q.n); A.append("t")
		O.append(Census.HELLO[slot]); A.append(""); var c := await pick("%s\n%s" % [q.n, "You know %d of 3 things worth knowing" % known(id)], O); var a: String = A[c]
		if a == "b": Game.put("vb_" + id); await D.said(S, L + "b"); learn(q.about, 1); continue
		if a.begins_with("f"): await D.tell(Census.FAVOUR[a.substr(1)].ask); after = a; break
		if a == "t": if await _tell(id): break
		if a == "t": continue
		after = a; break
	await _part(f); Game.save_game()
	if after.begins_with("f"): start(after.substr(1))
	elif after == "n": main.menu.bones(id)
	elif after == "d": dance(id)
func _tell(id: String) -> bool:
	## the three things that you could say, and only one of them is enough
	var q: Dictionary = Census.FOLK[id]; var o := [0, 1, 2]; o.shuffle(); if main.director.fast: o = [0, 1, 2]
	var c := await pick("What do you tell %s?" % q.n, o.map(func(i): return q.say[i]) + ["Nothing, yet"]); if c == 3: return false
	if o[c] == int(q.yes): Game.flags["vp_" + id] = 1; Game.toast.emit("%s will be by the last lamp tonight" % q.n, "quest"); Sfx.ui("quest", -8); await main.director.tell("%s looks up the road, and then at the sky. \"After dark, then,\" it is. \"By the last lamp.\"" % q.n); return true
	Game.flags["vx_" + id] = day(on) + 1; sus = minf(sus + 24.0, 96.0); await main.director.tell(q.no); return true
func talk_kid(id: String) -> void:
	if busy or on < 0: return
	var D: Director = main.director; var q: Dictionary = Census.KIDS[id]; var f: Dictionary = kids[id]; var S := await _face(f); var after := ""
	if _due(id): await D.said(S, "vk1"); await D.tell(task.F.end); _paid(); await _part(f); return
	var L: Array = q.say.filter(func(k): return not Game.has("vs" + k) and k != "vk1" and (k != "vk4" or knows("h5", 2))); var k: String = L[0] if not L.is_empty() else q.say[0]; Game.put("vs" + k); await D.said(S, k)
	for w in Census.FAVOUR: if Census.FAVOUR[w].who == id and not Game.has("vq_" + w) and task.is_empty() and slot < 3: await D.tell(Census.FAVOUR[w].ask); var c := await pick(q.n, [Census.FAVOUR[w].yes, "\"Not just now.\""]); if c == 0: after = w
	await _part(f); if after != "": start(after)

# ------------------------------------------------------------------ by the last lamp
func walk_out(id: String) -> void:
	var D: Director = main.director; var q: Dictionary = Census.FOLK[id]; var f: Dictionary = folk[id]; f.goal.clip = "idle"; _hands(f, "lantern", ""); var S := await _face(f); await D.said(S, "v%sc" % id); var c := await pick(q.n, ["Rise.", "Go home. It is late."])
	if c == 0:
		await _rise(S, f, "v%sd" % id); await _part({}); _taken(id); return
	await D.tell("%s looks at you for some time. Then %s goes back up the road, and does not run." % [q.n, "the lantern"]); await _part(f); _spared(id)
	if on >= 0: _send(f, {"p": door(on, id)[0], "yaw": 0.0, "clip": "idle", "R": "", "L": "", "home": true})
func _rise(S: Dictionary, f: Dictionary, line: String) -> void:
	var D: Director = main.director; var a: Puppet = S.a; var p := a.global_position; f.st = "gone"; _hands(f, "", ""); D.wide(S); Sfx.at("soul_in", p, 0); Fx.soul(p + Vector3.UP * 1.2, 40); a.play("death_front", .9, .2, true); await D.wait(1.9); a.fade("undeath", 0.0, 1.0, 1.1); a.param("rim", Fx.rim(.17)); a.param("soul", Fx.SOUL); Fx.rise(p); Sfx.at("raise", p, -3); a.play("rise_prone", 1.15, .1, true); await D.wait(2.5); a.play("idle_guard", .8, .4); await D.said(S, line); await D.wait(.4)
func entry(id: String) -> Dictionary: var q: Dictionary = Census.FOLK[id]; var e := {"kind": "neighbour", "src": "woman" if q.m in Data.WOMEN else "peasant2", "body": q.m, "vary": 0.0, "name": q.n, "epi": q.epi, "lv": 0, "kills": 0, "seen": [0, 2, 5, 9][known(id)], "id": Game.next_id, "vid": id}; Game.next_id += 1; return e
func _off(id: String) -> void:
	if not folk.has(id): return
	var f: Dictionary = folk[id]; main.things.erase(f.thing); if is_instance_valid(f.a): f.a.queue_free()
	folk.erase(id)
func _taken(id: String) -> void:
	_off(id); Game.flags["vp_" + id] = 2; var e := entry(id); Game.raised += 1
	if Game.used() + int(Data.UNITS.neighbour.cost) <= Game.command(): Game.roster.append(e); Game.toast.emit("%s, who %s" % [e.name, e.epi], "soul")
	else: main.town.beds().append(e); Game.toast.emit("%s has gone on ahead, to a bed in the Paupers' Field" % e.name, "soul")
	Game.gain(50 + 24 * Game.level + 30 * known(id)); Game.souls += 25 + 6 * Game.level; if not Game.has("vil_took"): Game.put("vil_took"); main.director.voice("vm3")
	_count(id); Game.changed.emit(); Game.save_game()
func _spared(id: String) -> void:
	Game.flags["vp_" + id] = 4; Game.gain(50 + 24 * Game.level); Game.toast.emit("%s will not say anything to anybody.   People trouble you less here" % Census.FOLK[id].n, "quest"); if not Game.has("vil_let"): Game.put("vil_let"); main.director.voice("vm4")
	if mercy() == 5: Game.points += 1; Game.toast.emit("Five of them have seen you, and gone home.   +1 skill point", "soul")
	_count(id); Game.save_game()
func _count(id: String) -> void:
	## one fewer, whichever way you look at it
	var v: int = Census.FOLK[id].v; if left(v).size() == 1 and on == v: var k: String = left(v)[0]; get_tree().create_timer(4.0, false).timeout.connect(func(): if on == v: main.hud.hint("%s is the only one left. There is no hurry." % Census.FOLK[k].n, 9))
	if left(v).is_empty(): _ended(v)
func _last(id: String, S: Dictionary, f: Dictionary) -> void:
	## there is always somebody who knew all along
	var D: Director = main.director; Sfx.play_music("sad", 1.5); for k in "123": await D.said(S, "v%sz%s" % [id, k])
	learn(id, 1); learn(id, 2); var c := await pick(Census.FOLK[id].n, Census.LAST[id])
	if c == 0:
		await D.said(S, "v%sy1" % id); if id == "h7": Sfx.ui("bell", 2)
		if id == "s7": _dark()
		await D.wait(.8); await _rise(S, f, "v%sy2" % id); await _part({}); _taken(id)
	else: await D.said(S, "v%sn1" % id); await D.said(S, "v%sn2" % id); await _part(f); _spared(id)
func _dark() -> void: for g in glows: if is_instance_valid(g[0]): create_tween().tween_property(g[0], "light_energy", 0.0, 1.5)
func _ended(v: int) -> void:
	var soft := not Game.has("vrang_%d" % v); Game.flags["vl_%d" % v] = 2; Game.give(P(v).gift); Game.gain(int(Data.need(Game.level) * .3)); Sfx.ui("quest")
	if soft: Game.put("cmd_bonus", flag("cmd_bonus") + 1); Game.points += 1; Game.flags["vil_soft"] = flag("vil_soft") + 1; Game.toast.emit("%s, and nobody raised their voice.   +1 command, +1 skill point" % P(v).n, "soul"); get_tree().create_timer(3.0, false).timeout.connect(func(): main.director.voice("vm6"))
	else: Game.toast.emit("There is nobody left in %s" % P(v).n, "quest")
	Game.changed.emit(); Game.save_game(); if on == v: get_tree().create_timer(9.0, false).timeout.connect(func(): if on == v and not busy: over())

# ------------------------------------------------------------------ small things that somebody wants doing
func start(k: String) -> void:
	var F: Dictionary = Census.FAVOUR[k]; task = {"k": k, "F": F, "step": 0, "beasts": []}; acts = []; Sfx.ui("page", -8)
	match F.t:
		"herd":
			var pen: Vector3 = at(on, F.at[0], F.at[1]) if F.at is Array else (set_[on][F.at][0] as Transform3D) * Vector3(0, 0, 2.2); var s: Vector2 = main.world.settle(Vector2(pen.x, pen.z), .8); pen = main.world.at(s.x, s.y); task["pen"] = pen
			for i in 7 if F.at is Array else 0: var a := deg_to_rad(52.0 * i - 156.0 + 0.0); var q := pen + Vector3(sin(a), 0, cos(a)) * 2.75; _put("vl_hurdle", main.world.ground(q), a, bits)
			var N_: int = F.n; for b in herd if F.beast == "sheep" else []: if b.kind == "sheep" and task.beasts.size() < N_: task.beasts.append(b)
			while task.beasts.size() < N_: var a := randf() * TAU; var q := pen + Vector3(sin(a), 0, cos(a)) * randf_range(8, 13); var z: Vector2 = main.world.settle(Vector2(q.x, q.z), .5); var b := Beast.add(main, F.beast if task.beasts.size() % 2 == 0 or F.beast != "vl_hen" else "vl_hen2", main.world.at(z.x, z.y), 5.0); herd.append(b); task.beasts.append(b)
			for b in task.beasts: b.pen = pen; b.penned = false; b.flock = []; b.home = pen; b.reach = 6.5
		"carry": _carry(0)
		"find":
			var c := at(on, F.at[0], F.at[1]); var s: Vector2 = main.world.settle(Vector2(c.x, c.z), .8); var id := "robin"; if not kids.has(id): _kid(id)
			var f: Dictionary = kids[id]; f.a.visible = true; _there(f, {"p": main.world.at(s.x, s.y), "yaw": 1.0, "clip": "idle", "R": "", "L": "", "home": false}); var l := _glow(s, Color(1, .8, .5), 1.6, 7.0, 1.2); bits.append(l); acts.append(main.thing(f.a.global_position, 2.6, "Take his hand", func(): _hand(), func(): return not task.is_empty() and task.step == 0 and not busy))
		"touch":
			if F.has("who_"): task["todo"] = (F.who_ as Array).filter(func(x): return st(x) < 2); carry_(F.hold)
			else:
				task["todo"] = range(F.pts.size()); for i in F.pts.size(): var c := at(on, F.pts[i][0], F.pts[i][1]); var s: Vector2 = main.world.settle(Vector2(c.x, c.z), .8); var q: Vector3 = main.world.at(s.x, s.y); _put("fx_trap", q, i * 1.3, bits); acts.append(main.thing(q, 2.4, "Look in the trap", func(): _trap(i), func(): return not task.is_empty() and i in task.todo and not busy, Color(1, .85, .45)))
	if F.t == "touch" and task.todo.is_empty(): _done_()
func carry_(w: String) -> void: carry = w; if is_instance_valid(cloak): cloak.hold(w, "R")
func _carry(s: int) -> void:
	for q in acts: main.things.erase(q)
	acts = []; task["step"] = s; var F: Dictionary = task.F; carry_("" if s == 0 else F.hold); var where_: Variant = F.from if s == 0 else F.to; var p: Vector3 = at(on, where_[0], where_[1]) if where_ is Array else _use(on, where_, 0 if s == 0 else 5)[0] if where_ != "pies" else (set_[on].pies[0] as Transform3D) * Vector3(0, 0, 1.3)
	acts.append(main.thing(p, 2.6, ["Pick it up", "Put it down"][s] if F.hold != "bucket" else ["Fill the bucket", "Pour it in"][s], func(): _carried(s, p), func(): return not task.is_empty() and task.step == s and not task.has("back") and not busy))
func _carried(s: int, p: Vector3) -> void:
	Sfx.at("pour" if task.F.hold == "bucket" else "ui_click", p, -4)
	if s == 0: _carry(1)
	else: carry_(""); _done_()
func _hand() -> void:
	busy = true; var f: Dictionary = kids["robin"]; var S := await _face(f); await main.director.said(S, "vk5"); await _part({}); task.step = 1; f.st = "follow"; f.goal = {"clip": "idle", "yaw": 0.0}
func _follow(f: Dictionary, dt: float) -> void:
	var a: Puppet = f.a; var v: Vector3 = main.player.global_position - a.global_position; v.y = 0; var d := v.length()
	if d > 1.35: var s := v / d * minf(minf(4.4, 1.2 + (d - 1.35) * 1.6) * dt, d); a.global_position = main.world.walk(a.global_position, Vector2(s.x, s.z), .25); a.rotation.y = lerp_angle(a.rotation.y, atan2(v.x, v.z), 1.0 - exp(-dt * 8.0)); a.play("run" if d > 3.2 else "walk", 1.1, .2)
	else: a.play("idle", 1.0, .25)
	if d > 16.0: var q: Vector2 = main.world.settle(Vector2(main.player.global_position.x, main.player.global_position.z) + Vector2(1.2, 1.2), .4); a.global_position = main.world.at(q.x, q.y)
	if task.is_empty(): f.st = "at"; _there(f, _spot(on, Census.KIDS.robin.day[mini(slot, 2)]))
	elif folk.has("t1") and a.global_position.distance_to(folk.t1.a.global_position) < 5.5: f.st = "at"; f.goal = _spot(on, Census.KIDS.robin.day[mini(slot, 2)]); f.st = "go"; f.path = way(a.global_position, f.goal.p); main.director.voice("vk6"); _done_()
func _trap(i: int) -> void: task.todo.erase(i); Sfx.at("chest", main.player.global_position, -6, 1.4); main.hud.subtitle("", task.F.each[i], 6.5); if task.todo.is_empty(): _done_()
func _give(id: String, S: Dictionary) -> void:
	task.todo.erase(id); var n: String = Census.FOLK[id].n; Sfx.ui("paper", -4)
	await main.director.tell({"d3": "Rosie knows the writing. She does not open it while you are there.", "s6": "\"For me?\" says Philippa Roe. She looks to see who it could have come from. Gerald looks too." if task.k == "posy" else "She reads it twice, and asks you whether it looks like his hand. You say that it does.", "s1": "\"HE SAYS THAT IT IS RAINING!\" says Barnaby, to the whole square, and wipes his eyes.", "s2": "Corin reads it, and laughs, and then he folds it up very small. \"He always did go on,\" he says."}.get(id, "%s takes it." % n))
	if task.todo.is_empty(): carry_(""); _done_()
	elif S.is_empty(): pass
func _errand(_dt: float, p: Player) -> void:
	var F: Dictionary = task.F
	if task.has("back"): return
	if F.t == "carry" and task.step == 1 and p.speed_now > 3.1: Sfx.at("pour", p.global_position, -2, .8); Game.toast.emit("You have spilt it" if F.hold == "bucket" else "You have dropped it", "warn"); _mutter(p.global_position, ["Mind out!", "Where is the fire?"]); _carry(0)
	elif F.t == "herd": task["left"] = task.beasts.filter(func(b): return is_instance_valid(b) and not b.penned).size(); if task.left == 0: _done_()
func _done_() -> void:
	for q in acts: main.things.erase(q)
	acts = []; task["back"] = true; Sfx.ui("quest", -6); if _who(task.F.who).is_empty(): _paid()
	else: Game.toast.emit("Go back and tell %s" % (Census.FOLK[task.F.who].n if Census.FOLK.has(task.F.who) else Census.KIDS[task.F.who].n), "quest")
func _paid() -> void:
	var F: Dictionary = task.F; Game.put("vq_" + task.k); for q in F.learn: learn(q[0], q[1])
	sus = maxf(0, sus - 40.0); Game.gain(30 + 10 * Game.level); _drop(); Game.save_game()
func _drop() -> void:
	for q in acts: main.things.erase(q)
	acts = []; carry_(""); for b in task.get("beasts", []): if is_instance_valid(b): b.pen = Vector3.INF; b.penned = false
	for m in bits: if is_instance_valid(m): m.queue_free()
	bits = []; task = {}
func objective() -> String:
	if not ball.is_empty(): return "Follow the steps, in time"
	if task.is_empty():
		if left(on).size() == 1: return "%s is the last one here" % Census.FOLK[left(on)[0]].n
		var L := left(on).filter(func(k): return st(k) == 1).map(func(k): return Census.FOLK[k].n); return "Say good morning.   %d of them live here" % left(on).size() if L.is_empty() else ("By the last lamp, tonight:  " if slot < 3 else "Waiting by the last lamp:  ") + ", ".join(L)
	if task.has("back"): return "Go back and tell %s" % (Census.FOLK[task.F.who].n if Census.FOLK.has(task.F.who) else Census.KIDS[task.F.who].n)
	var g: Variant = task.F.goal; var s: String = g[task.step] if g is Array else g; return s + ("   %d left" % int(task.get("left", 0)) if task.F.t == "herd" else ("   %d left" % task.todo.size() if task.has("todo") and task.todo.size() > 1 else ""))

# ------------------------------------------------------------------ a dance
func dance(id: String) -> void:
	var f: Dictionary = folk[id]; var c: Vector3 = (set_[on].get("fire", set_[on].get("b2"))[0] as Transform3D).origin; var a := gate(on) - c; a.y = 0; var z: Vector2 = main.world.settle(Vector2(c.x + a.normalized().x * 4.2, c.z + a.normalized().z * 4.2), 1.4); var o: Vector3 = main.world.at(z.x, z.y); var K := []; var b := 2.2
	for i in 18: K.append({"t": b, "k": ["up", "down", "left", "right"].pick_random(), "got": 0}); b += .5 if i % 6 in [3, 4] else 1.0
	ball = {"id": id, "o": o, "t": 0.0, "K": K, "good": 0, "end": b + 1.0}; var p: Player = main.player; p.at_game = self; p.vel_now = Vector3.ZERO; p.dist = 6.5; ui.steps = K; ui.beat = 0.0; f.st = "dance"; f.a.hold("", "R"); f.R = ""; f.a.play("dance", 1.0, .3); cloak.play("dance", 1.0, .3); Sfx.play_music("dance", .8)
	main.hud.hint("Press W, A, S or D as each arrow reaches the ring.", 6)
func hands(dt: float) -> void:
	## the only things that you can do with your hands, while anybody is looking
	var p: Player = main.player
	if not ball.is_empty(): return
	for q in ["attack", "alt", "slot1", "slot2", "slot3", "slot4", "slot5", "recall", "dodge"]: if p.tap(q) and refuse_t <= 0: refuse_t = 3.0; Game.toast.emit("Not with your hood up.   Hold Q to throw it off", "warn"); break
	hold_q = hold_q + dt if p.key("order_attack") else 0.0
	if hold_q > .8 and not busy: hold_q = 0.0; found_out(true)
func _dancing(dt: float) -> void:
	ball.t += dt * 1.25; var p: Player = main.player; var f: Dictionary = folk[ball.id]; var a: float = ball.t * .55; var o: Vector3 = ball.o; var u := Vector3(sin(a), 0, cos(a)) * .78; p.global_position = main.world.ground(o + u); p.facing = a + PI; cloak.rotation.y = p.facing; f.a.global_position = main.world.ground(o - u); f.a.rotation.y = a; ui.beat = ball.t; ui.hour = slot + clampf(t / SLOT, 0, .999)
	var hit := ""
	for k in ["up", "down", "left", "right"]: if Input.is_action_just_pressed(k): hit = k
	if p.bot.get("dance", false): for s in ball.K: if s.got == 0 and absf(s.t - ball.t) < .06: hit = s.k
	for s in ball.K if hit != "" else []:
		if s.got > 0 or absf(s.t - ball.t) > .3: continue
		s.got = 1 if s.k == hit else 2; if s.got == 1: ball.good += 1; ui.flash = 1.0; Sfx.ui("ui_click", -10, 1.5)
		break
	for s in ball.K: if s.got == 0 and s.t < ball.t - .3: s.got = 2
	if ball.t > ball.end: _bow()
func _bow() -> void:
	var id: String = ball.id; var n: int = ball.good; var f: Dictionary = folk[id]; ball = {}; ui.steps = []; main.player.at_game = null; f.st = "at"; _there(f, goal(id)); _tune(); sus = maxf(0, sus - 30.0); var q: Dictionary = Census.FOLK[id]
	if n >= 11: Game.gain(40 + 12 * Game.level); main.hud.subtitle("", {"h5": "She does not let go straight away. \"He was going to be back for the harvest,\" she says. \"It was this harvest, the first one. I mean, it was eleven of them ago.\"", "s6": "She is not out of breath at all. \"I was the best in the city, you know,\" says Philippa Roe. \"I think that they were waiting for me to stop.\""}.get(id, ""), 9.0); learn(id, 2); Game.flags["danced"] = flag("danced") + 1
	else: Game.toast.emit("%d of 18.   You have trodden on %s twice. You could ask again" % [n, q.n], "")

# ------------------------------------------------------------------ bones: throw as often as you like, but a one takes the lot
func bones_over(id: String, won: bool) -> void:
	sus = maxf(0, sus - 25.0); Game.flags["bones_n"] = flag("bones_n") + 1
	if won: Game.flags["bones_won"] = flag("bones_won") + 1; Game.souls += 40 + 8 * Game.level; Game.gain(30 + 8 * Game.level); main.hud.subtitle("", {"d4": "\"I was asleep,\" says Dickon Rudge, to the bones. \"The last time. I only sat down.\" Then he says, \"You did not hear that. Did you?\"", "h4": "Gaffer Pym looks round the table. \"I was the cook,\" he says, so quietly that you nearly miss it. \"Leek and potato. It was very good.\"", "t4": "\"I had the wall, the night before,\" says Luke. \"I went for a walk. I just kept on walking. They were all on it, in the morning.\"", "s2": "\"I would walk a mile in the dark, in my socks,\" says Corin Ashby, \"for ten minutes with somebody who had been there.\""}.get(id, ""), 9.0); learn(id, 2)
	else: Game.toast.emit("Nobody is afraid of a man who loses at bones.   They have stopped looking at you", "quest")

# ------------------------------------------------------------------ and then it goes wrong
func found_out(chose := false) -> void:
	if on < 0 or busy: return
	var v := on; busy = true; Game.put("vrang_%d" % v); Sfx.ui("bell", 4); Sfx.ui("bell", 0, .8); var p: Player = main.player; if not ball.is_empty(): ball = {}; p.at_game = null
	var W := watch.map(func(g): return [g.a.global_position, g.a.rotation.y]); var L := {}; for id in folk: if folk[id].a.visible: L[id] = [folk[id].a.global_position, folk[id].a.rotation.y]
	var K := not kids.is_empty(); _pack(true); hot = {"v": v, "live": [], "calm": false, "t": 0.0}; for id in L: _civ(v, id, L[id][0], L[id][1], true)
	var lv := _lv(v); for q in W: var u := Field.spawn("guard", q[0], Data.HUMAN, lv); u.rotation.y = q[1]; u.awake = true; hot.live.append(u)
	for i in 3 + 2 * dread(v): var a := randf() * TAU; var c := mid(v); var s: Vector2 = main.world.settle(Vector2(c.x + sin(a) * 24.0, c.z + cos(a) * 24.0), .7); var u := Field.spawn(["guard", "archer", "guard"][i % 3] if P(v).land < 3 else ["guard", "halberdier", "archer"][i % 3], main.world.at(s.x, s.y), Data.HUMAN, lv); u.route = [p.global_position]; u.march = u.def.spd * .7; u.awake = true; hot.live.append(u)
	Field.muster(p.global_position); for u in Field.allies(): Fx.rise(u.global_position)
	Fx.sigil(p.global_position, 6, .8, 1.4); Sfx.at("raise", p.global_position, 4); busy = false; main.fight_hold = 5.0; main.hud.banner("The bell of %s" % P(v).n, "They know you" if not chose else "You take your hood down", "", 3.0); main.director.voice("vm5"); if K: get_tree().create_timer(6.5, false).timeout.connect(func(): Game.toast.emit("Somebody has got the children in, and barred the door", ""))
	Game.flags["vs_%d" % v] = 0; Game.changed.emit(); Game.save_game()
func _lv(v: int) -> int: return clampi(Game.level - 1, int(main.world.info.regions[P(v).land].lv[0]), int(main.world.info.regions[P(v).land].lv[1]) + 6)
func _civ(v: int, id: String, p: Vector3, yaw: float, scared: bool) -> void:
	var q: Dictionary = Census.FOLK[id]; var u := Field.spawn("civ", p, Data.HUMAN, _lv(v), {"name": q.n, "epi": q.epi, "body": q.m, "vary": 0.0, "vid": id}); u.rotation.y = yaw; hot.live.append(u); if scared: u.scare = 9.0; u.wander = p + (p - main.player.global_position).normalized() * 14.0
func _nearby() -> void:
	## the same people, seen by somebody who has not put his hood up
	var pp: Vector3 = main.player.global_position
	if hot.is_empty():
		if main.raid.on.is_empty() and quiet_ok(): for v in 4: if lived(v) and Vector2(mid(v).x - pp.x, mid(v).z - pp.z).length() < 86.0 and not left(v).is_empty(): _wake(v); return
		return
	hot.live = hot.live.filter(func(u): return is_instance_valid(u) and not u.dead and not u.gone and u.born == Data.HUMAN); var c := mid(hot.v); var d := Vector2(c.x - pp.x, c.z - pp.z).length()
	if hot.calm and hot.live.any(func(u): return u.awake or u.scare > 0): hot.calm = false; Game.put("vrang_%d" % hot.v); Sfx.at("bell", c + Vector3.UP * 5, 6)
	for u in hot.live.duplicate(): if u.person.has("vid") and Vector2(u.global_position.x - c.x, u.global_position.z - c.z).length() > 62.0: u.remove()
	if d > 118.0 or not main.raid.on.is_empty(): _cool()
func _wake(v: int) -> void:
	hot = {"v": v, "live": [], "calm": true}; slot = 1; if not set_.has(v): _dress(v)
	on = v; var G := {}; for id in left(v): G[id] = goal(id)
	on = -1; for id in G: var g: Dictionary = G[id]; _civ(v, id, g.p, g.yaw, false); var u: Unit = hot.live[-1]; u.job = g; if g.R != "": u.puppet.hold(g.R, "R")
	for i in 2 + dread(v): var a := i * 2.3; var s: Vector2 = main.world.settle(Vector2(mid(v).x + sin(a) * 13.0, mid(v).z + cos(a) * 13.0), .7); var u := Field.spawn("guard", main.world.at(s.x, s.y), Data.HUMAN, _lv(v)); u.rotation.y = a; hot.live.append(u)
func _cool() -> void:
	if hot.is_empty(): return
	for u in hot.live: if is_instance_valid(u) and not u.dead and not u.gone and u.born == Data.HUMAN: u.remove()
	hot = {}; main.world.restain()
func on_died(u: Unit) -> void:
	if u.born != Data.HUMAN or not u.person.has("vid"): return
	var id: String = u.person.vid; Game.flags["vp_" + id] = 3; Game.put("vrang_%d" % Census.FOLK[id].v); _count(id)
func risen(id: String, e: Dictionary) -> void:
	## raised where they fell, the usual way
	Game.flags["vp_" + id] = 2; e["vid"] = id; e["vary"] = 0.0; e["seen"] = [0, 2, 5, 9][known(id)]
func guest(v: Vector3, n: int) -> Dictionary:
	## for the nights when you come back with a torch
	for i in 4: if lived(i) and mid(i).distance_to(v) < 40.0: var L := left(i); if n < L.size(): var q: Dictionary = Census.FOLK[L[n]]; return {"name": q.n, "epi": q.epi, "body": q.m, "vary": 0.0, "vid": L[n]}
	return {}

# ------------------------------------------------------------------ going home
func over() -> void:
	if on < 0 or busy: return
	busy = true; var p: Player = main.player; p.control = false; var v := on; await main.hud.fade(1, .7).finished; Game.flags["vs_%d" % v] = slot; _pack(); var g := gate(v); var c := mid(v); var f := Vector3(g.x - c.x, 0, g.z - c.z).normalized(); var s: Vector2 = main.world.settle(Vector2(g.x + f.x * 3.0, g.z + f.z * 3.0), .8); p.global_position = main.world.at(s.x, s.y); p.vel_now = Vector3.ZERO; main.world.remove("vil%d" % v); main.world.open.erase("vil%d" % v)
	main.region = -1; main.life.evt = randf_range(60, 120); main.patrol = 40.0; Field.muster(p.global_position); main.atmos.update(p.global_position, 1, true); _redress(v); main.hud.fade(0, 1.0); p.control = true; busy = false; Game.save_game()
func _redress(v: int) -> void:
	## put away what they had out, or put it out again, with one or two things missing
	if set_.has(v): for q in get_tree().get_nodes_in_group("state"): if q is Node3D and q.has_meta("vil") and q.get_meta("vil") == v: q.queue_free()
	set_.erase(v); smoke = smoke.filter(func(e): return is_instance_valid(e) and not e.is_queued_for_deletion()); glows = glows.filter(func(g): return is_instance_valid(g[0]) and not g[0].is_queued_for_deletion()); for k in said.keys(): if (k as String).begins_with("rb"): said.erase(k)
	if lived(v): _dress(v)
func _pack(roused := false) -> void:
	for d in [folk, kids]: for id in d: if main: main.things.erase(d[id].thing)
	for d in [folk, kids]: for id in d: if is_instance_valid(d[id].a): d[id].a.queue_free()
	for b in herd: if is_instance_valid(b): b.queue_free()
	for g in watch: if is_instance_valid(g.a): g.a.queue_free()
	if main: for q in acts + bits_: main.things.erase(q)
	for m in bits: if is_instance_valid(m): m.queue_free()
	bits_ = []; folk = {}; kids = {}; herd = []; watch = []; acts = []; bits = []; task = {}; ear = {}; ball = {}; carry = ""; plan = []; if is_instance_valid(ui): ui.visible = false
	if on >= 0 and main.player: _hood(false); main.player.at_game = null
	if on >= 0: main.atmos.override = {}; main.life.evt = 90.0; main.patrol = 40.0; main.region = -1
	if on >= 0 and not roused: main.world.restain()
	on = -1

# ------------------------------------------------------------------ and afterwards, in the horde
func idle(dt: float) -> void:
	## out in the world, with your hood down
	think -= dt; if think <= 0:
		think = 1.0; _nearby(); for v in 4:
			if not open_(v): continue
			if not lamps.has(v) or not is_instance_valid(lamps[v]): _lamp(v)
			if flag("vl_%d" % v) == 0 and quiet_ok() and main.fight_hold <= 0 and gate(v).distance_to(main.player.global_position) < 120.0: main.life.tip("vil", "There is still a lamp lit on the road by %s. You could take your dead out of it, and leave the gate open, and see who comes back." % P(v).n)
	tie_t -= dt; chat_t -= dt; if tie_t > 0: return
	tie_t = 1.0; var A := {}; for u in Field.allies(): if u.entry.has("vid"): A[u.entry.vid] = u; u.tied = 1.0
	if A.size() < 2: return
	var near := []
	for q in Census.TIES:
		if not A.has(q[0]) or not A.has(q[1]): continue
		var a: Unit = A[q[0]]; var b: Unit = A[q[1]]; if a.global_position.distance_to(b.global_position) > 13.0: continue
		near.append(q); for u in [a, b]: u.tied = maxf(u.tied, 1.25 if q[2] == "feud" else 1.15); if q[2] in ["wed", "love", "kin"] and u.hp < u.mhp: u.heal(u.mhp * .012)
	if near.size() >= 3 and not Game.has("vil_ties"): Game.put("vil_ties")
	if chat_t <= 0 and not near.is_empty() and main.fight_hold <= 0 and not main.director.on:
		chat_t = randf_range(38, 75); var q: Array = near.pick_random(); var a: Unit = A[q[0]]; var b: Unit = A[q[1]]; if a.global_position.distance_to(main.player.global_position) < 14.0: main.hud.shout(a, q[3]); get_tree().create_timer(2.4, false).timeout.connect(func(): if is_instance_valid(b) and not b.gone: main.hud.shout(b, q[4]))
static func mark(u: Unit, id: String) -> void:
	## whoever they were, they still have it with them
	var q: Dictionary = Census.FOLK[id]; if u.team == Data.HUMAN: u.def["raise"] = "neighbour"
	else: u.def.merge(q["as"], true); u.def["desc"] = q.do; u.mould = Vector2(float(u.def.hp) / Data.UNITS[u.kind].hp, float(u.def.dmg) / Data.UNITS[u.kind].dmg)
	u.def["dye"] = q.get("dye", Color(1, 1, 1))
