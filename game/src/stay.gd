class_name Stay extends Node
## The six who did not run, and the one thing that each of them wanted.

const KEEP := [[true, false], [false, false], [false, false], [true, false], [true, true], [true, false]]  # who is still there afterwards
const PACE := 1.35; const HOT := 60.0
var main: Node; var folk := {}; var on := -1; var t := 0.0; var d := {}; var things := []; var think := 0.0; var den := 0.0

func reset() -> void: folk.clear(); on = -1; d = {}; things.clear()
func done(i: int) -> int: return int(Game.flags.get("sy_%d" % i, 0))
func tally() -> int: return range(6).filter(func(i): return done(i) > 0).size()
func ready_(i: int) -> bool: return Game.step >= int(Data.STAYED[i].step) and (i < 5 or Game.has("w6"))
func home(i: int) -> Vector3: var q: Dictionary = Data.STAYED[i]; return folk[i].at if folk.has(i) else main.where(q.at) + q.off
func title() -> String: return Data.STAYED[on].t
func objective() -> String:
	match on:
		0: return "Walk the round with Abel"
		1: return "Find the three of them.   %d left" % d.get("left", 3)
		2: return "Follow her footprints. Mind where you tread"
		4: return "Take the loaf to Ned, at the barracks, while it is warm"
	return ""

# ------------------------------------------------------------------ where they are
func place() -> void:
	for i in 6:
		var q: Dictionary = Data.STAYED[i]; var c: Vector3 = main.where(q.at) + q.off; if i == 0: c = _round()[0]
		var at: Vector3 = main.director.stage(c, 1.6) if i > 0 else c; main.places["stay%d" % i] = at
		if done(i) == 0 or KEEP[i][done(i) - 1]: _body(i, at)
		if i == 5 and done(i) == 1: _stone(at + Vector3(1.8, 0, .4))
		if done(i) == 0: main.thing(at, 3.4, q.ask, func(): begin(i), func(): return done(i) == 0 and on < 0 and main.raid.on.is_empty() and main.necro.siege.is_empty() and ready_(i) and folk.has(i), Color(1, .86, .6))
	var c4: Vector3 = main.where("barracks") + Vector3(-11, 0, 9); var n: Vector2 = main.world.settle(Vector2(c4.x, c4.z), .9); main.places["ned"] = main.world.at(n.x, n.y)
func _body(i: int, at: Vector3) -> void:
	var q: Dictionary = Data.STAYED[i]; var a := _puppet(q.m, at, q.w, q.idle); a.rotation.y = i * 1.3; folk[i] = {"a": a, "at": at, "k": 0, "way": 1}; if i == 0: a.add_child(_lamp(Color(1, .72, .38)))
	if i == 4: a.add_child(_lamp(Color(1, .6, .3)))
func _puppet(m: String, at: Vector3, w: String, an: String) -> Puppet: var a := Puppet.new(); a.add_to_group("state"); main.add_child(a); a.setup(m, w); a.global_position = at; a.param("rim", Color(1, .8, .55, .12)); a.play(an, .9); a.visible = false; return a
static func _lamp(c: Color) -> OmniLight3D: var l := OmniLight3D.new(); l.light_color = c; l.light_energy = 1.2; l.omni_range = 5.0; l.position = Vector3(.3, 1.2, .5); return l
func _stone(at: Vector3) -> void:
	var m := Mats.prop("grave0"); m.add_to_group("state"); main.add_child(m); m.global_position = main.world.ground(at); m.rotation.y = .4
	main.thing(m.global_position, 2.4, "Read the stone", func(): main.hud.hint("%s.   In small square letters, underneath:  GIVEN BACK." % Game.flags.get("given", "Somebody"), 6))
func _round() -> Array:
	## Abel's way: the road out of the paupers' field, and a good evening for everyone on it
	var best := []; var bd := 1e9; var s: Vector3 = main.where("start")
	for r in main.world.info.roads:
		for p in r: var e := Vector2(p[0] - s.x, p[1] - s.z).length(); if e < bd: bd = e; best = r
	return best.slice(4, 15).map(func(p): return main.world.at(p[0], p[1]))

# ------------------------------------------------------------------ asking
func begin(i: int) -> void:
	var D: Director = main.director; var a: Puppet = folk[i].a; Game.player.dismount(); Game.put("sy_met%d" % i); t = 0.0
	if i == 1: _den(255)
	var S: Dictionary = await D.meet(a)
	match i:
		0: for l in "abc": await D.line(S, "st0" + l)
		1: for l in "abc": await D.line(S, "st1" + l)
		2: await D.line(S, "st2a")
		3: await _interview(S); return
		4: for l in "abc": await D.line(S, "st4" + l)
		5: await _burial(S); return
	await D.close(); on = i; Game.toast.emit(title(), "quest"); call(["_walk", "_hide", "_trail", "", "_bake"][i])
func _end(i: int, c: int) -> void:
	## what it came to
	_clear(); Game.put("sy_%d" % i, c + 1); var q: Dictionary = Data.STAYED[i]; Game.gain(80 + 30 * Game.level)
	if c == 0: Game.give(q.gift)
	elif i == 1: Game.points += 1; Game.toast.emit("You remember how it was to be looked for.   +1 skill point", "soul")
	else: main.shore.serve(q.kind, q.n if i != 4 else "Ned", q.epi, q.trait, main.places["ned"] if i == 4 else folk[i].at)
	if folk.has(i) and not KEEP[i][c]: folk[i].a.queue_free(); folk.erase(i)
	elif folk.has(i): folk[i].a.play(Data.STAYED[i].idle, .9, .4)
	if tally() == 6: main.director.voice("st_all"); Game.points += 2; Game.toast.emit("All six of them.   +2 skill points", "soul")
	Game.changed.emit(); Game.save_game()
func _clear() -> void:
	on = -1; for x in things: main.things.erase(x)
	things.clear(); for k in d.get("rubbish", []): if is_instance_valid(k): k.queue_free()
	d = {}; Game.player.puppet.hold("", "L")
func cancel() -> void:
	## you went somewhere else. They will still be here
	if on < 0: return
	var i := on; _clear(); if folk.has(i): folk[i].a.global_position = folk[i].at; folk[i].a.play(Data.STAYED[i].idle, .9); folk[i].k = 0

func update(dt: float) -> void:
	var p: Vector3 = Game.player.global_position; think -= dt
	if think <= 0:
		think = .5
		for i in folk: var a: Puppet = folk[i].a; var e: float = a.global_position.distance_to(p); a.visible = e < 95 and ready_(i); if a.visible and on != i and e < 14 and (i > 0 or done(0) == 0): var v := p - a.global_position; a.rotation.y = lerp_angle(a.rotation.y, atan2(v.x, v.z), .5)
		if on < 0 and main.raid.on.is_empty(): for i in folk: if folk[i].a.visible and done(i) == 0 and folk[i].at.distance_to(p) < 34: main.life.tip("stay", "Somebody over there is not running away. There is one in every land. You could go and ask why.")
	if folk.has(1) and folk[1].at.distance_to(p) < 34: den -= dt; if den <= 0: den = 1.5; _den(60)
	if on < 0 and done(0) == 1 and folk.has(0) and folk[0].a.visible: _step(dt, true)
	if on < 0: return
	t += dt; if p.distance_to(folk[on].a.global_position if on != 4 else folk[4].at) > 260: cancel(); return
	call(["_walking", "_hiding", "_trailing", "", "_baking"][on], dt, p)

# ------------------------------------------------------------------ the round
func _step(dt: float, free := false) -> bool:
	## one step along the road. true at the end of it
	var F: Dictionary = folk[0]; var a: Puppet = F.a; var R: Array = _path(); var g: Vector3 = R[F.k]; var v := g - a.global_position; v.y = 0
	if v.length() < .4:
		if F.k + F.way < 0 or F.k + F.way >= R.size():
			if not free: return true
			F.way = -F.way
		F.k += F.way; return false
	a.global_position = main.world.ground(a.global_position + v.normalized() * PACE * dt); a.rotation.y = lerp_angle(a.rotation.y, atan2(v.x, v.z), 1.0 - exp(-dt * 5.0)); a.play("walk", .8, .3); return false
var path_ := []
func _path() -> Array:
	if path_.is_empty(): path_ = _round()
	return path_
func _walk() -> void: folk[0].k = 0; folk[0].way = 1; d = {"said": 0, "alone": 0.0}
func _walking(dt: float, p: Vector3) -> void:
	var a: Puppet = folk[0].a
	if a.global_position.distance_to(p) > 9.0:
		if d.alone == 0.0: a.play("idle_staff", .9, .4)
		d.alone += dt; if d.alone > 5.0 and d.alone < 90.0: d.alone = 100.0; main.director.voice("st0g")
		return
	d.alone = 0.0; var end := _step(dt); var far: float = float(folk[0].k) / _path().size()
	if d.said < 3 and far > [.12, .4, .7][d.said]: main.director.voice("st0" + "def"[d.said]); d.said += 1
	if end: await _finish(0, a, ["st0h", "st0i", "st0j"])
func _finish(i: int, a: Puppet, L: Array) -> void:
	## the end of it, and what you say then
	if i == 1: _den(255)
	var D: Director = main.director; on = -1; var S: Dictionary = await D.meet(a)
	for l in L: await D.line(S, l)
	var q: Dictionary = Data.STAYED[i]; var c: int = await D.answer(q.n if i != 4 else "Ned", q.say); await D.part(S, i, c); await D.close(); _end(i, c)

# ------------------------------------------------------------------ hide and seek
func _hide() -> void:
	await main.hud.fade(1, .5).finished; await get_tree().create_timer(.6, false).timeout
	if on != 1: return
	var o: Vector3 = folk[1].at; d = {"left": 3, "kids": [], "rubbish": [], "press": 0.0, "paths": []}; folk[1].a.play("idle", .9); var tr := _tracks(); if tr: tr.reset()
	for i in 3:
		var a := [.7, 2.75, 4.9][i] as float; var r := [19.0, 26.0, 33.0][i] as float; var k: Vector2 = main.world.settle(Vector2(o.x + sin(a) * r, o.z + cos(a) * r), .6); var at: Vector3 = main.world.at(k.x, k.y)
		var g := _puppet("posy", at, "", "cower"); g.scale = Vector3.ONE * [.92, .84, 1.0][i]; g.param("dye", [Color(.55, .75, 1.2), Color(1.1, .55, .5), Color(.6, 1, .6)][i]); g.visible = true; d.rubbish.append(g); d.kids.append({"a": g, "at": at, "got": false})
		var way := []; var side := Vector3(cos(a), 0, -sin(a)); for s in 61: var f := s / 60.0; way.append(o.lerp(at, f) + side * sin(f * PI * 2.0 + i) * 3.4 * sin(f * PI))
		d.paths.append(way); things.append(main.thing(at, 2.6, "Found you", func(): _found(i), func(): return on == 1 and not d.kids[i].got))
	main.hud.fade(0, .8); Game.toast.emit("Somebody has been through the wheat, and lately", "")
func _den(k: int) -> void: var tr := _tracks(); if tr and folk.has(1): tr.press(folk[1].at, 7.5, k)  # where they have been playing all day
func _tracks() -> Tracks: var L: Array = main.world.find_children("*", "Tracks", false, false); return L[0] if not L.is_empty() else null
func _hiding(dt: float, p: Vector3) -> void:
	if not d.has("press"): return
	d.press -= dt; if d.press > 0: return
	d.press = 1.0; var tr := _tracks(); if tr == null: return
	for i in 3: if not d.kids[i].got: for q in d.paths[i]: if q.distance_squared_to(p) < 1600.0: tr.press(q, .42, 26)
func _found(i: int) -> void:
	var k: Dictionary = d.kids[i]; k.got = true; d.left -= 1; var a: Puppet = k.a; a.play("cheer", 1.0, .2); Sfx.ui("ui_click", -6); main.director.voice("st1" + "def"[i]); var o: Vector3 = folk[1].at + Vector3(sin(i * 2.1 + 1.0), 0, cos(i * 2.1 + 1.0)) * 1.8
	var s: Vector3 = a.global_position; var tw := a.create_tween(); tw.tween_interval(1.4); tw.tween_callback(func(): a.rotation.y = atan2(o.x - s.x, o.z - s.z); a.play("run", .9, .2)); tw.tween_method(func(f: float): a.global_position = main.world.ground(s.lerp(o, f)), 0.0, 1.0, s.distance_to(o) / 4.2); tw.tween_callback(func(): a.play("idle", 1.0, .3))
	if d.left == 0: await get_tree().create_timer(3.4, false).timeout; if on == 1: await _finish(1, folk[1].a, ["st1g", "st1h"])

# ------------------------------------------------------------------ nine days behind you
func _trail() -> void:
	var o: Vector3 = folk[2].at; var c := Vector2(main.where("stones").x, main.where("stones").z); var P: Array = [o]; var a := atan2(c.x - o.x, c.y - o.z); d = {"leg": 0, "rubbish": [], "snares": [], "last": "c"}
	for k in 7: a += [.5, -.8, .7, -.5, .9, -.7, .4][k]; var q: Vector3 = P[-1] + Vector3(sin(a), 0, cos(a)) * 19.0; var s: Vector2 = main.world.settle(Vector2(q.x, q.z), 1.4); P.append(main.world.at(s.x, s.y))
	d["P"] = P; var X: Array[Transform3D] = []; d["ends"] = []
	for k in 7:
		var u: Vector3 = P[k]; var v: Vector3 = P[k + 1]; var f := (v - u); f.y = 0; var L := f.length(); f = f.normalized(); var r := Vector3(f.z, 0, -f.x); var bend := 2.6 if k % 2 == 0 else -2.6
		for s in int(L / .62):
			var g := s * .62 / L; var h := g + .02; var q := u.lerp(v, g) + r * (sin(g * PI) * bend + (.13 if s % 2 == 0 else -.13)); var w := u.lerp(v, h) + r * sin(h * PI) * bend; var y := atan2(w.x - q.x, w.z - q.z); var n: Vector2 = main.world.grad(q.x, q.z); var up := Vector3(-n.x, 1, -n.y).normalized(); X.append(Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, y), main.world.ground(q) + Vector3.UP * .035))
		d.ends.append(X.size()); if k > 0: _snare(u.lerp(v, .5) + r * randf_range(-.4, .4))
	var qm := PlaneMesh.new(); qm.size = Vector2(.17, .34); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_texture = Fx.soft; m.albedo_color = Color(Fx.SOUL, .9); m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; qm.material = m
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = qm; mm.instance_count = X.size(); for i in X.size(): mm.set_instance_transform(i, X[i])
	mm.visible_instance_count = d.ends[1]; var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; main.add_child(mi); mi.add_to_group("state"); d.rubbish.append(mi); d["mm"] = mm; _ahead(2)
func _snare(at: Vector3) -> void:
	at = main.world.ground(at); var n := Node3D.new(); n.add_to_group("state"); main.add_child(n); n.global_position = at; var tm := TorusMesh.new(); tm.inner_radius = .3; tm.outer_radius = .345; tm.rings = 18; tm.ring_segments = 6; var m := StandardMaterial3D.new(); m.albedo_color = Color(.5, .4, .26); tm.material = m; var a := MeshInstance3D.new(); a.mesh = tm; a.position.y = .07; n.add_child(a)
	var c := CylinderMesh.new(); c.top_radius = .02; c.bottom_radius = .03; c.height = .7; c.radial_segments = 6; c.material = m; var b := MeshInstance3D.new(); b.mesh = c; b.position = Vector3(.42, .3, 0); b.rotation.z = .35; n.add_child(b); d.rubbish.append(n); d.snares.append({"at": at, "n": n, "set": true})
func _ahead(k: int) -> void:
	## she lets you see her, and then she does not
	var a: Puppet = folk[2].a; Fx.dust(a.global_position); a.global_position = d.P[k]; a.play("idle_guard", .9); var v: Vector3 = Game.player.global_position - a.global_position; a.rotation.y = atan2(v.x, v.z)
func _trailing(_dt: float, p: Vector3) -> void:
	for s in d.snares:
		if s.set and Vector2(s.at.x - p.x, s.at.z - p.z).length() < .75:
			s.set = false; s.n.visible = false; d.last = "b" if d.last == "c" else "c"; main.director.voice("st2" + d.last); Sfx.at("block", s.at, 2); Fx.dust(s.at, 1.0, 20); Fx.shake(.3); Game.player.take(Game.max_hp() * .07, null); Game.player.control = false; Game.player.after(1.1, func(): if not main.director.on: Game.player.control = true)
	var k: int = d.leg
	if k < 6 and Vector2(d.P[k + 1].x - p.x, d.P[k + 1].z - p.z).length() < 7.5:
		d.leg += 1; d.mm.visible_instance_count = d.ends[mini(d.leg + 1, 6)]; _ahead(mini(d.leg + 2, 7)); if d.leg == 4: main.director.voice("st2d")
	elif k == 6 and folk[2].a.global_position.distance_to(p) < 4.5: await _finish(2, folk[2].a, ["st2e", "st2f"])

# ------------------------------------------------------------------ eleven questions, and time for three
func _interview(S: Dictionary) -> void:
	var D: Director = main.director; await D.line(S, "st3a"); var said := []
	for k in 3: await D.line(S, "st3" + "bcd"[k]); said.append(await D.answer(["Does it hurt them?", "What was the first thing that you missed?", "Were you sorry?"][k], Data.BOOK[k].map(func(q): return q[0]), .35))
	await D.line(S, "st3e"); var q: Dictionary = Data.STAYED[3]; var c: int = await D.answer(q.n, q.say); await D.part(S, 3, c); await D.close(); Game.flags["book"] = said; _end(3, c); main.menu.leaf("The Last Book.   The only page", book(c))
func book(c: int) -> String:
	var A: Array = Game.flags.get("book", [0, 0, 0]); var o := "I asked it three questions. I had eleven.\n\n"
	for k in 3: o += Data.BOOK[k][clampi(int(A[k]), 0, 2)][1] + "\n\n"
	return o + ("It is sitting on the step while I write this. It has not moved for an hour. I do not think that it knows how to leave." if c == 0 else "In a different hand, very neat:  It is quite all right. You stop minding about the cold.")

# ------------------------------------------------------------------ while it is warm
func _bake() -> void:
	t = 0.0; d = {"rubbish": []}; var L: Node3D = Game.player.puppet.hold("loaf", "L"); if L: var e := Fx.emitter({"n": 12, "loop": true, "col": Color(1, 1, 1, .25), "speed": .5, "size": .3, "grav": .5, "life": 1.3, "add": false, "grow": true}); L.add_child(e); e.emitting = true
	var n := _puppet("guard", main.places["ned"], "", "knees_idle"); n.visible = true; d.rubbish.append(n); d["ned"] = n; things.append(main.thing(main.places["ned"], 3.2, "Give him the loaf", func(): on = -1; Game.player.puppet.hold("", "L"); _finish(4, n, ["st4e", "st4f", "st4g", "st4h"]), func(): return on == 4))
func warm() -> float: return clampf(1.0 - t / HOT, 0, 1)
func _baking(_dt: float, _p: Vector3) -> void: if t > HOT: main.director.voice("st4d"); Game.toast.emit("It has gone cold. She has another in the oven", "warn"); cancel()

# ------------------------------------------------------------------ two thousand and twelve
func _burial(S: Dictionary) -> void:
	var D: Director = main.director; if not Game.has("sy_asked"): for l in "abc": await D.line(S, "st5" + l)
	else: await D.line(S, "st5c")
	Game.put("sy_asked"); var q: Dictionary = Data.STAYED[5]; var L: Array = Game.roster.filter(func(e): return not e.has("bound")); var c: int = await D.answer(q.n, q.say if not L.is_empty() else q.say.slice(1)); if L.is_empty(): c += 1
	if c == 1: await D.line(S, "st5f"); await D.close(); return
	if c >= 2: await D.part(S, 5, 1); await D.close(); _end(5, 1); return
	L.sort_custom(func(a, b): return int(a.kills) > int(b.kills)); var six := L if L.size() <= 6 else range(6).map(func(i): return L[int(i * (L.size() - 1) / 5.0)])
	var w: int = await D.answer("Which of them?", six.map(func(e): return "%s, who %s.   %s, %d killed" % [e.name, e.epi, Data.UNITS[e.kind].n, int(e.kills)])); var e: Dictionary = six[clampi(w, 0, six.size() - 1)]
	await D.lay_down(S, e); Game.flags["given"] = e.name; Field.dismiss(e); await D.close(); var at: Vector3 = folk[5].at; _stone(at + Vector3(1.8, 0, .4)); Game.put("cmd_bonus", int(Game.flags.get("cmd_bonus", 0)) + 2); Game.toast.emit("The rest of them stand a little straighter.   +2 command", "soul"); _end(5, 0)
func markers() -> Array:
	var o := []; var p: Vector3 = Game.player.global_position
	for i in folk: if done(i) == 0 and on != i and ready_(i) and folk[i].at.distance_to(p) < 110: o.append({"pos": folk[i].at, "col": Color(1, .86, .6), "s": 6.0})
	if on == 0: o.append({"pos": folk[0].a.global_position, "col": Color(1, .86, .6), "s": 8.0})
	elif on == 1 and d.has("kids") and t > 50:
		for k in d.kids: if not k.got: o.append({"pos": k.at, "col": Color(1, .86, .6), "s": 7.0})
	elif on == 2 and d.has("P"): o.append({"pos": d.P[mini(d.leg + 1, 7)], "col": Fx.SOUL, "s": 7.0})
	elif on == 4: o.append({"pos": main.places["ned"], "col": Color(1, .7, .3), "s": 9.0})
	return o
