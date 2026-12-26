class_name Brew extends Node
## Annet Gall, a pot, and whatever you have brought her.

const TINT := [Color(1, 1, 1), Color(1.0, .9, .62), Color(1.0, .62, .6)]; const LOTS := 9; const REGROW := 420.0; const GROW := 300.0; const CAP := 20
var main: Node; var pot: Pot; var near := {}; var where_ := {}; var think := 0.0; var beat := 0.0; var on := {}; var smokes: Array = []; var home := Vector3.ZERO; var yaw := 0.0; var jar: Node3D; var steam: GPUParticles3D; var beds: Array = []; var chat := 30.0; var said := 0.0; var pools: Array = []

# ------------------------------------------------------------------ what you have got
func _d(k: String) -> Dictionary:
	if not Game.flags.has(k): Game.flags[k] = {}
	return Game.flags[k]
func herbs() -> Dictionary: return _d("br_herb")
func belt() -> Dictionary: return _d("br_belt")
func known() -> Dictionary: return _d("br_known")
func found() -> Array:
	if not Game.flags.has("br_seen"): Game.flags["br_seen"] = []
	return Game.flags["br_seen"]
func have(k: String) -> int: return int(herbs().get(k, 0))
func cap() -> int: return CAP + (10 if "re28" in Game.bag else 0)
func held() -> int:
	var n := 0; for k in belt(): n += int(belt()[k])
	return n
func key(k: String, f: int, q: int) -> String: return "%s:%d:%d" % [k, f, q]
func parts(s: String) -> Array: var q := s.split(":"); return [q[0], int(q[1]), int(q[2])]
func ready_() -> String:
	var s: String = Game.flags.get("br_sel", ""); if s != "" and int(belt().get(s, 0)) > 0: return s
	for k in belt(): if int(belt()[k]) > 0: Game.flags["br_sel"] = k; return k
	return ""
func name_(s: String) -> String:
	if s == "": return ""
	var q := parts(s); return "%s, %s" % [Herbal.MAKES[q[0]].n, Herbal.VERB[q[1]]]
func gain_herb(k: String, n: int) -> void:
	herbs()[k] = have(k) + n; if not k in found(): found().append(k); _first(k)
	Game.changed.emit()
func _first(k: String) -> void:
	Game.toast.emit("%s.   %d of %d things that grow" % [Herbal.HERBS[k].n, found().size(), Herbal.HERBS.size()], "quest"); Game.gain(15 + 5 * Game.level); if not Game.has("br_met"): return
	if found().size() % 3 == 0: hint()
func hint() -> void:
	## something that she had forgotten that she knew
	var P := Pot.new(); var L: Array = Herbal.MAKES.keys().filter(func(k): return k != "soup" and not P.clear_at(Vector2(Herbal.MAKES[k].at[0], Herbal.MAKES[k].at[1]))); if L.is_empty(): P.free(); return
	L.sort_custom(func(a, b): return Vector2(Herbal.MAKES[a].at[0], Herbal.MAKES[a].at[1]).length() < Vector2(Herbal.MAKES[b].at[0], Herbal.MAKES[b].at[1]).length()); P.look(Vector2(Herbal.MAKES[L[0]].at[0], Herbal.MAKES[L[0]].at[1]), .2); P.store(); P.free(); Game.toast.emit("Annet Gall has remembered something.   Look in the pot", "soul"); gall("ga10")
func put_by(k: String, f: int, q: int, n: int) -> int:
	var m := mini(n, cap() - held()); if m <= 0: return 0
	belt()[key(k, f, q)] = int(belt().get(key(k, f, q), 0)) + m; if ready_() == "" or k != "soup": Game.flags["br_sel"] = key(k, f, q)
	Game.changed.emit(); return m
func next() -> void:
	var L: Array = belt().keys().filter(func(k): return int(belt()[k]) > 0); if L.is_empty(): Game.toast.emit("You have not got anything in a bottle", "warn"); return
	L.sort(); Game.flags["br_sel"] = L[(L.find(ready_()) + 1) % L.size()]; Sfx.ui("cork", -10); Game.toast.emit(name_(ready_()), ""); Game.changed.emit()

# ------------------------------------------------------------------ the still-room
func reset() -> void: near = {}; on = {}; smokes = []; pools = []; beds = []; jar = null; steam = null
func open_() -> bool: return Game.step > 2
func site() -> Vector3:
	## beside the way out to the Scriptorium, and looking at it
	if home == Vector3.ZERO: home = main.director.stage(main.town.at(43, -9), 6.0); var c: Vector3 = main.town.at(41, 5); yaw = atan2(c.x - home.x, c.z - home.z)
	return home
func lawn() -> Array:
	var q := site() + Basis(Vector3.UP, yaw) * Vector3(-2.4, 0, .8); return [Vector4(q.x, q.z, 9.5, 8.5)]
func place() -> void:
	near = {}; beds = []; main.world.remove("still"); main.world.open.erase("still"); site()
	var B := Basis(Vector3.UP, yaw); _prop("br_still", home, yaw); main.world.add_box(home.x - B.z.x * 1.6, home.z - B.z.z * 1.6, 3.3, 1.2, yaw, home.y + 3.4, "still")
	var p: Vector3 = main.world.ground(home + B * Vector3(0, 0, 1.2)); _prop("br_pot", p, yaw); main.world.add_circle(p.x, p.z, 1.0, p.y + 1.5, "still"); _light(p + Vector3.UP * .5, Color(1, .5, .18), 2.6, 9.0); _light(p + Vector3.UP * 1.9, Fx.SOUL, 1.4, 6.0)
	steam = Fx.emitter({"n": 16, "loop": true, "pic": "smoke", "col": Color(.62, .85, .72, .3), "speed": .7, "size": 1.0, "grav": .6, "life": 2.6, "disc": .5, "add": false, "grow": true}); steam.add_to_group("state"); main.add_child(steam); steam.global_position = p + Vector3.UP * 1.5; steam.emitting = true; steam.visibility_range_end = 80.0
	var j: Vector3 = home + B * Vector3(1.75, 1.18, -.72); jar = _prop("br_jar", j, yaw - .35); _light(j + Vector3.UP * .42 + B.z * .5, Color(1.0, .86, .62), .55, 2.2)
	var gl := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = .215; cy.bottom_radius = .215; cy.height = .46; cy.cap_top = false; cy.cap_bottom = false; var gm := StandardMaterial3D.new(); gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; gm.albedo_color = Color(.4, .85, .5, .1); gm.roughness = .05; gm.metallic_specular = .9; gm.rim_enabled = true; gm.rim = .8; cy.material = gm; gl.mesh = cy; gl.position.y = .3; jar.add_child(gl); var fl := Fx.flame(p + Vector3.UP * .1, .85, main); fl.add_to_group("state")
	main.places["still"] = p; main.thing(p + B.z * 1.7, 2.5, func(): return "Work the pot" if Game.has("br_met") else "Somebody is talking to you.   (There is nobody there)", func(): work(), func(): return open_() and main.necro.siege.is_empty(), Color(.6, 1, .6))
	for i in 6:
		var q: Vector3 = main.world.ground(home + B * Vector3(-4.9 - (i / 3) * 2.3, 0, -1.4 + (i % 3) * 2.2)); beds.append({"p": q, "n": null, "k": ""}); _prop("br_bed", q, yaw + PI / 2); main.thing(q, 1.6, func(): return bed_text(i), func(): bed(i), func(): return open_() and Game.has("br_met"), Color(0, 0, 0, 0))
	_beds()
func _prop(n: String, p: Vector3, y: float, s := 1.0) -> MeshInstance3D: var m := Mats.prop(n); m.add_to_group("state"); m.visibility_range_end = 150.0; main.add_child(m); m.global_transform = Transform3D(Basis(Vector3.UP, y).scaled(Vector3.ONE * s), p); return m
func _light(p: Vector3, c: Color, e: float, r: float) -> void: var l := OmniLight3D.new(); l.light_color = c; l.light_energy = e; l.omni_range = r; l.distance_fade_enabled = true; l.distance_fade_begin = 55; l.distance_fade_length = 15; l.add_to_group("state"); main.add_child(l); l.global_position = p
func work() -> void:
	if main.fight_hold > 0: Game.toast.emit("Not while you are fighting", "warn"); return
	if not Game.has("br_met"):
		await main.director.jar(["ga1", "ga2", "ga3"]); Game.put("br_met"); gain_herb("heather", 3); gain_herb("tallow", 3); gain_herb("moss", 3); Game.toast.emit("She has a few things left over.   Heather, candle ends, widow's caps", "soul"); main.hud.hint("Pick what grows, in every land. It comes back.\nAt the pot, choose what is in it, drop things in, and hold Stir.\nV uses what you have ready. B is for the next one.", 14); Game.save_game(); return
	main.menu.brewing()
func gall(id: String, always := false) -> void:
	if not always and (said > 0 or main.director.on): return
	said = 7.0; main.director.voice(id)
func catching(n: int) -> void: Sfx.ui("fizz", -2); if n == 1 and not Game.has("br_caught"): Game.put("br_caught"); gall("ga8", true)
func can(k: String) -> bool: return have(k) > 0
func drop(P: Pot, k: String) -> bool:
	if not can(k) or P.done or P.put.size() >= Herbal.FULL: Sfx.ui("deny", -10); return false
	herbs()[k] = have(k) - 1; P.add(k); Sfx.ui("grind" if P.ground else "drop", -6, randf_range(.9, 1.1)); return true
func off(P: Pot) -> Array:
	## off the heat, and into whatever there is
	if P.done or P.put.is_empty(): return []
	P.done = true; P.stirring = false; P.store(); var w := P.what(); var k: String = w[0]; var q: int = w[1]; var n := 2 if k == "soup" else 2 + q + int("re28" in Game.bag); var got := put_by(k, P.form, q, n); Sfx.ui("cork", -2); Game.gain((20 + 6 * Game.level) * q)
	if k == "soup": Game.flags["br_soup"] = int(Game.flags.get("br_soup", 0)) + 1; gall("ga6" if int(Game.flags.br_soup) < 2 else "ga7", true); return [k, q, got]
	var first := not known().has(k); var best: int = int(known()[k].q) if not first else 0
	if q >= best: known()[k] = {"ing": P.put.duplicate(true), "q": q}
	if first:
		Game.gain(60 + 25 * Game.level); Game.souls += 80 + 10 * Game.level; Sfx.ui("quest"); Game.toast.emit("%s.   %d of 11" % [Herbal.MAKES[k].n, known().size()], "quest"); var id: String = {"truth": "ga22", "wake": "ga24", "sleep": "ga25"}.get(k, "ga5")
		if known().size() == 5: Game.give("ch41"); id = "ga18"
		elif known().size() == 11: Game.give("re28"); Game.points += 2; id = "ga19"
		gall(id, true)
	elif q == 3 and not Game.has("br_three"): Game.put("br_three"); gall("ga9", true)
	Game.changed.emit(); Game.save_game(); return [k, q, got]
func cost(k: String) -> Dictionary:
	var o := {}
	for q in known()[k].ing: if q[0] != "~": o[q[0]] = int(o.get(q[0], 0)) + 1
	return o
func can_again(k: String) -> bool: return known().has(k) and cost(k).keys().all(func(h): return have(h) >= int(cost(k)[h])) and held() < cap()
func again(k: String, form: int) -> int:
	## the same as last time. She does it with her eyes shut
	if not can_again(k): Sfx.ui("deny", -8); return 0
	var c := cost(k); for h in c: herbs()[h] = have(h) - int(c[h])
	var q: int = int(known()[k].q); var n := put_by(k, form, q, 2 + q + int("re28" in Game.bag)); Sfx.ui("bubble", -4); Sfx.ui("cork", -4); Game.gain(8 + 3 * Game.level); Game.changed.emit(); return n

# ------------------------------------------------------------------ the garden
func plot(i: int) -> Dictionary: return _d("br_beds").get(str(i), {})
func ripe(i: int) -> float: var q := plot(i); return 0.0 if q.is_empty() else (1.0 if float(q.t) > Game.time else clampf((Game.time - float(q.t)) / GROW, 0, 1))
func bed_text(i: int) -> String: var q := plot(i); return "Plant something" if q.is_empty() else ("Pick the %s" % Herbal.HERBS[q.k].n if ripe(i) >= 1 else "%s.   Not yet   (%d%%)" % [Herbal.HERBS[q.k].n, int(ripe(i) * 100)])
func bed(i: int) -> void:
	var q := plot(i)
	if q.is_empty(): main.menu.sow(i); return
	if ripe(i) < 1: Sfx.ui("deny", -12); return
	_d("br_beds").erase(str(i)); main.player.act("cast", 1.1); Sfx.at("pick", beds[i].p, -2); Fx.soul(beds[i].p + Vector3.UP * .5, 10); Game.toast.emit("+4 %s" % Herbal.HERBS[q.k].n, "soul"); gain_herb(q.k, 4); _beds()
func sow(i: int, k: String) -> void:
	if not can(k) or not plot(i).is_empty(): return
	herbs()[k] = have(k) - 1; _d("br_beds")[str(i)] = {"k": k, "t": Game.time}; Sfx.at("dig", beds[i].p, -4); if not Game.has("br_sown"): Game.put("br_sown"); gall("ga13", true)
	_beds(); Game.changed.emit()
func _beds() -> void:
	for i in beds.size():
		var q := plot(i); var b: Dictionary = beds[i]; var k: String = q.get("k", "")
		if b.k != k: if is_instance_valid(b.n): b.n.queue_free()
		if b.k != k: b.k = k; b.n = _prop(Herbal.HERBS[k].p, b.p + Vector3.UP * .16, i * 1.3, .1) if k != "" else null
		if is_instance_valid(b.n): b.n.scale = Vector3.ONE * float(Herbal.HERBS[k].s) * .85 * lerpf(.22, 1.0, ripe(i))

# ------------------------------------------------------------------ what grows by itself
func lots(k: String) -> Array:
	## always in the same places. That is what is so useful about plants
	if where_.has(k): return where_[k]
	var L := []; var r: int = Herbal.HERBS[k].r; var W: World = main.world; var rn := RandomNumberGenerator.new(); rn.seed = absi(k.hash()); where_[k] = L; var P := []
	for R in W.info.roads: for q in R: if W.region_at(q[0], q[1]) == r and Vector2(q[0], q[1]).length() > 190.0: P.append(Vector2(q[0], q[1]))
	for t in 1600:
		if L.size() >= LOTS or P.is_empty(): break
		var o: Vector2 = P[rn.randi() % P.size()]; var a := rn.randf() * TAU; var d := rn.randf_range(7, 46); var v := o + Vector2(sin(a), cos(a)) * d; if W.region_at(v.x, v.y) != r or W.h(v.x, v.y) < 1.2 or W.push(v, .9).distance_squared_to(v) > .001: continue
		if L.any(func(q): return Vector2(q.x - v.x, q.z - v.y).length() < (46.0 if t < 1100 else 24.0)): continue
		var ok := true; for i in range(1, int(d / 2.0) + 1): var q := o.lerp(v, i * 2.0 / d) if i * 2.0 < d else v; if W.grad(q.x, q.y).length() > .7 or W.h(q.x, q.y) < .4: ok = false; break
		if ok: L.append(W.at(v.x, v.y))
	return L
func grown(k: String, i: int) -> bool: var t := float(_d("br_picked").get("%s%d" % [k, i], -1e9)); return Game.time > t + REGROW or t > Game.time  # in another life
func _wild(pp: Vector3) -> void:
	for k in Herbal.HERBS:
		var L := lots(k)
		for i in L.size():
			var id := "%s%d" % [k, i]; var d := Vector2(L[i].x - pp.x, L[i].z - pp.z).length()
			if d < 74.0 and not near.has(id) and grown(k, i): near[id] = _sprig(k, i, L[i])
			elif near.has(id) and (d > 92.0 or not grown(k, i)): _pull(id)
func _sprig(k: String, i: int, p: Vector3) -> Dictionary:
	var H: Dictionary = Herbal.HERBS[k]; var m := Mats.prop(H.p); m.add_to_group("state"); main.add_child(m); m.global_transform = Transform3D(Basis(Vector3.UP, i * 1.7).scaled(Vector3.ONE * float(H.s)), p)
	var e := Fx.emitter({"n": 7, "loop": true, "col": Color(1, .95, .7, .85), "speed": .3, "size": .07, "grav": .35, "life": 1.8, "disc": .6, "turb": .5}); m.add_child(e); e.top_level = true; e.global_position = p + Vector3.UP * .3; e.emitting = true; e.visibility_range_end = 45.0
	return {"n": m, "t": main.thing(p, 2.3, "Pick the %s" % H.n, func(): pick(k, i), func(): return open_(), Color(0, 0, 0, 0)), "p": p, "k": k}
func _pull(id: String) -> void:
	main.things.erase(near[id].t); if is_instance_valid(near[id].n): near[id].n.queue_free()
	near.erase(id)
func pick(k: String, i: int) -> void:
	var id := "%s%d" % [k, i]; if not near.has(id): return
	var p: Vector3 = near[id].p; _d("br_picked")[id] = Game.time; _pull(id); main.player.act("cast", 1.2); Sfx.at("pick", p, -2); Fx.dust(p, .5, 6); var n := 2 + int(randf() < .4) + int(Game.pieces("still") >= 2); Game.toast.emit("+%d %s" % [n, Herbal.HERBS[k].n], ""); gain_herb(k, n); Game.flags["br_plucked"] = int(Game.flags.get("br_plucked", 0)) + 1; if int(Game.flags.br_plucked) == 12: Game.give("sh16")
func markers() -> Array:
	var o := []; var p: Vector3 = main.player.global_position; if not open_(): return o
	if not Game.has("br_met") and home.distance_to(p) < 160.0: o.append({"pos": home, "col": Color(.6, 1, .6), "s": 6.0})
	for id in near: if near[id].p.distance_to(p) < (74.0 if mine("truth") > 0 else 42.0): o.append({"pos": near[id].p, "col": Color(.65, .9, .45), "s": 3.5})
	if mine("truth") > 0: for t in main.things: if t.pos.distance_to(p) < 300.0 and t.on.call(): o.append({"pos": t.pos, "col": Color(.98, .92, .7), "s": 5.0})
	return o

# ------------------------------------------------------------------ and what comes of it
func strong(q: int) -> float: return [.7, .75, 1.0, 1.4][q]
func lasts(q: int) -> float: return [20.0, 26.0, 36.0, 50.0][q] * (1.0 + .1 * Game.rank("brew") + (.4 if "ch41" in Game.bag else 0.0) + (.25 if Game.pieces("still") >= 2 else 0.0))
func mine(k: String) -> float: return float(on[k][1]) if on.has(k) else 0.0
func hidden() -> bool:
	if main.boss_live != "": return false
	if mine("shade") > 0 or mine("sleep") > 0: return true
	var p: Vector3 = main.player.global_position; return smokes.any(func(s): return s.p.distance_to(p) < s.r)
func use() -> void:
	var s := ready_(); var p: Player = main.player; if s == "": Game.toast.emit("You have not got anything in a bottle.   There is a pot in the Paupers' Field", "warn"); Sfx.ui("deny", -10); return
	if p.dead or p.lock_t > 0: return
	var q := parts(s); belt()[s] = int(belt()[s]) - 1; if int(belt()[s]) <= 0: belt().erase(s)
	_d("br_tried")["%s%d" % [q[0], q[1]]] = true
	match q[1]:
		0: drink(q[0], q[2])
		1: throw(q[0], q[2])
		2: pour(q[0], q[2])
	Game.changed.emit()
func _tell(k: String, f: int) -> void: Game.toast.emit("%s.   %s" % [Herbal.MAKES[k].n, Herbal.MAKES[k].d[f]], "")
func drink(k: String, q: int) -> void:
	var p: Player = main.player; var m := strong(q); var c: Color = Herbal.MAKES[k].c; p.act("cast", 1.4); Sfx.at("gulp", p.global_position, 0); if not Game.has("br_drank"): Game.put("br_drank"); p.after(1.5, func(): main.director.voice("ga26"))
	Fx.burst(p.global_position + Vector3.UP * 1.5, {"n": 34, "col": c, "speed": 2.4, "size": .2, "grav": 1.6, "life": 1.0}); Fx.ring(p.global_position, 2.6, c, .6); Fx.light(p.global_position + Vector3.UP * 1.6, c, 4, .8, 8); _tell(k, 0)
	if Game.pieces("still") == 3 and k != "sleep": _dose(k, 1, .5)
	match k:
		"soup": p.heal(Game.max_hp() * .15); return
		"mend": p.heal(Game.max_hp() * .4 * m); on[k] = [14.0, m]
		"wake": p.ess = Game.max_ess(); on[k] = [7.0 + 3.0 * q, m]
		"sleep":
			if p.horse: p.dismount()
			on[k] = [6.0, m]; p.invuln = maxf(p.invuln, 5.0); p.control = false; p.vel_now = Vector3.ZERO; p.tree.active = false; p.puppet.current = ""; p.puppet.play("death_front", 1.0, .15, true); _forget(); p.after(4.0, func(): p.heal(Game.max_hp() * m); p.tree.active = true; p.puppet.current = ""; p.act("rise_prone", 1.6); Fx.rise(p.global_position); Sfx.at("raise", p.global_position); p.control = not main.director.on and not main.menu.open)
		_: on[k] = [lasts(q), m]
	if k == "shade": _forget(); p.puppet.param("rim", Color(.4, .38, .7, .9))
func _forget() -> void: for u in Field.units: if u.team == Data.HUMAN and u.target == main.player: u.target = null; u.awake = false
func throw(k: String, q: int) -> void:
	var p: Player = main.player; var to: Vector3 = p.ground_aim(24.0); p.act("bolt", 1.3); _tell(k, 1)
	p.after(.22, func():
		var h := p.hand(); var d := Vector2(to.x - h.x, to.z - h.z).length(); var t := .32 + d * .034; var b := Proj.fire("vial", p.team, h, to, 10.0, Game.power(), p, {"on_end": func(at: Vector3, _v: Vector3): burst(k, q, at)}); b.vel = Vector3((to.x - h.x) / t, (to.y - h.y) / t + 4.5 * t, (to.z - h.z) / t); b.life = 4.0; if b.body: for m in b.body.find_children("*", "MeshInstance3D", true, false): m.set_instance_shader_parameter("soul", Herbal.MAKES[k].c)
		Sfx.at("swing", h, -4))
func burst(k: String, q: int, at: Vector3) -> void:
	## it breaks, and then there is some of it everywhere
	var m := strong(q); var c: Color = Herbal.MAKES[k].c; var r := 4.6 + .7 * q; var pw := Game.power(); at = main.world.ground(at); var me: Player = main.player; Sfx.at("glass", at, 2); Fx.ring(at, r, c, .7); Fx.dome(at, r * .7, c, .4); Fx.burst(at + Vector3.UP * .4, {"n": 44, "col": c, "speed": 6.0, "size": .26, "grav": -3.0, "life": .9}); Fx.light(at + Vector3.UP, c, 6, .8, 13)
	var L: Array = Field.within(at, Data.UNDEAD, r).filter(func(u): return u is Unit); var small := L.filter(func(u): return not u.def.get("boss", false) and u.champ == "")
	match k:
		"soup": for u in L: u.take(9.0 * pw, me, {"nb": true})
		"mend": pools.append({"k": k, "p": at, "r": r, "t": 8.0, "m": m, "b": 0.0}); for u in Field.allies(): if u.global_position.distance_to(at) < r: u.heal(u.mhp * .4 * m)
		"fury": for u in small: u.charm_away(6.0 + 4.0 * m); u.busy = 0
		"stone":
			for u in L:
				var t := (3.5 + 2.5 * m) * (.25 if u.def.get("boss", false) else 1.0); u.root_t = maxf(u.root_t, t); u.puppet.param("dye", Color(.42, .43, .46)); _undye(u, t)
				if u in small: u.busy = maxf(u.busy, t); u.hit_t = -1; u.puppet.anim.speed_scale = 0.0
		"quick": for u in L: u.take(12.0 * pw * m, me, {"knock": 15.0, "nb": true})
		"shade": smokes.append({"p": at, "r": r + .8, "t": 9.0 + 4.0 * q}); _forget(); _cloud(at, r, c, 9.0 + 4.0 * q)
		"rot": Miasma.at(at, Data.UNDEAD, r, 6.0 + 2.0 * q, {"hurt": 4.0 * pw * m}); for u in L: u.ail(q)
		"fire": Fx.explode(at, r * .6); Sfx.at("fire", at, 2); Field.harm(at, Data.UNDEAD, r, 22.0 * pw * m, me, {"knock": 3.0}); pools.append({"k": k, "p": at, "r": r, "t": 5.0 + q, "m": m, "b": 0.0}); _blaze(at, r, 5.0 + q)
		"frost": for u in L: u.take(14.0 * pw * m, me, {"nb": true, "chill": 6.0}); u.skill_t = maxf(u.skill_t, 6.0); u.hit_t = -1; u.root_t = maxf(u.root_t, (2.5 + 2.0 * m) * (.25 if u.def.get("boss", false) else 1.0)); u.puppet.param("dye", Color(.7, .95, 1.35)); _undye(u, u.root_t + .4)
		"wake": _wake(at, r + 1.5, q)
		"truth": for u in small: u.flee = 5.0 + 3.0 * m; u.fright = maxf(u.fright, 1); u.hit_t = -1; u.busy = 0
		"sleep": for u in small: u.busy = 6.0 + 4.0 * m; u.root_t = u.busy; u.fright = maxf(u.fright, 1); u.hit_t = -1; u.puppet.play("knees_idle", .7, .5); u.awake = false
func _undye(u: Unit, t: float) -> void: var w := u.create_tween(); w.tween_interval(t); w.tween_callback(func(): u.puppet.param("dye", u.def.get("dye", Color(1, 1, 1))))
func _cloud(at: Vector3, r: float, c: Color, t: float) -> void: var e := Fx.emitter({"n": 46, "loop": true, "pic": "smoke", "col": Color(c.r * .3, c.g * .3, c.b * .4, .75), "speed": .4, "size": 3.0, "grav": .1, "add": false, "life": 2.6, "disc": r * .85, "turb": .5, "grow": true}); Field.root.add_child(e); e.global_position = at + Vector3.UP * .7; e.emitting = true; var w := e.create_tween(); w.tween_interval(t); w.tween_callback(func(): e.emitting = false); w.tween_interval(4.0); w.tween_callback(e.queue_free)
func _blaze(at: Vector3, r: float, t: float) -> void:
	var L := []; for i in 5: var a := i * 1.6; var d := r * (0.0 if i == 0 else .6); L.append(Fx.flame(main.world.ground(at + Vector3(sin(a), 0, cos(a)) * d), 1.7 if i == 0 else 1.2, Field.root))
	var e := Fx.emitter({"n": 110, "loop": true, "pic": "flame", "col": Color(1, .15, .012, .95), "col2": Color(.3, .012, .0, 0), "speed": 1.7, "size": 1.7, "grav": 2.6, "life": .8, "disc": r * .85, "add": false, "spread": 14.0}); Field.root.add_child(e); e.global_position = at + Vector3.UP * .2; e.emitting = true; L.append(e); var l := OmniLight3D.new(); l.light_color = Color(1, .45, .12); l.light_energy = 5.0; l.omni_range = r * 2.4; Field.root.add_child(l); l.global_position = at + Vector3.UP * 1.6; L.append(l)
	get_tree().create_timer(t, false).timeout.connect(func(): for q in L: if is_instance_valid(q): q.queue_free())
func _wake(at: Vector3, r: float, q: int) -> void:
	var n := 0
	for c in Field.corpses_in(at, r):
		if c.def.get("boss", false) or c.claimed: continue
		n += 1; var p: Vector3 = c.global_position; var into: String = c.def.get("raise", ""); if into != "" and c.person.has("vid") or into != "" and Game.used() + int(Data.UNITS[into].cost) <= Game.command() and n <= 1 + q: Field.raise(c, true); continue
		c.claimed = true; c.vanish(); var u := Field.spawn("shade", p, Data.UNDEAD, Game.level); u.life = 18.0 + 8.0 * q; Fx.rise(p); Sfx.at("raise", p, -6)
	if n == 0: Game.toast.emit("There was nobody there to wake", "warn")
func pour(k: String, q: int) -> void:
	main.player.act("command", 1.1); Sfx.at("pour", main.player.global_position, 0); _tell(k, 2); _dose(k, q, 1.0)
func _dose(k: String, q: int, part: float) -> void:
	var c: Color = Herbal.MAKES[k].c; var p: Vector3 = main.player.global_position; var m := strong(q) * part; Fx.ring(p, 15.0, c, .9); Fx.sigil(p, 5.0, .5, 1.0, c)
	if k == "sleep":
		var n := Field.reclaim(Game.time - 150.0 - 60.0 * q); var L := Game.roster.slice(-n) if n > 0 else []; for i in L.size(): var u := Field.conscript(L[i], p + Field.spot(i, main.player.facing)); Fx.rise(u.global_position)
		Game.toast.emit("%d of them have come back" % n if n > 0 else "You have not lost anybody lately", "soul" if n > 0 else "warn"); Game.changed.emit(); return
	for u in Field.allies():
		if u.global_position.distance_to(p) > 24.0: continue
		Fx.burst(u.eye(), {"n": 12, "col": c, "speed": 1.8, "size": .18, "grav": 1.2, "life": .9})
		match k:
			"soup": u.heal(u.mhp * .1); if randf() < .25: main.hud.shout(u, "...thank you...")
			"wake": if u.entry.has("id"): u.lived(1 + q)
			_: u.dose[k] = [lasts(q), m]

func update(dt: float) -> void:
	## while any of it lasts
	said -= dt; var p: Player = main.player; for k in on.keys(): on[k][0] -= dt; if on[k][0] <= 0: on.erase(k); if k == "shade": p.puppet.param("rim", Fx.rim(.14))
	for s in smokes: s.t -= dt
	smokes = smokes.filter(func(s): return s.t > 0)
	for u in Field.allies(): for k in u.dose.keys(): u.dose[k][0] -= dt; if u.dose[k][0] <= 0: u.dose.erase(k)
	for o in pools: o.t -= dt; o.b -= dt; if o.b <= 0: o.b = .5; _pool(o)
	pools = pools.filter(func(o): return o.t > 0)
	beat -= dt; if beat <= 0: beat = .5; _half(p)
	if main.deep.on or main.village.on >= 0: return
	think -= dt; if think > 0: return
	think = .8; var pp := p.global_position; if open_(): _wild(pp)
	if home == Vector3.ZERO: return
	if home.distance_to(pp) > 60.0:
		if Game.has("br_met") and not Game.has("br_ma") and p.combat <= 0 and not main.director.on and not Sfx.speaking(): Game.put("br_ma"); main.director.voice("ga23")
		return
	_beds(); if not Game.has("br_met"): if open_() and home.distance_to(pp) < 46.0: main.life.tip("still", "There is a lean-to at the edge of the Paupers' Field, with a pot in it. Somebody over there is saying \"Excuse me.\"")
	chat -= .8; if chat <= 0 and Game.has("br_met") and main.places.still.distance_to(pp) < 11.0 and not Sfx.speaking() and not main.director.on: chat = randf_range(45, 90); gall(["ga14", "ga15", "ga16", "ga17"].pick_random())
func _pool(o: Dictionary) -> void:
	if o.k == "mend": for u in Field.allies(): if u.global_position.distance_to(o.p) < o.r: u.heal(u.mhp * .035 * o.m)
	if o.k == "fire": Field.harm(o.p, Data.UNDEAD, o.r, 5.0 * Game.power() * o.m, main.player, {"nb": true, "dot": true})
func _half(p: Player) -> void:
	## twice a second is often enough for anybody
	var pp := p.global_position; if p.dead: on.clear(); return
	if mine("mend") > 0: p.heal(Game.max_hp() * .014 * mine("mend"))
	if mine("fire") > 0: Field.harm(pp, Data.UNDEAD, 3.6, 5.5 * Game.power() * mine("fire"), p, {"nb": true, "dot": true}); Fx.burst(pp + Vector3.UP * .8, {"n": 9, "pic": "flame", "col": Color(1, .55, .16, .8), "speed": 1.6, "size": .5, "grav": 2.2, "life": .6, "disc": 1.6})
	if mine("frost") > 0: for u in Field.within(pp, Data.UNDEAD, 5.0): if u is Unit: u.curse = maxf(u.curse, 1.2); u.curse_k = maxf(u.curse_k, .1); if randf() < .22 and not u.def.get("boss", false): u.root_t = maxf(u.root_t, .9); Fx.ring(u.global_position, .9, Color(.72, .92, 1.0), .4)
	if mine("rot") > 0 and randf() < .5: for u in Field.within(pp, Data.UNDEAD, 5.5): if u is Unit: u.ail(1)
	for u in Field.allies(): if u.dose.has("mend"): u.heal(u.mhp * .02 * u.dose.mend[1])

# ------------------------------------------------------------------ in the well
func well_ok() -> bool: var s := ready_(); return s != "" and parts(s)[1] == 0
func well(v: int) -> void:
	## only a little
	var s := ready_(); var k: String = parts(s)[0]
	if not Herbal.WELL.has(k):
		Sfx.ui("deny", -8); Game.toast.emit("Not that one. Not in a well", "warn"); if k == "rot": gall("ga21", true)
		return
	belt()[s] = int(belt()[s]) - 1; if int(belt()[s]) <= 0: belt().erase(s)
	Game.flags["vwell_%d" % v] = [main.village.day(v), k]; Sfx.at("pour", main.player.global_position, 0); Game.toast.emit(Herbal.WELL[k], "quest"); if not Game.has("br_well"): Game.put("br_well"); gall("ga20", true)
	Game.changed.emit(); main.village.dosed(k)
func in_well(v: int) -> String: var q: Variant = Game.flags.get("vwell_%d" % v, null); return q[1] if q is Array and int(q[0]) == main.village.day(v) else ""
