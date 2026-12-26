class_name Streets extends Node
## The long avenue, from the gate to the square. They have had the time it took you to knock

const WALLS := [31.0, 47.5, 64.5]; const MEN := ["gg", "gHx", "ggx"]; const SPAN := [[26.15, 35.25], [42.75, 51.85], [60.15, 69.25]]; const DECK := 6.35; const LINE := -11.1
const DOORS := [[22.0, "bows"], [39.0, ""], [56.0, "bows"], [73.0, ""]]
const CRIES := ["Go away!", "Leave us alone!", "That was my mother's!", "Have the kettle as well!", "Up here, you horrible thing!", "Mind out below!", "There's more where that came from!", "Not my street! Not my street!"]
var main: Node; var on := false; var g: Vector3; var f: Vector3; var s: Vector3; var live: Array = []; var bits: Array = []; var spans: Array = []; var doors: Array = []; var things: Array = []; var heaps := [[], [], []]
var away := 0.0; var pot := 9.0; var heard := 0.0; var told := {}; var busy := false

func place() -> void:
	g = main.where("gate"); f = -main.wdir(); s = Vector3(-f.z, 0, f.x); on = false; busy = false; live = []; bits = []; spans = []; doors = []; things = []; told = {}; pot = 9.0
func at(d: float, k: float, h := 0.0) -> Vector3: var q := g + f * d + s * k; return main.world.at(q.x, q.z) + Vector3(0, h, 0)
func out_(p: Vector3) -> Vector2: var q := p - g; return Vector2(q.dot(f), q.dot(s))
func due() -> bool: return Game.has("gate") and not Game.has("streets_done") and not (Game.has("camp_street1") and Game.has("camp_street2") and not on)
func foes() -> Array: return live.filter(func(u): return is_instance_valid(u) and not u.dead and not u.gone and u.team == Data.HUMAN)
func away_() -> int: return int(away) + (40 if int(Game.flags.get("field_done", 0)) == 1 else 0)
func uncut() -> bool: return [0, 1, 2].all(func(i): return not Game.has("cut%d" % i))

# ------------------------------------------------------------------ putting it up
func build() -> void:
	on = true; away = float(Game.flags.get("st_away", 0)); var W: World = main.world; heaps = [[], [], []]; var y := atan2(-f.x, -f.z); var lv := 22
	for i in WALLS.size():
		if not Game.has("st_wall%d" % i):
			W.open.erase("street%d" % i); for k in [-5.1, 5.1]: var p := at(WALLS[i], k); heaps[i].append(_bit("street_wall", p, y + (.05 if k > 0 else -.06))); W.add_box(p.x, p.z, 2.95, .7, y, p.y + 1.7, "street%d" % i)
			for j in (MEN[i] as String).length(): var q := at(WALLS[i] + 2.2 + (j / 2) * 1.6, (j % 2 - .5) * 1.9 if j < 2 else 0.0); var u := Field.spawn(Data.LETTER[MEN[i][j]], q, Data.HUMAN, lv); u.rotation.y = y; u.lag = 1e9; u.worth = .6; u.set_meta("wall", i); live.append(u)
	for i in SPAN.size(): _span(i, y)
	for i in DOORS.size(): _door(i, y)
func _bit(n: String, p: Vector3, y: float, k := 1.0) -> MeshInstance3D: var m := Mats.prop(n); m.add_to_group("state"); main.add_child(m); m.global_transform = Transform3D(Basis(Vector3.UP, y).scaled(Vector3.ONE * k), p); bits.append(m); return m
func _thing(p: Vector3, r: float, t: Variant, call_: Callable, on_: Callable, c := Color(1, .8, .45)) -> void: things.append(main.thing(p, r, t, call_, on_, c))
func _someone() -> Puppet:
	var a := Puppet.new(); a.add_to_group("state"); main.add_child(a); a.setup(Data.body(["woman", "peasant", "peasant2", "woman"].pick_random())); a.be(randf_range(.01, 1.0)); bits.append(a); return a
func _span(i: int, y: float) -> void:
	var a: float = SPAN[i][0]; var L: float = SPAN[i][1] - a; var p := at(a, LINE); p.y = g.y + DECK; var m := _bit("rope_bridge", p, atan2(f.x, f.z)); m.scale.z = L / 9.4; var S := {"m": m, "from": p, "len": L, "who": [], "i": i}; spans.append(S)
	if Game.has("cut%d" % i): _fall(S, 0.0)
	else: for n in 2: var q := _someone(); S.who.append({"p": q, "t": n * .5 + randf() * .2, "v": randf_range(.13, .19)}); q.play("run", randf_range(.7, .9), 0)
	_thing(at(DOORS[i][0], -8.0), 3.4, "Cut the ropes   (nobody else gets across)", func(): cut(i), func(): return on and uncut() and not busy)
func _door(i: int, y: float) -> void:
	var D := {"i": i, "d": float(DOORS[i][0]), "kind": DOORS[i][1], "crew": [], "t": randf_range(3, 5)}; doors.append(D); if Game.has("st_door%d" % i): return
	if D.kind == "": D.kind = "supper" if i == 1 else ["stairs", "cellar", "wait", "late", "lamp"].pick_random()
	else:
		for j in 2: var a := Puppet.new(); a.add_to_group("state"); main.add_child(a); a.setup("arbalest", "crossbow"); a.be(randf_range(.01, 1.0)); a.param("livery", Data.LIVERY[4]); var p := at(D.d + (j - .5) * 1.7, 8.75); a.global_position = Vector3(p.x, g.y + 6.7, p.z); a.rotation.y = atan2(-s.x, -s.z); a.play("idle_xbow", randf_range(.9, 1.1), 0); D.crew.append(a); bits.append(a)
	_thing(at(D.d, 8.0), 3.4, "Break the door in" + ("   (the crossbows are upstairs)" if DOORS[i][1] != "" else ""), func(): knock(D), func(): return on and not busy and not Game.has("st_door%d" % i))

# ------------------------------------------------------------------ what you do about it
func fall(i: int) -> void:
	## there is nobody left to hold it up
	main.world.remove("street%d" % i); Fx.shake(.35)
	for m: MeshInstance3D in heaps[i]:
		if not is_instance_valid(m): continue
		var p := m.global_position; Fx.dust(p, 2.6, 34); Sfx.at("crumble", p, 2, .7); var b := m.global_basis; var tw := m.create_tween(); tw.tween_method(func(k: float): m.global_transform = Transform3D(b * Basis(Vector3.RIGHT, k * 1.35), p + Vector3(0, -k * .35, 0)), 0.0, 1.0, .8).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); tw.tween_interval(14.0); tw.tween_property(m, "global_position:y", p.y - 1.6, 3.0); tw.tween_callback(m.queue_free)
	heaps[i] = []
func cut(i: int) -> void:
	if not uncut(): return
	Game.put("cut%d" % i); main.player.act("slash1", 1.0); var S: Dictionary = spans[i]; Sfx.at("hit_flesh", S.from, 0, .5); for q in S.who: q.v = 1.4  # whoever is on it has just enough time
	Fx.bone(S.from, 8); await get_tree().create_timer(.75, false).timeout; if not on: return
	_fall(S, 1.0); main.director.voice("sc5"); var n := 5
	for k in n: var u := Field.spawn("civ", at(DOORS[i][0] + randf_range(-2, 2), -7.2 - randf()), Data.HUMAN, 20); u.flee = 40.0; u.worth = .5; live.append(u)
	Game.souls += 120; Game.toast.emit("The bridge is down. The rest of them come out by the door.   +120 souls", "soul"); Game.changed.emit(); if live.size() > 0: Field.alert(at(DOORS[i][0], -4), 20.0)
func _fall(S: Dictionary, t: float) -> void:
	for q in S.who: if is_instance_valid(q.p): q.p.visible = false
	S.who = []; var m: MeshInstance3D = S.m; var b := m.global_basis; var k := asin(clampf((DECK + .1) / float(S.len), 0, 1)); var set_ := func(v: float): if is_instance_valid(m): m.global_basis = b * Basis(Vector3.RIGHT, v)
	if t <= 0: set_.call(k); return
	var tw := create_tween(); tw.tween_method(set_, 0.0, k, .9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); tw.tween_callback(func(): Sfx.at("explode", S.from, -6, 1.3); Fx.dust(at(SPAN[S.i][1], LINE), 2.0, 24); Fx.shake(.25))
func knock(D: Dictionary) -> void:
	busy = true; Game.put("st_door%d" % D.i); main.player.act("command", 1.2); await get_tree().create_timer(.35, false).timeout; var p := at(D.d, 8.3); Sfx.at("explode", p, -4, 1.5); Fx.dust(p, 1.2, 22); Fx.shake(.3)
	for i in 5: var m := Mats.prop("crate"); m.add_to_group("state"); main.add_child(m); m.scale = Vector3(.5, .05, .22) * randf_range(.8, 1.3); m.global_position = p + Vector3(0, 1.2, 0); m.rotation = Vector3(randf(), randf(), randf()) * TAU; var to := main.world.ground(p - s * randf_range(.6, 2.6) + f * randf_range(-1.4, 1.4)) as Vector3; var tw := m.create_tween(); tw.tween_property(m, "global_position", to + Vector3(0, .05, 0), randf_range(.35, .6)).set_ease(Tween.EASE_IN); tw.parallel().tween_property(m, "rotation", Vector3(0, randf() * TAU, 0), .5); tw.tween_interval(20.0); tw.tween_callback(m.queue_free)
	busy = false; if not on: return
	match D.kind:
		"bows":
			for a in D.crew: if is_instance_valid(a): a.queue_free()
			D.crew = []; await get_tree().create_timer(.8, false).timeout; _out(D, "xgx"); Game.toast.emit("They have come down to see who it is", "warn")
		"wait": _out(D, "gHg"); Game.toast.emit("They were waiting behind it", "warn")
		"lamp": _out(D, "vcg"); Game.toast.emit("A lamp, and somebody praying", "warn")
		"stairs":
			for i in 4: var u := Field.spawn("civ", at(D.d + randf_range(-1.5, 1.5), 7.4 - randf()), Data.HUMAN, 20); u.flee = 40.0; u.worth = .5; live.append(u)
			Game.toast.emit("They were under the stairs. They had been very quiet.", "quest")
		"late":
			for i in 3: var u := Field.spawn(["guard", "archer", "knight"][i], at(D.d + (i - 1) * 1.5, 7.2), Data.HUMAN, 22); u.worth = 0.0; u.take(1e9, null, {"nb": true})
			Game.toast.emit("Somebody got here before you. They will still do.", "quest")
		"cellar": var n := 260 + 20 * Game.level; Game.souls += n; Sfx.at("chest", p); Fx.soul(p + Vector3.UP, 30); Game.toast.emit("Everything they were going to come back for.   +%d souls" % n, "soul"); main.deep.loot(at(D.d, 6.6), true)
		"supper": _supper(D)
	Game.changed.emit()
func _out(D: Dictionary, L: String) -> void: for i in L.length(): var u := Field.spawn(Data.LETTER[L[i]], at(D.d + (i - (L.length() - 1) * .5) * 1.5, 7.4), Data.HUMAN, 22); u.awake = true; u.worth = .8; live.append(u)
func _supper(D: Dictionary) -> void:
	## there is always one
	var a := Puppet.new(); a.add_to_group("state"); main.add_child(a); a.setup("woman2"); a.global_position = at(D.d, 8.2); a.rotation.y = atan2(-s.x, -s.z); a.play("talk1", .7, .3); bits.append(a); main.director.voice("sc7"); await get_tree().create_timer(8.6, false).timeout
	if not on or not is_instance_valid(a) or main.player.dead: return
	a.play("idle", .8, .4); if main.player.global_position.distance_to(a.global_position) < 9.0: main.player.hp = Game.max_hp(); main.player.ess = Game.max_ess(); Sfx.ui("heal", -3); Game.toast.emit("It is soup. You had forgotten about soup.", "quest")
	main.director.voice("sc8"); Game.gain(30 * Game.level)

# ------------------------------------------------------------------ on the way through
func update(dt: float) -> void:
	var p: Vector3 = main.player.global_position; var o := out_(p)
	if not on:
		if due() and o.x > -34 and o.x < 140 and absf(o.y) < 70 and not main.director.on and main.battle.st == Battle.NONE: build()
		return
	if o.x < -120 or o.x > 230 or absf(o.y) > 170: Game.flags["st_away"] = int(away); clear(); return
	var open_ := uncut(); var here: bool = o.x > 8 and o.x < 90 and absf(o.y) < 24 and not main.player.dead and not main.director.on
	for S in spans:
		for q in S.who:
			if not is_instance_valid(q.p): continue
			q.t += q.v * dt * (1.0 if here else .6); if q.t >= 1.0:
				if q.v > 1.0: q.t = 1.0; q.p.visible = false; continue
				q.t = 0.0; away += 1.0 if S.i == 2 and open_ else 0.0; q.p.be(randf_range(.01, 1.0)); q.p.visible = open_
			var k: float = clampf(q.t, 0, 1); q.p.global_position = (S.from as Vector3) + f * S.len * k + Vector3(0, -1.5 * k * (1 - k) + .03 + absf(sin(k * 40.0)) * .02, 0); q.p.rotation.y = atan2(f.x, f.z)
	if not here: return
	_say("sc1", o.x > 12); _say("sc9", o.x > 19 and not foes().is_empty()); _say("sc2", o.x > 24 and open_); _say("sc3", o.x > 30 and open_); _say("sc4", told.has("sc3") and open_ and o.x > 33); heard = maxf(0.0, heard - dt)
	var F := foes(); for i in 3: if not Game.has("st_wall%d" % i) and not F.any(func(u): return u.has_meta("wall") and u.get_meta("wall") == i): Game.put("st_wall%d" % i); fall(i); Game.gain(12 * Game.level); if i < 2: Game.toast.emit("That is %s of three" % ["one", "two"][i], "quest")
	for D in doors: if not D.crew.is_empty(): _bows(D, dt)
	pot -= dt; if pot <= 0: pot = randf_range(6.0, 10.0); if o.x > 14 and o.x < 84 and absf(o.y) < 9.5: _throw(p)
	if Game.has("camp_street1") and Game.has("camp_street2") and o.x > 71: _done()
func _say(id: String, when: bool) -> void:
	if not when or told.has(id) or heard > 0: return
	told[id] = 1; heard = 7.0; if Game.has("heard_" + id): return
	Game.put("heard_" + id); main.director.voice(id)
func _bows(D: Dictionary, dt: float) -> void:
	## the two on the balcony. The thread shows you where it is going
	D.t -= dt; if D.t > 0: return
	D.t = randf_range(3.6, 5.2); var a: Puppet = D.crew.pick_random(); if not is_instance_valid(a): return
	var from := a.global_position + Vector3(0, 1.5, 0) - s * .5; var A: Array = Field.foes_of(Data.HUMAN).filter(func(u): return u.global_position.distance_to(from) < 27.0 and absf(out_(u.global_position).y) < 8.6); if A.is_empty(): return
	var t: Node3D = main.player if main.player in A and randf() < .5 else A.pick_random(); a.play("xbow", .8, .15, true); Fx.telegraph(main.world.ground(t.global_position), 1.0, .9); await get_tree().create_timer(.85, false).timeout
	if is_instance_valid(a) and is_instance_valid(t) and on: Sfx.at("bow", from, 0, .7); Proj.fire("quarrel", Data.HUMAN, from, t.global_position + Vector3(0, .9, 0), 38.0, Data.dmg("arbalest", 22) * [.5, .8, 1.1][Game.difficulty], null, {"lit": true, "knock": 5.0})
func _throw(p: Vector3) -> void:
	## it was the only thing to hand
	var side := 1.0 if randf() < .5 else -1.0; var o := out_(p + main.player.vel_now * .8); var c := at(o.x, clampf(o.y, -7.4, 7.4)); var from := at(clampf(o.x + randf_range(-3, 3), 20, 76), 9.0 * side); from.y = g.y + 7.2; Fx.telegraph(c, 1.7, 1.25)
	var n := Node3D.new(); n.add_to_group("state"); main.add_child(n); n.global_position = from; main.hud.shout(n, CRIES.pick_random()); n.create_tween().tween_callback(n.queue_free).set_delay(3.2); await get_tree().create_timer(.35, false).timeout; if not on: return
	var kind: String = ["barrel", "crate", "book_cart", "barrel"].pick_random(); var m := Mats.prop(kind); m.add_to_group("state"); main.add_child(m); m.scale = Vector3.ONE * (.62 if kind != "book_cart" else .45); var tw := m.create_tween(); tw.tween_method(func(k: float): m.global_position = from.lerp(c, k) + Vector3(0, sin(k * PI) * 1.4, 0); m.rotation = Vector3(k * 7, k * 3, k * 2), 0.0, 1.0, .9); await tw.finished
	if is_instance_valid(m): m.queue_free()
	Sfx.at("hit_metal" if kind == "barrel" else "crumble", c, 0, .7); Fx.dust(c, 1.4, 16); Field.harm(c, Data.HUMAN, 1.8, Data.dmg("peasant", 22) * [.7, 1.1, 1.5][Game.difficulty], null, {"knock": 4.0, "nb": true})
func _done() -> void:
	Game.flags["st_away"] = int(away); var left := uncut(); Game.put("streets_done", 1 if left else 2); on = false; Game.gain(int(Data.need(Game.level) * .25)); Game.points += 1; Sfx.ui("quest")
	if left: Game.give("ch21"); Game.toast.emit("%d people got away over your head" % away_(), "quest"); main.director.voice("sc10"); await get_tree().create_timer(3.4, false).timeout; main.director.voice("sc6")
	else: Game.souls += 600; Game.toast.emit("%d got away. The rest did not.   +600 souls" % away_(), "soul")
	Game.changed.emit(); for t in things: main.things.erase(t)
	things = []
func clear() -> void:
	on = false; for i in 3: main.world.remove("street%d" % i)
	for t in things: main.things.erase(t)
	for u in live: if is_instance_valid(u) and not u.dead and u.team == Data.HUMAN: u.remove()
	for m in bits: if is_instance_valid(m): m.queue_free()
	live = []; bits = []; spans = []; doors = []; things = []
func markers() -> Array:
	var o := []; if not on: return o
	for D in doors: if not D.crew.is_empty(): o.append({"pos": at(D.d, 8.0), "col": Color(1, .5, .3), "s": 6.0})
	return o
