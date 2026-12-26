class_name Crypt extends Node
## Six small places under the ground, one to a land, and a bone of Old Marigold's in each. Your own body will not fit through any of the doors

const X := Deep.X0
const NAME := ["The Drain", "The Warren", "The Long Gallery", "The Quiet House", "The Vigil", "The Slag Hall"]
const SUB := ["He was told that he would be out by supper", "If found, she is not lost", "Forty-one paces, and a left-hand draught", "Nobody has said a word in here for ninety years", "They sit up with her, in turn", "There was only the one pour"]
const BONE := [["her feet", "wy_claws", .5], ["her tail", "wy_tail", .42], ["one of her wings", "wy_wingl", .4], ["her other wing", "wy_wingr", .4], ["her skull", "wy_skull", .72], ["her ribs", "wy_ribs", .5]]
const LV := [3, 7, 12, 16, 21, 14]
const DEAD := [
	{"kind": "zombie", "src": "peasant2", "body": "lad", "name": "Dab Mudge", "epi": "dug the drain"}, {"kind": "bone_hound", "src": "hound", "name": "Button", "epi": "went in after a rabbit"}, {"kind": "skeleton_archer", "src": "archer", "name": "Ansel Quick", "epi": "missed once, on purpose"},
	{"kind": "wraith", "src": "priest", "name": "Sister Verity", "epi": "had promised not to say anything"}, {"kind": "b_aldric", "src": "knight", "name": "Sir Aubrey Lorne", "epi": "fell asleep, for a minute"}, {"kind": "abomination", "src": "peasant", "name": "Dunny, Dunny and Mott", "epi": "were all leaning over"}]
# floors. Letters are rooms, stops are passages
const PLAN := [
	["-----DDDDDD----", "-----DDDDDD----", "-----DDDDDD----", "---------.-----", "---------.-----", "-----CCCCCC----", "-----CCCCCC----", "----.CCCCCC----", "----.----------", "---BBBBBBB-----", "---BBBBBBB-----", "-------.-------", "------AAA------", "------AAA------", "---------------"],
	["---------DDDDD-", "---------DDDDD-", "--CCCC...DDDDD-", "--CCCC------.--", "--CCCC------.--", "---.--------.--", "--BBBBB-----.--", "--BBBBB-----.--", "--BBBBB-----.--", "-----.------.--", "-----.------.--", "-----.------.--", "----AAAA.....--", "----AAAA-------", "---------------"],
	["----EEEEEE-----", "----EEEEEE-----", "----EEEEEE-----", "-------.-------", "---CCCCCCCCC---", "---CCCCCCCCC---", "---CCCCCCCCC---", "---CCCCCCCCC---", "-------.-------", "----BBBBBBB----", "----BBBBBBB----", "----BBBBBBB----", "-------.-------", "------AAA------", "------AAA------"],
	["---------------", "----FFFFFF-----", "----FFFFFF-----", "----FFFFFF-----", "--DDDDEEEEE----", "--DDDDEEEEE----", "--DDDDEEEEE----", "--CCCCBBBBB----", "--CCCCBBBBB----", "--CCCCBBBBB----", "-----AAAA------", "-----AAAA------", "-----AAAA------", "---------------", "---------------"],
	["----DDDDDDD----", "----DDDDDDD----", "----DDDDDDD----", "-------.-------", "----BBBBBBB----", "----BBBBBBB----", "----BBBBBBB----", "----BBBBBBB----", "----BBBBBBB----", "----BBBBBBB----", "----BBBBBBB----", "-------.-------", "------AAA------", "------AAA------", "---------------"],
	["---EEEEEEEEE---", "---EEEEEEEEE---", "---EEEEEEEEE---", "---EEEEEEEEE---", "------.--------", "--CCCCCCCCCCC--", "--CCCCCCCCCCC--", "--CCCCCCCCCCC--", "--CCCCCCCCCCC--", "--------.------", "----BBBBBBB----", "----BBBBBBB----", "-------.-------", "------AAA------", "------AAA------"]]
# where there is no floor (o), where there will not be for long (c), and where they poured it (g)
const HOLES := [{}, {"o": [[5, 10], [3, 5], [2, 7], [3, 7], [4, 7], [5, 7], [6, 7], [3, 3], [7, 2], [12, 4], [12, 7], [12, 10]], "c": [[6, 2], [8, 2], [12, 3], [12, 5], [12, 6], [12, 8], [12, 9], [12, 11], [12, 12], [11, 12], [10, 12], [9, 12]]},
	{"o": [[4, 10], [5, 10], [6, 10], [7, 10], [8, 10], [9, 10], [10, 10], [3, 5], [4, 5], [5, 5], [6, 5], [7, 5], [8, 5], [9, 5], [10, 5], [11, 5], [3, 6], [4, 6], [5, 6], [6, 6], [7, 6], [8, 6], [9, 6], [10, 6], [11, 6]]}, {}, {}, {"g": [[2, 7], [3, 7], [4, 7], [5, 7], [6, 7], [7, 7], [8, 7], [9, 7], [10, 7], [11, 7], [12, 7]]}]
const START := [[7, 12.6], [5, 12.6], [7, 13.6], [6.5, 11.6], [7, 12.6], [7, 13.5]]

var main: Node; var D: Deep; var on := false; var i := 0; var u: Unit; var over := false; var busy := false; var t := 0.0; var hole := {}; var loose: Array = []; var lamps: Array = []; var bells: Array = []; var ropes: Array = []; var walls: Array = []; var wards: Array = []; var foes: Array = []; var wait: Array = []; var safe := Vector3.ZERO; var drop := false; var said := {}; var falls := 0; var screamed := false; var nell: Puppet; var duel := 0; var mhp_ := 0.0; var dmg_ := 0.0; var bone: Node3D; var ready_ := false; var parries := 0; var warm: Array = []
var doors: Array = []; var near_ := false

func C(x: float, z: float, dx := 0.0, dz := 0.0, y := 0.0) -> Vector3: return Vector3(X + (x - 7) * 6.0 + dx, Deep.Y + y, (z - 7) * 6.0 + dz)
static func has_(r: int) -> bool: return Game.has("wy_b%d" % r)
static func count() -> int: return range(6).filter(func(r): return has_(r)).size()
func tile_of(p: Vector3) -> Vector2i: return Vector2i(roundi((p.x - X) / 6.0) + 7, roundi(p.z / 6.0) + 7)
func bare(a: Vector2i) -> bool: return hole.has(a)
func gap(a: Vector2i) -> bool: return hole.get(a, "") in ["o", "g"]

# ------------------------------------------------------------------ up above
const WHERE := [Vector2(15, 367), Vector2(-324, 241), Vector2(-342, -246), Vector2(99, -363), Vector2(380, -147), Vector2(389, 254)]
func place() -> void:
	var W: World = main.world; W.remove("wyd"); W.open.erase("wyd"); doors = []
	for r in 6:
		var o := W.at(WHERE[r].x, WHERE[r].y); var b := 1e9; var to := Vector2.ZERO
		for rd in W.info.roads: for k in rd.size() - 1: var q := Geometry2D.get_closest_point_to_segment(WHERE[r], Vector2(rd[k][0], rd[k][1]), Vector2(rd[k + 1][0], rd[k + 1][1])); var d := q.distance_to(WHERE[r]); if d < b: b = d; to = q
		var f := Vector3(to.x - o.x, 0, to.y - o.z).normalized(); var y := atan2(f.x, f.z); var s := Vector3(f.z, 0, -f.x); var low := minf(o.y, minf(W.ground(o + f * 1.6).y, W.ground(o - f * 2.0).y)); o.y = low
		var m := Mats.prop("wy_door"); m.add_to_group("state"); main.add_child(m); m.global_position = o; m.rotation.y = y; W.add_box(o.x - f.x * 1.6, o.z - f.z * 1.6, 3.1, 1.7, y, o.y + 5.0, "wyd"); for k in [-1, 1]: W.add_box(o.x + s.x * 2.75 * k + f.x * .4, o.z + s.z * 2.75 * k + f.z * .4, .55, 1.0, y, o.y + 5.0, "wyd")
		var l := OmniLight3D.new(); l.light_color = Color(1, .66, .3); l.light_energy = 2.2; l.omni_range = 9.0; l.distance_fade_enabled = true; l.distance_fade_begin = 60; l.add_to_group("state"); main.add_child(l); l.global_position = o + f * 1.8 + Vector3(0, 1.6, 0)
		for k in 3: var n := Mats.prop("wy_flowers"); n.add_to_group("state"); main.add_child(n); n.global_position = W.ground(o + f * (3.0 + k * .9) + s * [2.6, -2.9, 3.1][k]); n.rotation.y = k * 2.0; n.visibility_range_end = 70.0
		var p: Vector3 = W.ground(o + f * 2.4); doors.append(p); main.places["wy%d" % r] = p
		main.thing(p, 4.0, func(): return _door_text(r), func(): go_in(r), func(): return Game.step > 1, Color(1.0, .62, .15) if not has_(r) else Color(0, 0, 0, 0))
func _door_text(r: int) -> String:
	if Game.level < LV[r]: return "%s   -   needs a level %d necromancer  (you are %d)" % [NAME[r], LV[r], Game.level]
	return "%s   (there is nobody in it now)" % NAME[r] if has_(r) else ("%s   (somebody is talking to himself in there)" % NAME[r] if r == 0 and not Game.has("borrow") else "%s   (you will not fit. Somebody else will)" % NAME[r])
func go_in(r: int) -> void:
	if has_(r): Game.toast.emit("Some flowers. Somebody has not heard yet", ""); return
	if Game.level < LV[r]: Sfx.ui("deny", -8); return
	if main.fight_hold > 0: Game.toast.emit("Not while you are fighting", "warn"); return
	if main.borrow.on(): main.borrow.back(true)
	main.deep.enter("wyrm", r)
func update(_dt: float) -> void:
	## what there is to say when you first come upon one of them
	if near_ or doors.is_empty() or main.fight_hold > 0 or Game.step < 2 or main.director.on or Sfx.speaking(): return
	if Game.has("wy_met"): near_ = true; return
	for p in doors: if main.player.global_position.distance_to(p) < 15.0: near_ = true; Game.put("wy_met"); talk(["wy1", "wy2", "wy3"]); return
func talk(L: Array) -> void:
	for id in L:
		if main.director.on: return
		await main.director.say_(id)
func markers() -> Array:
	if Game.step < 2: return []
	var o := []; for r in doors.size(): if not has_(r) and Game.level >= LV[r] and Game.has("wy_met") and main.player.global_position.distance_to(doors[r]) < 260.0: o.append({"pos": doors[r], "col": Color(1.0, .62, .15), "s": 6.0})
	return o

# ------------------------------------------------------------------ laying it out
func layout() -> void:
	D = main.deep; i = D.which; hole = {}; var by := {}
	for k in HOLES[i]: for q in HOLES[i][k]: hole[Vector2i(q[0], q[1])] = k
	for z in 15:
		for x in 15:
			var c: String = PLAN[i][z][x]
			if c == ".": D.grid[z * Deep.W + x] = 1
			elif c != "-":
				if not by.has(c): by[c] = []
				by[c].append(Vector2i(x, z))
	var L := by.keys(); L.sort(); L.reverse()
	for c in L:
		var r := Rect2i(by[c][0], Vector2i.ONE); for q in by[c]: r = r.merge(Rect2i(q, Vector2i.ONE)); D.grid[q.y * Deep.W + q.x] = D.rooms.size() + 2
		D.rooms.append({"r": r, "c": r.position + r.size / 2, "out": false, "use": "", "id": c})
	for z in 15:
		for x in 15:
			if PLAN[i][z][x] != ".": continue
			for d in Deep.DIRS: var q: Vector2i = Vector2i(x, z) + d; if D.get_(q.x, q.y) > 1: D.gates[D._key(Vector2i(x, z), q)] = true
func room(c: String) -> Dictionary: return D.rooms.filter(func(m): return m.id == c)[0]
func furnish() -> void:
	## all of it at once, the first time that anybody asks
	on = true; over = false; busy = false; ready_ = false; t = 0.0; loose = []; lamps = []; bells = []; ropes = []; walls = []; wards = []; foes = []; wait = []; drop = false; said = {}; falls = 0; screamed = false; nell = null; duel = 0; bone = null; parries = 0; warm = []; u = null
	D.goal = "wyrm"; D.start_at = C(START[i][0], START[i][1]); safe = D.start_at
	for q: Vector2i in hole:
		var p := C(q.x, q.y); var k: String = hole[q]
		if k == "o": D.put("wy_pit", p)
		elif k == "g": D.put("wy_slag", p); if q.x % 2 == 0: warm.append(D.glow(p + Vector3(0, .6, 0), Color(1, .36, .08), 1.9, 9))
		if k == "c": var m := Mats.prop("dg_floor"); D.add_child(m); m.global_position = p; m.rotation.y = (absi(q.x * 3 + q.y) % 4) * PI / 2; loose.append({"q": q, "m": m, "t": -1.0, "y": p.y})
		else: _shut(q)
	var up := C(START[i][0], START[i][1] + (.35 if i != 3 else .0)); var last: Dictionary = room("A"); var edge: float = (last.r.end.y - 7 - .5) * 6.0; D.put("dg_up", Vector3(up.x, Deep.Y, edge - 3.0), PI); main.world.add_box(up.x, edge - 2.2, 2.4, 2.4, 0, Deep.Y + 4.7, "deep"); D.start_at.z = minf(D.start_at.z, edge - 8.4); safe = D.start_at  # clear of the steps
	_ask(Vector3(up.x, Deep.Y, edge - 4.6), 3.2, "Go back up   (as yourself)", func(): ask_out(), func(): return main.fight_hold <= 0, Color(.6, .72, .95))
	for m in D.rooms:
		var r: Rect2i = m.r; var c := (D.tile(r.position.x, r.position.y) + D.tile(r.end.x - 1, r.end.y - 1)) / 2; m["mid"] = c; var K: Array = D._corners(r, 1.3)
		for q in 4: D.put("dg_candles", K[q], q); D.glow(K[q] + Vector3(0, 1.8, 0), Color(1, .68, .36), 2.1, 10)
		D.glow(c + Vector3(0, 3.6, 0), [Color(.6, .95, .8), Color(1, .78, .45), Color(.7, .95, .75), Color(.72, .85, 1.0), Color(1, .84, .55), Color(1, .55, .28)][i], (3.9 if i != 2 else 5.2) if r.get_area() > 8 else 2.6, 22 if r.get_area() > 8 else 13)
	match i:
		0: _drain()
		1: _warren()
		2: _gallery()
		3: _quiet()
		4: _vigil()
		5: _slag()
func _shut(q: Vector2i) -> void: var p := C(q.x, q.y); main.world.remove("crh%d_%d" % [q.x, q.y]); main.world.open.erase("crh%d_%d" % [q.x, q.y]); main.world.add_box(p.x, p.z, 2.95, 2.95, 0, Deep.Y - .04, "crh%d_%d" % [q.x, q.y])
func _fill(q: Vector2i) -> void: hole.erase(q); main.world.remove("crh%d_%d" % [q.x, q.y])
func _ask(p: Vector3, r: float, text: Variant, f: Callable, on_ := func(): return true, c := Color(1.0, .7, .2)) -> void: main.thing(p, r, text, f, func(): return on and not busy and on_.call(), c).merge({"deep": true, "worn": true})
func _mid(a: Vector2i, b: Vector2i) -> Vector3: return (C(a.x, a.y) + C(b.x, b.y)) / 2
func _wall(k: String, a: Vector2i, b: Vector2i, hp := 1.0, id := "") -> Dictionary:
	## something across a way through
	var p := _mid(a, b); var y := 0.0 if a.x == b.x else PI / 2; var m := Mats.prop(k); D.add_child(m); m.global_position = p; m.rotation.y = y; if id == "": id = "crw%d" % walls.size()
	main.world.remove(id); main.world.open.erase(id); main.world.add_box(p.x, p.z, 2.45, .3, y, Deep.Y + 9, id); var w := {"k": k, "p": p, "m": m, "id": id, "hp": hp, "up": true}; walls.append(w); return w
func _open(w: Dictionary, bang := true) -> void:
	if not w.up: return
	w.up = false; main.world.remove(w.id); D._cells(); var m: Node3D = w.m
	if not bang: Sfx.at("wheels", w.p, -4, .8); var tw := m.create_tween(); tw.tween_property(m, "position:y", m.position.y - 5.6, 1.4); tw.tween_callback(m.queue_free); return
	m.queue_free(); Sfx.at("ice" if w.k == "wy_pane" else "slam", w.p, 4); Fx.shake(.5); Fx.dust(w.p + Vector3(0, 1.5, 0), 2.0, 40)
	if w.k == "wy_pane": Fx.burst(w.p + Vector3(0, 2.4, 0), {"n": 90, "col": Color(.7, .9, 1.0), "speed": 6.0, "size": .3, "grav": -9.0, "life": 1.1, "r": 2.0}); return
	for k in 9: var b := Mats.prop("rock0"); D.add_child(b); b.scale = Vector3.ONE * randf_range(.4, .9); var a: Vector3 = w.p + Vector3(randf_range(-2, 2), randf_range(.5, 4), 0); var e := Vector3(a.x + randf_range(-2.5, 2.5), Deep.Y + .1, a.z + (w.p.z - main.player.global_position.z) * .5 + randf_range(-2, 2)); var tw := b.create_tween(); tw.tween_method(func(q: float): b.global_position = a.lerp(e, q) + Vector3(0, sin(q * PI) * 1.4 - (a.y - e.y) * (q * q - q), 0); b.rotation = Vector3(q * 6, k, q * 4), 0.0, 1.0, randf_range(.4, .7)); tw.tween_interval(5.0); tw.tween_property(b, "scale", Vector3.ONE * .01, .6); tw.tween_callback(b.queue_free)
func _plinth(p: Vector3, y := 0.0, k := 1.0, up := 1.04) -> void:
	D.put("wy_plinth", p, y); main.world.add_box(p.x, p.z, 1.8, 1.2, y, Deep.Y + 1.0, "deep"); _bone(p + Vector3(0, up, 0), y, k); D.glow(p + Vector3(0, 3.0, 0), Color(1, .72, .32), 2.2, 9)
	for q in 5: var a := q * 1.26; D.put("wy_flowers", p + Vector3(sin(a) * 2.9, 0, cos(a) * 2.4), a, .8)
func _bone(p: Vector3, y := 0.0, k := 1.0) -> void: bone = Mats.prop(BONE[i][1]); D.add_child(bone); bone.global_position = p; bone.rotation.y = y; bone.scale = Vector3.ONE * BONE[i][2] * k
func _lamp(x: float, z: float) -> void: var l: Dictionary = D._lamp(C(x, z), 0.0); l["ring"] = null; lamps.append(l)
func _bell(x: float, z: float) -> void: var m := Mats.prop("wy_bell"); D.add_child(m); m.global_position = C(x, z); main.world.add_circle(C(x, z).x, C(x, z).z, .5, Deep.Y + 2.6, "deep"); bells.append({"p": C(x, z), "m": m, "l": D.glow(C(x, z) + Vector3(0, 2.0, 0), Color(1, .8, .4), 2.0, 8), "up": true})
func _rope(p: Vector3, f: Callable) -> Node3D: var m := Mats.prop("wy_rope"); D.add_child(m); m.global_position = p + Vector3(0, .3, 0); ropes.append({"p": p, "m": m, "f": f, "up": true}); D.glow(p + Vector3(0, .4, .5), Color(1, .8, .4), 1.7, 6); return m
func _folk(L: String, p: Vector3, r: float, wake := false) -> Array:
	## put down exactly there, whatever is in the way of anybody else getting to them
	var o := []
	for k in L.length():
		var a := k * 2.4 + p.x; var q := p + Vector3(sin(a), 0, cos(a)) * r * (.35 + .65 * float(k + 1) / L.length()); if gap(tile_of(q)) or D.get_(tile_of(q).x, tile_of(q).y) == 0: q = p
		var s: Vector2 = main.world.push(Vector2(q.x, q.z), .5); var w := Field.spawn(Data.LETTER[L[k]], q, Data.HUMAN, D.level); w.global_position = Vector3(s.x, Deep.Y, s.y); w.home = w.global_position; w.awake = wake; w.worth = .5; w.rotation.y = atan2(D.start_at.x - s.x, D.start_at.z - s.y); w.puppet.param("livery", Color(1.0, .72, .34)); foes.append(w); o.append(w)
	return o
func left() -> int: return foes.filter(func(w): return is_instance_valid(w) and not w.dead and w.team == Data.HUMAN).size()

# ------------------------------------------------------------------ one: somebody who digs
func _drain() -> void:
	_wall("wy_bars", Vector2i(7, 11), Vector2i(7, 10)); _wall("wy_bars", Vector2i(4, 9), Vector2i(4, 8)); _wall("wy_bars", Vector2i(9, 4), Vector2i(9, 3))
	_lamp(5.4, 9.5); _lamp(6.3, 6.9); _lamp(8.4, 5.4); _lamp(9.9, 6.6); _lamp(5.9, .9); _lamp(9.1, .9); main.below._water(.34, 96, .5, 3.0, .06); _plinth(C(7.5, .15))
	for q in [["barrel", 6.3, 12.4], ["crate", 7.9, 12.5], ["barrel", 9.2, 9.0], ["crate", 9.2, 10.2], ["dg_rubble", 3.2, 10.2], ["crate", 10.2, 5.1], ["barrel", 9.9, 5.0], ["dg_urns", 5.0, 2.2], ["dg_urns", 10.0, 2.2]]: D.put(q[0], C(q[1], q[2]), q[1] * 3.0, 1.0, .6)

# ------------------------------------------------------------------ two: somebody who fetches
func _warren() -> void:
	_wall("wy_bars", Vector2i(12, 2), Vector2i(12, 3), 1.0, "crback"); _wall("wy_bars", Vector2i(7, 12), Vector2i(8, 12), 1.0, "crhome"); _plinth(C(11, .3), 0.0)
	nell = Puppet.new(); D.add_child(nell); nell.setup("granny"); nell.global_position = C(9.6, 1.3); nell.rotation.y = 2.2; nell.param("dye", Color(1.0, .86, .62)); nell.play("sit", 1.0, 0); var s := Mats.prop("vl_bench"); D.add_child(s); s.global_position = nell.global_position + Vector3(0, 0, 0); s.rotation.y = 2.2; main.world.add_circle(nell.global_position.x, nell.global_position.z, .8, Deep.Y + 1.4, "deep")
	_ask(C(9.6, 1.3) + Vector3(sin(2.2), 0, cos(2.2)) * 1.6, 2.6, "Put your head on her knee", func(): _good(), func(): return not Game.has("wy_nell") and not said.has("bone"), Color(1, .85, .5))
	for q in [["haybale", 4.2, 13.2], ["crate", 6.9, 13.2], ["haybale", 2.1, 8.3], ["barrel", 6.2, 8.3], ["crate", 2.0, 6.0], ["haybale", 2.0, 4.2], ["barrel", 5.2, 2.0], ["dg_urns", 13.2, 0.0], ["log_pile", 13.0, 2.0]]: D.put(q[0], C(q[1], q[2]), q[1] * 2.0, .9, .6)
func _good() -> void:
	## forty years is nothing, to a dog
	busy = true; Game.put("wy_nell"); main.player.control = false; u.rotation.y = atan2(nell.global_position.x - u.global_position.x, nell.global_position.z - u.global_position.z); u.puppet.play("idle_guard", 1.6); nell.play("talk1", .8, .4); await main.director.say_("wp1c"); if not on: return
	await main.director.say_("wp1d"); if not on: return
	nell.play("sit", 1.0, .5); Game.toast.emit("She has a key for the short way. She has always had one", "quest"); for w in walls: if w.id in ["crback", "crhome"]: _open(w, false)
	for q in loose: q.t = -9.0  # she sees to it that nothing falls on you
	Game.points += 1; Game.toast.emit("+1 skill point", "soul"); main.player.control = true; busy = false
func _run() -> void:
	## and all of it lets go behind you
	Game.toast.emit("The whole place is coming down. Run", "warn"); Sfx.ui("quake", 0); Fx.shake(.8); for w in walls: if w.id in ["crback", "crhome"]: _open(w, false)

# ------------------------------------------------------------------ three: somebody who waits
func _gallery() -> void:
	_bridge([Vector2i(7, 10)], C(7, 9.2), 5.4); _bridge([Vector2i(4, 6), Vector2i(4, 5)], C(9.2, 4.1), 5.6); _hang(C(5.2, 4)); _hang(C(9.0, 4.2))
	for q in [[5.0, 9.9], [9.0, 9.9]]: D.put("ruin_pillar", C(q[0], 8.9), q[0], .8, .6)
	for q in [["log_pile", 4.0, 11.2], ["crate", 10.2, 11.2], ["barrel", 9.7, 11.3], ["net_rack", 3.0, 7.3], ["crate", 11.1, 7.2], ["barrel", 11.0, 6.9], ["dg_urns", 4.0, 0], ["dg_urns", 9.0, 0]]: D.put(q[0], C(q[1], q[2]), q[1], .9, .7)
	_bone(C(6.5, .9, 0, 0, 3.2), 0.0, 1.45); bone.rotation = Vector3(.95, 0, .1); D.glow(C(6.5, 1.5, 0, 0, 3.6), Color(1, .74, .4), 3.4, 13)
	for q in [[5.1, .3], [7.9, .3], [5.1, 1.6], [7.9, 1.6]]: _rope(C(q[0], q[1], 0, 0, 4.6), func(): _slip())
func _bridge(L: Array, target: Vector3, y: float) -> void:
	## it is standing on its end on the far side, and one rope is holding it there
	var far: Vector2i = L[-1]; var hinge := C(far.x, far.y, 0, -3.0); var piv := Node3D.new(); D.add_child(piv); piv.global_position = hinge + Vector3(0, .02, 0); piv.rotation.x = -PI / 2 + .12
	for k in L.size(): var m := Mats.prop("wy_bridge"); piv.add_child(m); m.position = Vector3(0, 0, 3.1 + k * 6.1)
	_rope(Vector3(target.x, Deep.Y + y, target.z), func(): var tw := piv.create_tween(); tw.tween_property(piv, "rotation:x", 0.0, .7).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); tw.tween_callback(_bridged.bind(L, hinge)))
func _bridged(L: Array, p: Vector3) -> void:
	Sfx.at("slam", p, 3); Fx.shake(.5); Fx.dust(p + Vector3(0, 0, 3), 2.0, 24); for q in L: _fill(q)
	D._cells()
func _hang(p: Vector3) -> void:
	var m := Mats.prop("wy_ring"); D.add_child(m); m.global_position = p + Vector3(0, 3.9, 0); var l: OmniLight3D = D.glow(p + Vector3(0, 3.4, 0), Color(1, .72, .4), 1.8, 10); var me := [m, l]; _rope(p + Vector3(0, 5.6, 0), func():
		var a: float = me[0].global_position.y; var tw := (me[0] as Node3D).create_tween(); tw.tween_property(me[0], "global_position:y", Deep.Y + .15, .34).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); tw.tween_callback(func(): Sfx.at("slam", p, 4); Sfx.at("hit_metal", p, 2); Fx.shake(.6); Fx.dust(p, 2.4, 30); me[1].light_energy *= .3; if u: Field.harm(p, Data.UNDEAD, 3.4, Data.hp("guard", D.level) * 3.0, u, {"knock": 6.0, "nb": true})))
func _slip() -> void:
	var n := ropes.filter(func(r): return r.up and r.p.z < C(0, 2.4).z).size(); Game.toast.emit("%d still holding" % n if n > 0 else "It is only a wing. It comes down quite slowly", "quest"); var y: float = Deep.Y + 1.0 + n * .5; bone.create_tween().tween_property(bone, "global_position:y", y, .8 if n > 0 else 2.4); bone.create_tween().tween_property(bone, "rotation", Vector3(.95 if n > 0 else .06, 0, .1 * (n - 2)), .8 if n > 0 else 2.4); Sfx.at("creak", bone.global_position, 2); if n > 0: _folk(["ag", "a", "aa", "ga"][n], C(6.5, .0), 6.0, true)

# ------------------------------------------------------------------ four: somebody who does not believe in walls
func _quiet() -> void:
	for x in [6, 7, 8]: _gold(Vector2i(x, 10), Vector2i(x, 9))
	for z in [7, 8, 9]: _gold(Vector2i(5, z), Vector2i(6, z))
	for x in [4, 5, 6, 7, 8, 9]: _gold(Vector2i(x, 4), Vector2i(x, 3))
	_bell(3.4, 5.0); _bell(9.0, 5.6); _bell(9.6, 8.2); _plinth(C(6.5, 1.15))
	for q in [["cot", 2.2, 7.3], ["cot", 2.2, 8.3], ["cot", 5.0, 8.9], ["prayer_flags", 2.0, 4.2], ["dg_urns", 10.2, 4.0], ["stack_table", 7.4, 5.0], ["dg_sarc", 7.0, 8.2], ["dg_sarc", 8.4, 7.4], ["dg_urns", 4.0, 1.0], ["dg_urns", 9.0, 1.0]]: D.put(q[0], C(q[1], q[2]), PI / 2 if q[0] == "cot" else 0.0, 1.0, .8)
func _gold(a: Vector2i, b: Vector2i) -> void:
	var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(6.0, 6.6); m.mesh = q; var mt := ShaderMaterial.new(); mt.shader = load("res://shaders/ward.gdshader"); mt.set_shader_parameter("noise_t", Mats.tex("noise")); mt.set_shader_parameter("size", Vector2(13.2, 14.5)); mt.set_shader_parameter("ground", -6.6); mt.set_shader_parameter("near", .4); m.material_override = mt; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; D.add_child(m); var p := _mid(a, b); m.global_position = p + Vector3(0, 3.4, 0); m.rotation.y = 0.0 if a.x == b.x else PI / 2
	var d := Vector3(b.x - a.x, 0, b.y - a.y) * .95; m.global_position -= d; var m2 := m.duplicate(); D.add_child(m2); m2.global_position = p + Vector3(0, 3.4, 0) + d; wards.append({"k": D._key(a, b), "m": [m, m2]}); if (a.x + a.y) % 2 == 0: D.glow(p - d + Vector3(0, 2.5, 0), Color(1, .74, .3), 1.0, 6)
func _hushed() -> void:
	var n := bells.filter(func(b): return b.up).size(); Game.toast.emit("%d still listening" % n if n > 0 else "It has gone very quiet, and none of the walls mean it any more", "quest")
	if n > 0: return
	for w in wards: for m in w.m: var mt: ShaderMaterial = m.material_override; m.create_tween().tween_method(func(k: float): mt.set_shader_parameter("bust", k), 0.0, 1.0, 1.4)
	wards = []; Sfx.ui("ward_break", -4); once("wp3f")

# ------------------------------------------------------------------ five: somebody who was late
func _vigil() -> void:
	_plinth(C(7, 1.0), 0.0, 1.0); for x in [4.4, 9.6]: for z in [5, 7, 9]: D.put("dg_pillar", C(x, z), 0, .9, .8)
	for k in 13: var s := -1 if k % 2 == 0 else 1; if k < 12: D.put("vl_bench", C(7 + s * 1.95, 4.3 + (k / 2) * 1.05), PI / 2 * -s)
	for x in [5.2, 8.8]: for z in [0, 2]: D.put("banner_pole", C(x, z), 0, 1.0, .4)
func _seat(k: int) -> Vector3: return C(7 + (-1 if k % 2 == 0 else 1) * 1.7, 4.3 + (k / 2) * 1.05)
const ROUNDS := [1, 1, 1, 2, 2, 2, 2]
func _sit(k: int, w: Unit) -> void: w.global_position = _seat(k); w.rotation.y = PI / 2 * (1 if k % 2 == 0 else -1); w.puppet.play("kneel_idle", randf_range(.8, 1.1), .3, true); w.invuln = 1e9; w.busy = 1e9; w.awake = false; w.target = null; w.flee = 0; w.root_t = 0; w.curse = 0; w.knock = Vector3.ZERO
func _turn() -> void:
	## whoever is next stands up, and bows
	var n: int = ROUNDS[duel] if duel < ROUNDS.size() else 0; var L := wait.filter(func(w): return not w.sat).slice(0, n); busy = false
	if duel == ROUNDS.size(): L = wait.filter(func(w): return w.last)
	for w in L:
		var a: Unit = w.u; w.sat = true; w["now"] = true; a.puppet.play("rise_back" if false else "command", 1.0, .4, true); a.busy = 1.6; a.invuln = 1.6; a.awake = true; a.target = u; a.hp = a.mhp; a.sport = true; a.hunter = false; Fx.ring(a.global_position, 1.6, Fx.HOLY, .8)
		if w.last: main.hud.boss = a; main.hud.boss_n.text = "Dame Rosalind Keep"; main.hud.boss_t.text = "The first of the twelve"; once("wp5g")
	Sfx.ui("bell", -8); Game.toast.emit("%s rises" % L[0].u.person.name if L.size() == 1 else "%d of them rise together" % L.size(), "quest"); duel += 1
func _yielded(w: Dictionary) -> void:
	w.now = false; var a: Unit = w.u; Fx.ring(a.global_position, 2.0, Fx.HOLY, .6); main.fight_hold = 2.0; u.hp = minf(u.mhp, u.hp + u.mhp * .12)
	if w.last: main.hud.boss = null; _sat(); return
	await get_tree().create_timer(2.4, false).timeout; if on and is_instance_valid(a) and not a.gone: _sit(w.k, a)
	if on and wait.all(func(q): return not q.get("now", false)): _turn()
func _sat() -> void:
	busy = true; await main.director.say_("wp5h"); if not on: return
	get_tree().paused = true; var c: int = await main.menu.choose("All twelve of them have sat down again", ["Let them keep their watch.   (they give you her candle)", "They have sat up long enough.   (Dame Rosalind comes with you)"]); get_tree().paused = false; Game.put("wy_twelve", c + 1); if not on: return
	if c == 0:
		Game.give("ch43"); for w in wait: if is_instance_valid(w.u): _sit(w.k, w.u)
	else:
		for w in wait: if is_instance_valid(w.u): var a: Unit = w.u; a.sport = false; a.invuln = 0.0; Fx.soul(a.eye(), 26); a.puppet.fade("dissolve", 0.0, 1.0, 1.6); Fx.beam(a.eye(), u.eye(), Fx.SOUL, .08, .8)
		Sfx.ui("raise", 0); await get_tree().create_timer(1.7, false).timeout
		for w in wait: if is_instance_valid(w.u): w.u.remove()
		_join({"kind": "revenant", "src": "knight", "name": "Dame Rosalind Keep", "epi": "kept the chair", "lv": 0, "kills": 24}, "wykeep"); Game.souls += 400; Game.toast.emit("+400 souls", "soul")
	busy = false; ready_ = true

# ------------------------------------------------------------------ six: three people who lift things
func _slag() -> void:
	_wall("wy_weak", Vector2i(7, 12), Vector2i(7, 11), 2.0); _wall("wy_weak", Vector2i(8, 10), Vector2i(8, 9), 2.0); _wall("wy_weak", Vector2i(6, 4), Vector2i(6, 3), 3.0)
	D.put("wy_mould", C(7, .8)); main.world.add_box(C(7, .8).x, C(7, .8).z, 3.8, 2.4, 0, Deep.Y + 1.2, "deep"); _bone(C(7, .8, 0, 0, 1.0), 0.0); for q in [[5.2, 1.3], [8.8, 1.3], [7, 2.0]]: _pin(C(q[0], q[1]))
	for q in [["shot_pile", 4.1, 10.1], ["war_wreck", 9.8, 10.9], ["shot_pile", 2.2, 5.2], ["war_wreck", 11.6, 5.4], ["obsidian", 2.2, 8.2], ["obsidian", 11.9, 8.1], ["shot_pile", 3.4, 3.0], ["shot_pile", 10.7, 3.1], ["barrel", 6.1, 14.2], ["crate", 8.0, 14.2]]: D.put(q[0], C(q[1], q[2]), q[1], 1.0, 1.1)
	for q in [[4, .2], [10, .2], [4, 6], [10, 6]]: warm.append(D.glow(C(q[0], q[1], 0, 0, 2.0), Color(1, .42, .12), 2.6, 14))
	D.glow(C(7, 2.0, 0, 0, 4.2), Color(1, .7, .42), 5.2, 15); D.glow(C(7, .5, 0, 0, 2.6), Color(1, .5, .18), 3.6, 9)
func _pin(p: Vector3) -> void:
	var m := Mats.prop("wy_pin"); D.add_child(m); m.global_position = p; var id := "crw%d" % walls.size(); main.world.remove(id); main.world.open.erase(id); main.world.add_circle(p.x, p.z, .8, Deep.Y + 5, id); walls.append({"k": "pin", "p": p, "m": m, "id": id, "hp": 3.0, "up": true})

# ------------------------------------------------------------------ who you are while you are down there
func begin() -> void:
	## somebody was waiting to be asked
	var e: Dictionary = DEAD[i].duplicate(); e.merge({"lv": 0, "kills": 0, "vary": .37}); u = Field.conscript(e, D.start_at); u.global_position = D.start_at; u.rotation.y = PI; u.temp = false; var h: float = [.6, 1.0, 1.35][Game.difficulty]
	if i == 4: u.def["off"] = "shield"; u.puppet.hold("shield", "L")
	mhp_ = Data.dmg("guard", D.level) * h * [17.0, 15.0, 13.0, 15.0, 10.0, 42.0][i]; dmg_ = Data.hp("guard", D.level) * [.75, 1.0, 1.3][Game.difficulty] * [.34, .36, .3, .34, .3, .46][i]; u.mhp = mhp_; u.hp = mhp_; u.dmg = dmg_; main.borrow.take(u, false); main.borrow.bound = true; main.borrow.bar.foot.text = "Z   leave, as yourself"
	Game.put("borrow"); if i == 0: main.hud.hint("You are Dab Mudge, for now. The left mouse button claws, the right one bites and mends you.
Hold Space and you go into the ground: under bars, and past anybody. You come up when you let go.", 14)
	match i:
		0: _folk("pg", C(4.4, 9.8), 3.0); _folk("gpg", C(8, 6.1), 5.0); _folk("gg", C(6.3, 1.0), 2.5); _chief("g", C(8.2, 1.4), "Verger Rudd", "swift"); talk(["wp0a", "wp0b", "wp0c"])
		1: _folk("hh", C(3.4, 6.2), 4.0); _folk("p", C(5.6, 6.0), 2.0); _folk("hgh", C(3.6, 2.4), 5.0); main.hud.hint("You are Button. The left mouse button bites, the right one jumps at people, and Space jumps over things.
Hold Shift and there is nothing quicker.", 12); talk(["wp1a", "wp1b"])
		2: _folk("aa", C(7, 9.1), 9.0); _folk("aaga", C(7, 4.0), 13.0); main.hud.hint("You are Ansel Quick. Hold the left mouse button to draw, and let go when it is steady. A full draw goes a long way in.
He does not miss what the cross is on. That includes ropes.", 13); talk(["wp2a", "wp2b", "wp2c"])
		3: _folk("cg", C(3.4, 7.8), 5.0); _folk("vg", C(3.4, 5.0), 5.0); _folk("cg", C(8.2, 5.0), 6.0); _folk("vc", C(8.0, 8.4), 5.0); main.hud.hint("You are Sister Verity. The left mouse button hurts at a distance, and the right one is a scream.
Space goes straight through a wall, if there is anywhere on the other side of it. Not the gold ones.", 13); talk(["wp3a", "wp3b", "wp3c"])
		4: _twelve(); main.hud.hint("You are Sir Aubrey Lorne. The left mouse button is the sword, and Space is the shoulder.
The right one is the shield. Raise it just as the blow lands, and they will be wide open for the next one.", 14); talk(["wp5a", "wp5b", "wp5c", "wp5d"])
		5: _folk("ggp", C(7, 10.4), 9.0); _folk("agSgxgp", C(7, 5.5), 15.0); _folk("gpg", C(7, 8.1), 12.0); main.hud.hint("You are Dunny, Dunny and Mott. The left mouse button hits things. The right one throws them.
Space goes up, and comes down again, on whoever is there. You can get over the hot part like that.", 13); talk(["wp4a", "wp4b", "wp4c"])
func _chief(l: String, p: Vector3, n: String, tr: String) -> Unit: var w: Unit = _folk(l, p, .1)[0]; w.make_elite(n, tr); w.mhp *= .5; w.hp = w.mhp; return w
func _twelve() -> void:
	for k in 12:
		var w: Unit = _folk("k", _seat(k), .05)[0]; w.mhp *= .5; w.hp = w.mhp; w.sport = true; if k == 11: w.make_elite("Dame Rosalind Keep", "stone"); w.puppet.hold("greatsword", "R")
		wait.append({"u": w, "k": k, "sat": false, "last": k == 11, "now": false}); _sit(k, w)
func once(id: String) -> void:
	if said.has(id): return
	said[id] = 1; main.director.voice(id)
func ask_out() -> void:
	if busy: return
	busy = true; get_tree().paused = true; var c: int = await main.menu.choose("Leave %s where they are?" % DEAD[i].name, ["Yes.   (go back up, as yourself)", "Not yet"]); get_tree().paused = false; busy = false; if c == 0 and on: main.deep.leave()
func fell() -> void:
	## they have done it before. They get up
	if busy: return
	busy = true; falls += 1; main.player.control = false; Sfx.at("crumble", main.player.global_position); await main.hud.fade(1, .5).finished; if not on: return
	if not is_instance_valid(u) or u.dead or u.gone: var e: Dictionary = DEAD[i].duplicate(); e.merge({"lv": 0, "kills": 0, "vary": .37}); var was: bool = main.borrow.bound; u = Field.conscript(e, safe); main.borrow._off(); if i == 4: u.puppet.hold("shield", "L"); main.borrow._on(u); main.borrow.bound = was
	_mend(); _place(safe); Game.toast.emit(["They get up again. They have had practice", "Up again", "It does not seem to have put them off"][mini(falls - 1, 2)], ""); if i == 4 and duel > 0: _again()
	main.hud.fade(0, .6); main.player.control = true; busy = false
func _again() -> void: for w in wait: if w.get("now", false) and is_instance_valid(w.u): w.u.hp = w.u.mhp; w.u.global_position = _seat(w.k); w.u.busy = 1.4
func _mend() -> void: u.mhp = mhp_; u.hp = mhp_; u.dmg = dmg_; for q in loose: _back(q)
func _back(q: Dictionary) -> void: q.m.visible = true; q.m.global_position.y = q.y; q.t = -1.0 if q.t > -5.0 else q.t; hole[q.q] = "c"; main.world.remove("crh%d_%d" % [q.q.x, q.q.y])
func _place(p: Vector3) -> void: u.global_position = p; u.busy = 0; u.root_t = 0; u.curse = 0; u.poison = 0; main.borrow.hop = {}; main.borrow.dash = {}; main.borrow.sunk = -1.0; u.puppet.position.y = 0.0; u.puppet.param("dissolve", 0.0); u.invuln = 1.5; main.player.global_position = p
func hold(a: Vector3, q: Vector3, ghostly: bool) -> Vector3:
	## which walls are really there depends on who is asking
	if not ghostly: return q
	var ta := tile_of(a); var tb := tile_of(q); if D.get_(tb.x, tb.y) == 0 or gap(tb) and main.borrow.sunk >= 0: return a
	if ta == tb: return q
	if main.borrow.sunk >= 0: return q if D.opened(ta, tb) else a
	if absi(ta.x - tb.x) + absi(ta.y - tb.y) > 1: return a
	var k := D._key(ta, tb); if wards.any(func(w): return w.k == k): Sfx.at("holy_small", q, -2); Fx.burst(u.eye(), {"n": 16, "col": Fx.HOLY, "speed": 3.0, "size": .18, "grav": -1.0, "life": .5}); once("wp3d"); return a
	return q
func land(a: Vector3, e: Vector3) -> Vector3:
	## with a little help, if it was close
	var q := tile_of(e); if not gap(q): return e
	for d in Deep.DIRS:
		var n: Vector2i = q + d; if gap(n) or D.get_(n.x, n.y) == 0: continue
		var c := C(q.x, q.y); var off: float = (e.x - c.x) * d.x + (e.z - c.z) * d.y; if off > 1.5: var o := e + Vector3(d.x, 0, d.y) * (3.55 - off); o.y = a.y; return o
	drop = true; return e
func landed() -> void: if drop: drop = false; _down()
func _down() -> void:
	if busy: return
	busy = true; main.player.control = false; var a := u.global_position; Sfx.at("hurt" if i != 1 else "whine", a); var tw := u.create_tween(); tw.tween_property(u, "global_position:y", a.y - 7.0, .55).set_ease(Tween.EASE_IN); await main.hud.fade(1, .5).finished; if not on or not is_instance_valid(u): busy = false; return
	u.hp = maxf(u.hp - u.mhp * .12, u.mhp * .1); for q in loose: _back(q)
	_place(safe); main.hud.fade(0, .5); main.player.control = true; busy = false
func shot(p: Vector3) -> bool:
	for r in ropes:
		if not r.up or p.distance_to(r.p) > .85: continue
		r.up = false; r.m.queue_free(); Sfx.at("creak", r.p, 4); Fx.burst(r.p, {"n": 16, "col": Color(1, .8, .4), "speed": 3.0, "size": .14, "grav": -6.0, "life": .6}); r.f.call(); return true
	return false
func struck(p: Vector3, r: float, m: float) -> void:
	if not on: return
	for l in lamps: if l.lit and Vector2(l.p.x - p.x, l.p.z - p.z).length() < r + 1.2: D.dark(l); Game.toast.emit("Out", "")
	for b in bells: if b.up and Vector2(b.p.x - p.x, b.p.z - p.z).length() < r + .9: _still(b)
	for w in walls:
		if not w.up or not w.k in ["wy_weak", "pin", "wy_pane"] or Vector2(w.p.x - p.x, w.p.z - p.z).length() > r + (2.2 if w.k != "pin" else 1.0): continue
		w.hp -= 1.0; Sfx.at("slam", w.p, -2); Fx.dust(w.p + Vector3(0, 2, 0), 1.6, 18); Fx.shake(.3); if w.k == "pin": Sfx.at("anvil", w.p, 2)
		if w.hp <= 0: _broke(w)
func _broke(w: Dictionary) -> void:
	if w.k != "pin": _open(w); once("wp4d"); return
	w.up = false; main.world.remove(w.id); var tw: Tween = w.m.create_tween(); var d: Vector3 = w.p - u.global_position; tw.tween_property(w.m, "rotation", Vector3(signf(d.z) * 1.5, 0, -signf(d.x) * .3), .7).set_ease(Tween.EASE_IN); tw.tween_property(w.m, "position:y", w.m.position.y - 1.4, 1.0); Sfx.at("slam", w.p, 4); Fx.shake(.8)
	var n := walls.filter(func(q): return q.k == "pin" and q.up).size(); Game.toast.emit("%d still holding" % n if n > 0 else "It opens. It was very well made", "quest"); if n > 0: _folk(["gSgp", "gagg"][n - 1], C(7 + (3 if n == 1 else -3), 2.8), 4.0, true)
	else: ready_ = true
func _still(b: Dictionary) -> void: b.up = false; Sfx.at("bell", b.p, 3, 1.5); Sfx.at("glass", b.p, 2); Fx.burst(b.p + Vector3(0, 1.9, 0), {"n": 40, "col": Fx.HOLY, "speed": 5.0, "size": .2, "grav": -7.0, "life": .9}); b.m.queue_free(); b.l.light_color = Color(.4, .8, 1.0); b.l.light_energy *= .3; _hushed()
func scream(p: Vector3, r: float) -> void: if on: screamed = true; struck(p, r, 1.0)
func parried() -> void: parries += int(on)

# ------------------------------------------------------------------ each frame
func objective() -> String:
	if over: return ""
	match i:
		0: return "Find what is at the end of the drain"
		1: return "Get out" if said.has("bone") else "Fetch"
		2: return "Shoot what is holding it up" if ropes.any(func(r): return r.up and r.p.z < C(0, 2.4).z) else "Take it"
		3: return "Find the bells, and stop them   %d left" % bells.filter(func(b): return b.up).size() if not wards.is_empty() else "Go through, and take it"
		4: return "Take your turn   %d of 12" % wait.filter(func(w): return w.sat and not w.get("now", false)).size() if not ready_ else "Take it"
		5: return "Take them" if ready_ else ("Knock out the pins   %d left" % walls.filter(func(w): return w.k == "pin" and w.up).size() if walls.filter(func(w): return w.k == "wy_weak" and w.up).is_empty() else "It is only bricks")
	return ""
func reach() -> float: return 6.4 if i == 5 else 4.6
func can_take() -> bool:
	return {0: true, 1: not said.has("bone"), 2: not ropes.any(func(r): return r.up and r.p.z < C(0, 2.4).z), 3: true, 4: ready_, 5: ready_}[i]
func tick(dt: float) -> void:
	## the crypt's own share of the frame
	t += dt; if not on or u == null or not is_instance_valid(u): return
	if absf(u.mhp - mhp_) > 1.0 or absf(u.dmg - dmg_) > .5: var k := u.hp / maxf(u.mhp, 1.0); u.mhp = mhp_; u.dmg = dmg_; u.hp = mhp_ * minf(k, 1.0)
	var p := u.global_position; var q := tile_of(p); var B: Borrow = main.borrow
	for l in warm: l.light_energy = l.light_energy * .9 + (4.4 + sin(t * 5.0 + l.position.x) * 1.2) * .1
	if B.hop.is_empty() and B.sunk < 0 and hole.get(q, "") == "" and D.get_(q.x, q.y) > 0 and not busy: safe = C(q.x, q.y)
	for l in loose:
		if l.t == -1.0 and l.q == q and B.hop.is_empty() and (said.has("bone") or i != 1 or q.y < 3): l.t = 1.05; Sfx.at("crumble", C(q.x, q.y), -6)
		if l.t > 0.0:
			l.t -= dt; l.m.global_position.y = l.y - .05 + sin(t * 60.0) * .03
			if l.t <= 0.0:
				l.t = 0.0; hole[l.q] = "o"; _shut(l.q); var m: Node3D = l.m; var tw := m.create_tween(); tw.tween_property(m, "global_position:y", l.y - 9.0, .7).set_ease(Tween.EASE_IN); Sfx.at("quake", C(l.q.x, l.q.y), -4, 1.3); Fx.dust(C(l.q.x, l.q.y), 2.4, 24)
				if l.q == q and B.hop.is_empty(): _down()
	var sting := false
	for l in lamps: if l.lit and B.sunk < 0 and Vector2(l.p.x - p.x, l.p.z - p.z).length() < 4.7: sting = true
	for w in foes: if i == 3 and is_instance_valid(w) and not w.dead and w.def.has("ward") and w.flat(p) < 4.0: sting = true
	if sting: u.hp -= mhp_ * .13 * dt; B.quiet = 2.0; if randf() < dt * 14: Fx.burst(p + Vector3(0, 1.1, 0), {"n": 3, "col": Fx.HOLY, "speed": 1.4, "size": .13, "grav": 1.8, "life": .5, "r": .3})
	if sting and i == 0: once("wp0e")
	if u.hp <= 0 and not busy: u.hp = 1.0; fell(); return
	match i:
		0:
			if q.y <= 11 and t > 14.0: once("wp0d")
			if q.y <= 6: once("wp0f")
		1: if said.has("bone") and q.y >= 12 and q.x <= 7 and not over: win()
		2:
			if q.y <= 12 and t > 17.0: once("wp2d")
			if q.y <= 7: once("wp2e")
			if q.y <= 2: once("wp2f")
		3: if q.y <= 6: once("wp3e")
		4: if q.y <= 9 and duel == 0 and not busy: busy = true; talk_then(["wp5e", "wp5f"], _turn)
		5:
			if q.y <= 8: once("wp4e")
			if q.y <= 3: once("wp4g")
	if i == 4: for w in wait: if w.get("now", false) and is_instance_valid(w.u) and w.u.sport and w.u.hp <= 1.0 and w.u.busy > 60.0 and w.u.busy < 1e8: _yielded(w)
	if not over and not busy and can_take() and bone and is_instance_valid(bone) and Vector2(bone.global_position.x - p.x, bone.global_position.z - p.z).length() < reach() and not main.things.any(func(x): return x.has("bone_")): _offer()
func talk_then(L: Array, f: Callable) -> void: await talk(L); if on: f.call()
func _offer() -> void: main.thing(Vector3(bone.global_position.x, Deep.Y, bone.global_position.z), reach(), func(): return "Take %s" % BONE[i][0], func(): grab(), func(): return on and not busy and not over and can_take(), Color(1.0, .7, .2)).merge({"deep": true, "worn": true, "bone_": true})
func grab() -> void:
	if over or said.has("bone"): return
	said["bone"] = 1; Sfx.at("bone_up", bone.global_position, 2); Fx.soul(bone.global_position + Vector3(0, .8, 0), 40, Color(1, .7, .25)); bone.visible = false
	if i == 1 and not Game.has("wy_nell"): once("wp1e"); _run(); return
	if i == 1: once("wp1e"); return
	win()
func win() -> void:
	## out, with it under your arm
	if over: return
	over = true; busy = true; main.player.control = false; u.invuln = 99.0; for w in foes: if is_instance_valid(w) and not w.dead: w.flee = 99.0
	Sfx.ui("quest"); Game.put("wy_b%d" % i); Game.gain(int(Data.need(Game.level) * .3) + 60); Game.points += 1; Game.toast.emit("%s of Old Marigold's:  %s   (%d of 6)" % ["A piece", BONE[i][0], count()], "quest"); Game.toast.emit("+1 skill point", "soul")
	await talk([["wp0g", "wp0h", "wp0i"], ["wp1f"], ["wp2g", "wp2h"], ["wp3g"] + (["wp3h"] if not screamed else []), ["wp5i"], ["wp4f"]][i]); if not on: return
	if i == 3 and not screamed: Game.points += 1; Game.toast.emit("She never said a word.   +1 skill point", "soul")
	if i == 4 and parries >= 12: Game.points += 1; Game.toast.emit("A very little late, twelve times over.   +1 skill point", "soul")
	_join(DEAD[i], "wy%d" % i); main.deep.busy = false; await main.deep.leave(); Game.save_game(); main.wyrm.brought()
func _join(d: Dictionary, tag: String) -> void:
	if Game.roster.any(func(q): return str(q.get("bound", "")) == tag): return
	var e := d.duplicate(); e.merge({"lv": 0, "kills": 8, "vary": .37, "id": Game.next_id, "bound": tag, "gift": ["stone", "swift", "swift", "holy", "stone", "stone"][i]}); Game.next_id += 1; Game.roster.append(e); Game.raised += 1; Game.toast.emit("%s is coming with you, and costs no command" % d.name, "soul"); Game.changed.emit()
func clear() -> void:
	if not on: return
	on = false; foes = []; wait = []; ropes = []; walls = []; loose = []; lamps = []; bells = []; wards = []; hole = {}; u = null; bone = null; nell = null; busy = false; main.hud.boss = null
	for id in main.world.marks.keys(): if (id as String).begins_with("cr") and (id as String).length() > 2 and (id[2] in ["h", "w", "b"]): main.world.remove(id)
	for id in main.world.open.keys(): if (id as String).begins_with("crh") or (id as String).begins_with("crw") or id in ["crback", "crhome"]: main.world.open.erase(id)
