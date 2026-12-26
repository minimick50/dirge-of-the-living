class_name Battle extends Node
## The hill before the Dawn Gate. They have the top of it, and a wall at their backs, and they know everybody who is coming up it by name

enum {NONE, DRAWN, JOINED, RESERVE, OVER}
const FRONT := ["ggHggggHgg", "HkHkHk", "xxxxx", "vc"]; const RANK := [17.0, 14.4, 9.6, 7.4]; const GAP := [3.2, 4.4, 6.0, 9.0]; const LAST := "kHkHgg"
var main: Node; var st := NONE; var g: Vector3; var f: Vector3; var s: Vector3; var live: Array = []; var levy: Array = []; var bits: Array = []; var engines: Array = []; var watch: Array = []
var t := 0.0; var fly := 9.0; var full := 1; var lv := 21; var front := 47.0; var marshal: Unit; var drum: MeshInstance3D; var cool := 0.0; var busy := false

func place() -> void:
	g = main.where("gate"); f = main.wdir(); s = Vector3(-f.z, 0, f.x); st = NONE; live = []; levy = []; bits = []; engines = []; watch = []; drum = null; busy = false; cool = 0.0; if Game.has("gate"): _drum()
	main.thing(at(55, -4.5), 3.6, "Beat the drum   (they will walk when you do)", func(): join(), func(): return st == DRAWN and not busy, Color(.4, 1, .75))
	main.thing(at(55, -4.5), 3.6, func(): return "Fight for this hill the way you should have" if not Game.has("field_done") else "Fight for this hill again", func(): begin(), func(): return st == NONE and Game.has("gate") and quiet() and Game.time > float(Game.flags.get("field_at", -1e9)) + 600.0, Color(.4, 1, .75))
func at(d: float, k: float) -> Vector3: var q := g + f * d + s * k; return main.world.at(q.x, q.z)
func out_(p: Vector3) -> Vector2: var q := p - g; return Vector2(q.dot(f), q.dot(s))
func quiet() -> bool: return main.boss_live == "" and main.raid.on.is_empty() and main.necro.siege.is_empty() and not main.deep.on and not main.dying and not main.director.on and not main.player.dead
func foes() -> Array: return live.filter(func(u): return is_instance_valid(u) and not u.dead and not u.gone and u.team == Data.HUMAN)
func due() -> bool: return main.quest.step().id == "gate" and not Game.has("camp_gate1")

# ------------------------------------------------------------------ drawing up
func begin() -> void:
	if st != NONE or busy: return
	busy = true; main.menu.close(); main.player.dismount(); main.player.control = false; await main.hud.fade(1, .6).finished; main.stand_down(); main.life.evt = 1e9; main.patrol = 1e9; lv = 21 if not Game.has("gate") else clampi(Game.level - 1, 21, 40); t = 0.0; fly = 12.0; front = 47.0; marshal = null; st = DRAWN; var tries := int(Game.flags.get("tries_field", 0)); _works(); main.player.global_position = at(59, 0); main.player.yaw = atan2(f.x, f.z); main.player.facing = main.player.yaw + PI; Field.rally(); Field.muster(main.player.global_position)
	for r in FRONT.size():
		var L: String = FRONT[r]; if tries >= 2 and r < 2: L = L.substr(0, L.length() - mini(tries, 4))
		for i in L.length(): var u := _man(L[i], at(RANK[r], (i - (L.length() - 1) * .5) * GAP[r])); u.lag = 1e9
	for e in engines: for i in 2: var u := _man("qp"[i], e.at + s * (3.4 if i else -3.4)); u.lag = 1e9; e.crew.append(u)
	full = foes().size()
	for i in 18 + mini(tries, 4) * 2: var u := Field.spawn("shade", at(front + (i / 9) * 2.2, ((i % 9) - 4) * 3.1 + (i / 9 % 2) * 1.5), Data.UNDEAD, Game.level); u.temp = true; u.life = 0.0; u.mhp *= 2.4; u.hp = u.mhp; u.puppet.param("livery", Color(.16, .5, .4)); u.puppet.param("rim", Fx.rim(.3)); u.set_meta("k", ((i % 9) - 4) * 3.1 + (i / 9 % 2) * 1.5); u.set_meta("r", (i / 9) * 2.2); u.post = u.global_position; u.rotation.y = atan2(-f.x, -f.z); levy.append(u)
	if not Game.has("bt_met"): Game.put("bt_met"); await main.director.field()
	main.player.control = true; main.hud.fade(0, 1.0); busy = false; if st != DRAWN: return
	main.hud.banner("The Dawn Gate", "Everybody they have left", "They will not come down. You will have to go up", 4.0); main.hud.hint("Beat the drum when you are ready, and the dead you did not know you had will walk with you.\nThe engines do not stop until somebody stops them. Kill the crew, and turn one round.", 12)
func _man(l: String, p: Vector3) -> Unit:
	var q: Vector2 = main.world.settle(Vector2(p.x, p.z), .7); var u := Field.spawn(Data.LETTER.get(l, l), main.world.at(q.x, q.y), Data.HUMAN, lv); u.rotation.y = atan2(f.x, f.z); u.worth = .35; u.mhp *= .85; u.hp = u.mhp; live.append(u); return u
func _bit(n: String, p: Vector3, y: float, k := 1.0) -> MeshInstance3D: var m := Mats.prop(n); m.add_to_group("state"); main.add_child(m); m.global_transform = Transform3D(Basis(Vector3.UP, y).scaled(Vector3.ONE * k), p); bits.append(m); return m
func _works() -> void:
	## what they have had time to put up
	var W: World = main.world; W.open.erase("field"); var y := atan2(f.x, f.z)
	for k in [-21.0, -15.6, -9.6, 9.6, 15.6, 21.0]: var p := at(21.5 + absf(k) * .05, k); _bit("stakes", p, y, 1.1); W.add_box(p.x, p.z, 1.8, .5, y, p.y + 1.3, "field")
	for i in 5: var p := at(11.2, (i - 2) * 6.0); _bit("pavise", p, y); W.add_box(p.x, p.z, .75, .3, y, p.y + 1.7, "field")
	for k in [-24.0, -8.0, 8.0, 24.0]: _bit("banner_pole", at(18.6, k), y)
	_drum()
	for k in [-24.0, 24.0]:
		var p := at(8.6, k); var e := {"at": p, "yaw": y + PI, "body": _bit("trebuchet", p, y + PI, .92), "arm": _bit("treb_arm", p, y + PI, .92), "crew": [], "ours": false, "t": randf_range(6, 9), "k": 0.0}; engines.append(e); W.add_box(p.x, p.z, 2.3, 4.4, y, p.y + 6.0, "field"); _cock(e, 0.0)
		e["thing"] = main.thing(p, 6.2, "Turn it round", func(): turn(e), func(): return st in [JOINED, RESERVE] and not e.ours and manned(e) == 0, Color(1, .7, .35))
	for i in 10:
		var k := (18.0 + (i / 2) * 3.3) * (1 if i % 2 else -1); var a := Puppet.new(); a.add_to_group("state"); main.add_child(a); a.setup("guard", "", "bow"); a.param("livery", Data.LIVERY[4]); var q := g + s * k + f * (-.9 - (absf(k) * absf(k)) / 236.0); a.global_position = Vector3(q.x, g.y + 11.0, q.z); a.rotation.y = y; a.play("idle_bow", randf_range(.9, 1.1), 0); watch.append(a)
func _drum() -> void:
	## it stays where it was left
	if drum and is_instance_valid(drum): return
	drum = Mats.prop("war_drum"); drum.add_to_group("state"); main.add_child(drum); drum.global_position = at(55, -4.5); if not main.world.marks.has("drum"): main.world.add_circle(drum.global_position.x, drum.global_position.z, 1.3, drum.global_position.y + 2.1, "drum")
func manned(e: Dictionary) -> int: return e.crew.filter(func(u): return is_instance_valid(u) and not u.dead).size()
func _cock(e: Dictionary, k: float) -> void: e.k = k; (e.arm as Node3D).global_transform = Transform3D(Basis(Vector3.UP, e.yaw).scaled(Vector3.ONE * .92) * Basis(Vector3.RIGHT, -k * 2.15), e.at + Vector3(0, 5.75, 0))

# ------------------------------------------------------------------ the fighting of it
func join() -> void:
	if st != DRAWN: return
	st = JOINED; t = 0.0; fly = 5.0; main.player.act("command", .9)
	for i in 3: get_tree().create_timer(i * .75, false).timeout.connect(_boom)
	main.director.voice("bt7")
	for u in foes(): if u.kind == "arbalest": u.awake = true
func _boom() -> void: if drum and is_instance_valid(drum): Sfx.at("slam", drum.global_position, 4, .55); Fx.ring(drum.global_position, 9.0, Fx.SOUL, .7); Fx.shake(.35)
func turn(e: Dictionary) -> void:
	## it was very well made
	e.ours = true; e.t = 3.0; Sfx.at("quake", e.at, -4, 1.4); Fx.dust(e.at, 4.0, 30); main.player.act("command", 1.2); main.director.voice("bt11"); var y: float = e.yaw; var tw := create_tween(); tw.tween_method(func(k: float): if is_instance_valid(e.body): e.yaw = y + PI * k; (e.body as Node3D).global_transform = Transform3D(Basis(Vector3.UP, e.yaw).scaled(Vector3.ONE * .92), e.at); _cock(e, 0.0), 0.0, 1.0, 1.8).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	Fx.sigil(e.at, 5.0, .6, 2.0); Game.gain(10 * Game.level)
func update(dt: float) -> void:
	cool -= dt; var p: Vector3 = main.player.global_position; var o := out_(p)
	if st == NONE:
		if cool <= 0 and not busy and due() and o.x > 3 and o.x < 66 and absf(o.y) < 46 and quiet() and Game.has("a_dawn"): begin()
		return
	if busy or main.director.on: return
	main.patrol = 1e9; main.life.evt = 1e9; t += dt
	if st == OVER: return
	if absf(o.y) > 100 or o.x > 118 or o.x < -30: over(); return
	var F := foes(); if st == DRAWN: if F.any(func(u): return u.awake or u.hp < u.mhp): join()
	if st == DRAWN: return
	main.fight_hold = maxf(main.fight_hold, 2.0); front = maxf(9.0, front - dt * 1.75)
	for u in levy: if is_instance_valid(u) and not u.dead: u.post = at(front + float(u.get_meta("r")), float(u.get_meta("k")))
	for e in engines: _work(e, dt, F)
	fly -= dt; if fly <= 0: fly = randf_range(9.5, 13.0); _volley()
	if st == JOINED and (F.size() <= full * .36 or t > 150.0): _reserve()
	elif st == RESERVE:
		if F.is_empty(): _won(); return
		if int(t * 2) != int((t - dt) * 2): for u in F: if not u.ok(u.target) and u.route.is_empty(): u.lag = 0.0; u.awake = true; u.march = u.def.spd * .8; u.route = [p]
func _near(p: Vector3, team: int) -> Vector3:
	## the thick of them, seen from here
	var A: Array = Field.foes_of(team).filter(func(u): var o := out_(u.global_position); return o.x > 6 and o.x < 74 and absf(o.y) < 44); if A.is_empty(): return Vector3.INF
	var b := Vector3.INF; var bn := -1.0
	for i in 6: var u: Node3D = A.pick_random(); var n: float = Field.within(u.global_position, team, 4.0).size() + randf() + (1.2 if u == main.player else 0.0); if n > bn and u.global_position.distance_to(p) > 9.0: bn = n; b = u.global_position + (u.vel_now * .8 if u.get("vel_now") != null else Vector3.ZERO)
	return b
func _volley() -> void:
	var c := _near(at(0, 0), Data.HUMAN); if c == Vector3.INF: return
	c = main.world.ground(c); Fx.telegraph(c, 4.4, 1.5); Sfx.at("order", c, -6, .8); for a in watch: if is_instance_valid(a): a.play("bow", randf_range(.85, 1.0), .15, true)
	await get_tree().create_timer(.75, false).timeout; if not st in [JOINED, RESERVE]: return
	Sfx.at("bow", at(6, 0), 6, .8); var d: float = Data.dmg("archer", lv) * [.24, .38, .55][Game.difficulty]
	for i in 16:
		var a: Vector3 = watch[i % watch.size()].global_position + Vector3(randf_range(-1.2, 1.2), 1.5, 0); var b := c + Vector3(randf_range(-3.8, 3.8), 0, randf_range(-3.8, 3.8)); Proj.fire("arrow", Data.HUMAN, a, main.world.ground(b), a.distance_to(b) / .8, d, null, {"lit": true})
func _work(e: Dictionary, dt: float, F: Array) -> void:
	if not is_instance_valid(e.arm): return
	if e.k > 0: _cock(e, maxf(0.0, e.k - dt * .16)); return
	if not e.ours and manned(e) == 0: return
	e.t -= dt; if e.t > 0: return
	var team: int = Data.UNDEAD if e.ours else Data.HUMAN; e.t = randf_range(5.5, 8.0) if e.ours else randf_range(5.5, 8.5); var c := _near(e.at, team); if c == Vector3.INF or (e.ours and F.is_empty()): return
	c = main.world.ground(c); Fx.telegraph(c, 3.8, 2.1, Fx.SOUL if e.ours else Color(1.0, .3, .12)); var up_: Vector3 = e.at + Vector3(0, 12.5, 0); Sfx.at("whine", e.at, -8, .5)
	var tw := create_tween(); tw.tween_method(func(k: float): if is_instance_valid(e.arm): _cock(e, k), 0.0, 1.0, .38).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	await tw.finished; if not is_instance_valid(e.arm) or st == NONE: return
	var b := Mats.prop("boulder"); b.add_to_group("state"); main.add_child(b); b.global_position = up_; if e.ours: var em := Fx.emitter({"n": 26, "loop": true, "pic": "wisp", "col": Color(Fx.SOUL, .8), "speed": .6, "size": .9, "grav": .4, "life": .8, "r": .5}); b.add_child(em); em.emitting = true
	var fl := create_tween(); fl.tween_method(func(k: float): if is_instance_valid(b): b.global_position = up_.lerp(c, k) + Vector3(0, sin(k * PI) * 13.0, 0); b.rotation = Vector3(k * 9, k * 4, 0), 0.0, 1.0, 1.7)
	await fl.finished; if is_instance_valid(b): b.queue_free()
	Fx.dust(c, 3.6, 34); Fx.shake(clampf(1.1 - c.distance_to(main.player.global_position) / 40.0, 0, .6)); Sfx.at("explode", c, 0, .7); if st == NONE: return
	Field.harm(c, team, 3.8, Data.dmg("knight", lv) * [.8, 1.15, 1.5][Game.difficulty] if not e.ours else Data.dmg("knight", Game.level) * 2.4, main.player if e.ours else null, {"knock": 9.0, "nb": true})
func _reserve() -> void:
	st = RESERVE; Sfx.ui("horn", 3); main.director.voice("bt8"); var p: Vector3 = main.player.global_position; var L := LAST.substr(0, LAST.length() - mini(int(Game.flags.get("tries_field", 0)) + 1 - Game.difficulty, 3))
	for i in [2, 3, 4][Game.difficulty]: var u := _man("r", at(7.0 + (i / 2) * 3.0, 43.0 * (1 if i % 2 else -1))); _send(u, p)
	marshal = _man("marshal", at(8, 36)); marshal.make_elite("Marshal Oda Renn", "holy"); _send(marshal, p)
	for i in L.length(): var u := _man(L[i], at(6.0 + (i % 2) * 2.2, 38.0 + i * 1.5)); _send(u, p)
	Game.toast.emit("The reserves are coming along the wall", "warn"); get_tree().create_timer(9.0, false).timeout.connect(func(): if st == RESERVE and is_instance_valid(marshal) and not marshal.dead: main.director.voice("bt9"))
func _send(u: Unit, p: Vector3) -> void: u.awake = true; u.march = u.def.spd * .95; u.route = [at(15, out_(u.global_position).y * .5), p]
func _won() -> void:
	st = OVER; busy = true; var first := not Game.has("field_done"); main.director.voice("bt10"); Sfx.ui("bell", -4); await get_tree().create_timer(3.6, false).timeout
	while not quiet(): await get_tree().create_timer(.5, false).timeout  # it was won, whoever was still standing up to see it
	if first:
		var c: int = await main.director.field_end(); Game.put("field_done", c + 1); Game.gain(int(Data.need(Game.level) * .4)); Game.points += 2; Game.toast.emit("+2 skill points", "soul")
		if c == 0: Game.give("re18")
		else: main.shore.serve("b_marshal", "Marshal Oda Renn", "stood on the hill until it was over", "", main.player.global_position + f * 2.0)
	Game.flags["fields"] = int(Game.flags.get("fields", 0)) + 1; Game.flags["field_at"] = Game.time; Game.flags.erase("tries_field"); var pay := 300 + 40 * lv; Game.souls += pay; Game.toast.emit("The hill is yours.   +%d souls" % pay, "soul")
	for u in levy: if is_instance_valid(u) and not u.dead: u.create_tween().tween_callback(func(): if not u.dead: u.crumble()).set_delay(randf_range(.5, 4.0))
	levy = []; busy = false; var gate: bool = Game.has("camp_gate1"); if not gate: Game.put("camp_gate1"); Game.put("camp_dh0")  # the picket on the road had been called in
	_clear(); if not gate: main.cleared("gate1", main.camps["gate1"].info)
	Game.changed.emit(); Game.save_game()
func over() -> void:
	## it is still their hill
	if st == NONE or st == OVER: return
	if st in [JOINED, RESERVE]: Game.flags["tries_field"] = int(Game.flags.get("tries_field", 0)) + 1
	for u in live + levy: if is_instance_valid(u) and not u.dead: u.remove()
	_clear(); cool = 4.0; Game.toast.emit("It is still their hill.", "quest")
func _clear() -> void:
	st = NONE; live = []; levy = []; main.world.remove("field"); main.life.evt = randf_range(75, 150); main.patrol = 30.0; for e in engines: main.things.erase(e["thing"])
	for m in bits + watch: if is_instance_valid(m): m.queue_free()
	bits = []; watch = []; engines = []; marshal = null
func markers() -> Array:
	var o := []; if st == DRAWN: o.append({"pos": at(55, -4.5), "col": Color(.4, 1, .75), "s": 7.0})
	if st in [JOINED, RESERVE]:
		for e in engines: if not e.ours: o.append({"pos": e.at, "col": Color(1, .6, .25), "s": 6.0})
		var F := foes(); if F.size() <= 6: for u in F: o.append({"pos": u.global_position, "col": Color(.95, .36, .26), "s": 5.0})
	return o
