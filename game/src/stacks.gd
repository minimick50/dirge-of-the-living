class_name Stacks extends Node
## The library under the College, after hours. Nobody in it can be fought, and everybody in it can be avoided.
## The porters have lanterns, and see what is in them. Perpetua Quill has not seen anything for thirty years, and hears all of it.

const ROWS := [13.0, 7.0, 1.0, -5.0, -11.0]
const MID := [17.0, 10.0, 4.0, -2.0, -8.0, -14.2]  # the middle of each aisle, from the door to the desk
const SLOT := 5.2
const EVERY := 32.0  # the clock
const SEE := 7.6
var main: Node; var on := false; var over := false; var rows: Array = []; var folk: Array = []; var vols: Array = []; var tick := 0.0; var ringing := 0.0; var struck_ := 0; var hush := 0.0; var step_t := 0.0; var busy := false; var hand: Node3D; var bob: Node3D; var face: OmniLight3D; var said := 0.0; var fan: ArrayMesh; var quill: Dictionary = {}; var dark := false

func at(x: float, y: float, z: float) -> Vector3: return Vector3(Deep.X0 + x, Deep.Y + y, z)
func ease_() -> float: return 1.0 - .12 * mini(int(Game.flags.get("tries_stacks", 0)), 4) if Game.difficulty < 2 else 1.0
func open_() -> bool: return Game.has("w3") and Game.step >= 10
func found() -> int: return vols.filter(func(v): return v.got).size()
func aisle(z: float) -> int: return ROWS.filter(func(r): return z < r).size()
func tucked() -> bool:
	## standing still, with your back to something. One of the oldest tricks there is
	var p: Player = Game.player; if p.speed_now > .45: return false
	var q := p.global_position - at(0, 0, 0); if absf(q.x) > 11.3 or absf(q.z) > 20.2: return true
	return rows.any(func(r): return absf(q.z - r.z) < 1.55)
func gapx(i: int) -> float: return (int(rows[i].gap) - 2) * SLOT
func place() -> void:
	## round the side of the College, down four steps
	var c: Vector3 = main.where("college") + Vector3(17, 0, -3); var s: Vector2 = main.world.settle(Vector2(c.x, c.z), .9); var p: Vector3 = main.world.at(s.x, s.y); main.places["stacks"] = p; var o: Vector3 = main.where("college") - p; var yaw := atan2(-o.x, -o.z); var head := Mats.prop("stack_steps"); head.add_to_group("state"); main.add_child(head); var b := Vector3(sin(yaw), 0, cos(yaw)); var hp: Vector3 = main.world.ground(p - b * 1.5); head.global_position = hp + Vector3(0, .02, 0); head.rotation.y = yaw; main.world.remove("stk"); main.world.open.erase("stk")
	for q in [[1.35, -.6, .3, 1.7], [-1.35, -.6, .3, 1.7], [0, -1.6, 1.5, 1.0]]: var c2: Vector3 = hp + Vector3(q[0], 0, q[1]).rotated(Vector3.UP, yaw); main.world.add_box(c2.x, c2.z, q[2], q[3], yaw, hp.y + 2.5, "stk")
	var gl := OmniLight3D.new(); gl.light_color = Color(1, .72, .38); gl.light_energy = 1.4; gl.omni_range = 6; gl.distance_fade_enabled = true; gl.distance_fade_begin = 50; gl.add_to_group("state"); main.add_child(gl); gl.global_position = hp + b * -.9 + Vector3.UP * 1.7
	main.thing(p, 3.2, func(): return ["Go down into the library   (your dead will have to wait outside. They rattle)", "Go down into the library", "Go down into the library   (nobody is in)"][int(Game.flags.get("stacks_done", 0))], func(): main.deep.enter("stacks"), func(): return open_() and main.boss_live == "", Color(.5, .75, 1))
func air() -> void: main.atmos.override = Atmos.profile(-1, {"top": Color(.01, .01, .014), "hor": Color(.02, .02, .025), "cloud": Color(.01, .01, .012), "sunc": Color(0, 0, 0), "e": 0.0, "amb": Color(.54, .52, .64), "ae": 2.7, "fog": Color(.045, .05, .08), "fd": .006, "cov": 0.0, "st": 0.0, "au": 0.0, "di": 0.0})

# ------------------------------------------------------------------ the room
func build() -> void:
	var D: Deep = main.deep; var W: World = main.world; on = true; over = Game.has("stacks_done"); rows.clear(); folk.clear(); vols.clear(); quill = {}; busy = false; tick = EVERY * .45; ringing = 0.0; hush = 0.0; D.goal = "stacks"; D.rooms[0]["mid"] = at(0, 0, 0); D.start_at = at(0, 0, 19.6)
	_put("stacks", at(0, 0, 0)); W.add_box(Deep.X0, 22.6, 14, .9, 0, Deep.Y + 12, "deep"); W.add_box(Deep.X0, -22.4, 14, 1.3, 0, Deep.Y + 12, "deep"); for s in [-1, 1]: W.add_box(Deep.X0 + s * 13.7, 0, .95, 23, 0, Deep.Y + 12, "deep")
	for i in ROWS.size():
		var side := -1.0 if i % 2 else 1.0; var shut := i in [1, 3] and not over; var r := {"i": i, "z": ROWS[i], "side": side, "gap": -1 if shut else [3, 0, 1, 4, 2][i], "dir": 1, "u": {}, "busy": false}
		for s in 5: if s != r.gap: r.u[s] = _put("stack_unit", at((s - 2) * SLOT, 0, r.z), PI * (randi() % 2))
		var w := _put("stack_helm", at(side * 12.1, 0, r.z + 1.0)); r["w"] = w; W.add_circle(w.global_position.x, w.global_position.z, .3, Deep.Y + 1.5, "deep"); rows.append(r); _wall(r, r.u.keys()); D.thing(w.global_position + Vector3(-side * .5, 0, .6), 1.9, func(): return "Turn the wheel   (it is not a quiet wheel)" if ringing <= 0 else "Turn the wheel, while the clock is striking", func(): turn(r), func(): return not r.busy and not busy, Color(.8, .7, .5))
	for x in [-5.6, 5.6]: _put("stack_table", at(x, 0, 17.6), 0.0); W.add_box(Deep.X0 + x, 17.6, 2.2, 1.1, 0, Deep.Y + .9, "deep"); D.glow(at(x, 1.7, 17.6), Color(.5, 1, .6), 1.0, 7)
	_put("stack_desk", at(0, 0, -17.6)); W.add_box(Deep.X0, -17.6, 2.4, .65, 0, Deep.Y + 1.1, "deep"); D.glow(at(0, 3.4, -15.8), Color(1, .8, .5), .9, 9); D.glow(at(0, 2.0, 20.5), Color(.6, .72, .95), .8, 7)
	for q in [[-12.7, 4.6, PI / 2], [12.7, -8.8, -PI / 2], [-12.7, -13.5, PI / 2]]: _put("stack_ladder", at(q[0], 0, q[1]), q[2])
	for z in [17.0, 7.0, -3.0, -14.0]: _put("stack_light", at(0, 0, z)); D.glow(at(0, 5.2, z), Color(1, .74, .42), 2.1, 18)
	for s in [-1, 1]: D.glow(at(s * 8.6, 7.0, -20.6), Color(.4, .55, 1), 1.6, 12)
	hand = _put("stack_hand", at(0, 9.2, -21.8)); bob = _put("stack_pendulum", at(0, 6.7, -21.55)); face = D.glow(at(0, 9.0, -20.4), Color(1, .84, .55), 1.4, 12)
	D.thing(at(0, 0, 21.0), 2.6, "Go up, and out", func(): D.leave(), func(): return not busy, Color(.6, .72, .95))
	if over:
		if int(Game.flags.stacks_done) == 1:
			var a := _body("quill", at(0, 0, -19.0), 0.0, "cane", ""); a.play("idle", .8, 0); D.thing(at(0, 0, -16.2), 3.0, func(): return "Ask her to read you a name" if Game.time > float(Game.flags.get("read_at", -999.0)) else "\"I have only just sat down.\"", read_name, func(): return Game.time > float(Game.flags.get("read_at", -999.0)), Color(.6, 1, .65))
		return
	fan = _fan(); var L := [[1, randf_range(5, 9)], [randi_range(2, 3), randf_range(-9, 9)], [4, randf_range(-9, -4)]]
	for i in 3:
		var north := randf() < .5; var z: float = ROWS[L[i][0] - 1] - .72 if north else ROWS[L[i][0]] + .72; var p := at(L[i][1] * (-1.0 if i == 0 and randf() < .5 else 1.0), 0, z); var v := {"p": p, "n": _put("stack_volume", p + Vector3(0, .02, .25 if north else -.25) * Vector3(1, 1, 1) + Vector3(0, 0, -.1 if north else .1), 0.0), "got": false}; v["l"] = D.glow(p + Vector3(0, .8, 0), Color(1, .7, .35), .3, 3.4); vols.append(v)
		D.thing(p, 1.8, "Take it down   (one third of the catalogue)", func(): take(v), func(): return not v.got and not busy, Color(1, .8, .4))
	D.thing(at(0, 0, -16.2), 2.8, "Read it", read, func(): return found() == 3 and not busy, Color(1, .8, .4))
	_porter([1], at(-8, 0, MID[1])); _porter([2, 3], at(7, 0, MID[3])); _porter([4, 5], at(-6, 0, MID[4]))
	quill = {"a": _body("quill", at(2, 0, MID[5]), PI, "cane", ""), "q": true, "sp": 1.15, "in": [2, 3, 4, 5], "path": [], "t": 6.0, "st": "", "aw": 0.0}; folk.append(quill)
func _put(k: String, p: Vector3, yaw := 0.0) -> Node3D: var n := Mats.prop(k); main.deep.add_child(n); n.global_position = p; n.rotation.y = yaw; return n
func _body(k: String, p: Vector3, yaw: float, r: String, l: String) -> Puppet: var a := Puppet.new(); main.deep.add_child(a); a.setup(k, r, l); a.global_position = p; a.rotation.y = yaw; a.play("idle", .9, 0); return a
func _wall(r: Dictionary, S: Array) -> void:
	var id := "st%d" % r.i; main.world.remove(id); main.world.open.erase(id); for s in S: main.world.add_box(Deep.X0 + (s - 2) * SLOT, r.z, SLOT * .5, .52, 0, Deep.Y + 3.4, id)
func _fan() -> ArrayMesh:
	## the light of a lantern, drawn on the floor, so that you can see where not to be
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var c := Color(1, .6, .22)
	for i in 12:
		var a := deg_to_rad(-27.0 + i * 4.5); var b := a + deg_to_rad(4.5)
		for k in 4:
			var r0 := SEE * k / 4.0; var r1 := SEE * (k + 1) / 4.0; var P := [Vector3(sin(a) * r0, 0, cos(a) * r0), Vector3(sin(a) * r1, 0, cos(a) * r1), Vector3(sin(b) * r1, 0, cos(b) * r1), Vector3(sin(b) * r0, 0, cos(b) * r0)]; var edge := 1.0 - pow(absf(i - 5.5) / 6.0, 3.0); var A := [.085 * edge * (1.0 - k / 4.4), .085 * edge * (1.0 - (k + 1) / 4.4)]
			for q in [0, 1, 2, 0, 2, 3]: st.set_color(Color(c, A[0] if q in [0, 3] else A[1])); st.add_vertex(P[q])
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.vertex_color_use_as_albedo = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.disable_receive_shadows = true; st.set_material(m); return st.commit()
func _porter(where_: Array, p: Vector3) -> void:
	var a := _body("porter", p, 0.0, "lantern", ""); var s := SpotLight3D.new(); s.light_color = Color(1, .66, .3); s.light_energy = 3.4; s.spot_range = SEE + 3.0; s.spot_angle = 30.0; s.spot_attenuation = .7; s.spot_angle_attenuation = .45; s.shadow_enabled = true; a.add_child(s); s.position = Vector3(0, 1.25, .5); s.rotation = Vector3(-.13, PI, 0)
	var f := MeshInstance3D.new(); f.mesh = fan; f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; a.add_child(f); f.position = Vector3(0, .06, .3); var l := Label3D.new(); l.font = UI.font("Cinzel", 700); l.font_size = 90; l.outline_size = 16; l.pixel_size = .005; l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; a.add_child(l); l.position.y = 2.3
	folk.append({"a": a, "q": false, "sp": 1.5 * ease_(), "in": where_, "path": [], "t": randf_range(.5, 2.0), "st": "", "aw": 0.0, "l": l, "fan": f})
func begin() -> void:
	if over or Game.has("stacks_met"): return
	Game.put("stacks_met"); busy = true; await main.director.after_hours(at(0, 0, -17.6)); busy = false; main.hud.hint("Walk, and they will not hear you. Run, and they will.\nStand still against the shelves, and a lantern will go past you.\nWhen the clock strikes, nobody can hear anything.", 15)

# ------------------------------------------------------------------ noise
func noise(p: Vector3, r: float) -> void:
	if over or busy: return
	if ringing > 0: r *= .22
	Fx.ring(p, r, Color(.55, .68, 1, .5), .8)
	for f in folk:
		var d := Vector2(f.a.global_position.x - p.x, f.a.global_position.z - p.z).length()
		if d < r * (1.35 if f.q else 1.0): _send(f, p, "hark"); f.t = 3.2; _wonder(f)
func _wonder(f: Dictionary) -> void:
	if said > 0: return
	said = 9.0; main.director.voice(["qk1", "qk2", "qk3"].pick_random() if f.q else ["qh1", "qh2"].pick_random())
func turn(r: Dictionary) -> void:
	## a whole length of shelving goes over on its rails, and tells everybody
	if r.busy or busy: return
	var g: int = r.gap; var n: int = (4 if r.side > 0 else 0) if g < 0 else g + int(r.dir)
	if n < 0 or n > 4: r.dir = -r.dir; n = g + int(r.dir)
	if g >= 0: for f in folk: if absf(f.a.global_position.z - r.z) < 1.5 and absf(f.a.global_position.x - Deep.X0 - (g - 2) * SLOT) < 3.4: Game.toast.emit("Somebody is standing in it", "warn"); Sfx.ui("deny", -10); return
	r.busy = true; var u: Node3D = r.u[n]; r.u.erase(n); var to := at((g - 2) * SLOT, 0, r.z) if g >= 0 else at((n - 2) * SLOT + r.side * SLOT, 0, r.z); _wall(r, range(5)); noise(r.w.global_position, 17.0); Sfx.at("crumble", u.global_position, 0, .62); Sfx.at("chest", r.w.global_position, 2, .6)
	Game.player.act("command", 1.0); var tw := main.create_tween().set_parallel(); tw.tween_property(u, "global_position", to, 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT); tw.tween_property(r.w, "rotation:z", r.w.rotation.z + TAU, 2.2); await get_tree().create_timer(2.4, false).timeout
	if not on or not is_instance_valid(u): return
	if g >= 0: r.u[g] = u
	else: u.visible = false
	r.gap = n; r.busy = false; _wall(r, r.u.keys()); Sfx.at("slam", to, -9, .8); Fx.dust(to, 1.6, 8)
func take(v: Dictionary) -> void:
	if v.got or busy: return
	v.got = true; v.n.visible = false; v.l.visible = false; Sfx.at("page", v.p, 2); Game.player.act("cast", 1.1); noise(v.p, 5.0); Game.gain(20 + 5 * Game.level); Game.toast.emit("%d of 3" % found(), "quest"); if found() == 3: main.director.voice("st6")
func rows_ok(a: int, b: int) -> bool:
	for i in range(mini(a, b), maxi(a, b)): if int(rows[i].gap) < 0 or rows[i].busy: return false
	return true
func _send(f: Dictionary, p: Vector3, st: String) -> void:
	## along the aisle, through the gaps, and as far as the first row that is shut
	var P := []; var a := aisle(f.a.global_position.z); var b := aisle(p.z); var d := 1 if b > a else -1
	while a != b:
		var i := a if d > 0 else a - 1; if int(rows[i].gap) < 0 or rows[i].busy: P.append(at(clampf(p.x - Deep.X0, -11.5, 11.5), 0, rows[i].z + 1.4 * d)); f.path = P; f.st = st; return
		var x := gapx(i); P.append(at(x, 0, rows[i].z + 1.5 * d)); P.append(at(x, 0, rows[i].z - 1.5 * d)); a += d
	var q := p; if b == 5 and absf(q.z + 17.6) < 1.6 and absf(q.x - Deep.X0) < 3.0: q.z = -15.6
	if b == 0 and absf(q.z - 17.6) < 1.9: q.z = 15.2
	if st != "" and not f.q: q.z = MID[b]  # he keeps to the middle of the aisle, and holds the lantern up
	P.append(q); f.path = P; f.st = st

# ------------------------------------------------------------------ the running of it
func update(dt: float) -> void:
	if not on: return
	bob.rotation.z = sin(Time.get_ticks_msec() * .0021) * .16; tick += dt; hand.rotation.z = -tick / EVERY * TAU if ringing <= 0 else 0.0
	if ringing > 0:
		ringing -= dt; var k := int((6.6 - ringing) / 1.3); if k > struck_: struck_ = k; Sfx.at("bell", at(0, 8, -18), 7, .62); face.light_energy = 4.5
		tick = 0.0
	elif tick >= EVERY: ringing = 6.6; struck_ = 0; Sfx.at("bell", at(0, 8, -18), 7, .62); face.light_energy = 4.5
	face.light_energy = lerpf(face.light_energy, 1.4, minf(dt * 2.0, 1.0)); said -= dt; if over or busy: return
	var p: Player = Game.player; step_t -= dt
	if p.speed_now > .7 and step_t <= 0: step_t = .42; noise(p.global_position, 10.0 if p.speed_now > 3.5 else 1.7)
	var was := dark; dark = tucked(); if dark != was: p.puppet.param("rim", Color(0, 0, 0, 0) if dark else Fx.rim(.3)); p.puppet.param("dye", Color(.45, .45, .5) if dark else Data.ITEMS[Game.worn.shroud].get("dye", Color(1, 1, 1)))
	for f in folk: _mind(f, dt); if busy: return
func _mind(f: Dictionary, dt: float) -> void:
	var a: Puppet = f.a; var p: Player = Game.player; var to := p.global_position - a.global_position; to.y = 0; var d := to.length(); f.t -= dt
	if f.q:
		if d < .85 or d < 1.8 and p.speed_now > .7 and ringing <= 0: caught(f); return
		if f.st == "hark" and d < 2.4 and f.path.size() == 1 and f.t > 0: f.path.clear()  # close enough to touch. Do not breathe
	else:
		var see: bool = d < (1.5 if dark else SEE) and (d < .9 or absf(angle_difference(a.rotation.y, atan2(to.x, to.z))) < deg_to_rad(28.0)) and main.world.clear(a.global_position + Vector3(0, 1.5, 0), p.global_position + Vector3(0, 1.2, 0), .45)
		f.aw = clampf(f.aw + (dt / (.65 + d * .15) * (1.0 if p.speed_now > .7 else .72) * ease_() if see else -dt * .45), 0, 1); f.l.text = "" if f.aw < .06 else ("?" if f.aw < .62 else "!"); f.l.modulate = Color(1, 1, 1).lerp(Color(1, .25, .12), f.aw)
		if f.aw >= 1.0: caught(f); return
		if see and f.aw > .3: f.path.clear(); f.st = "hark"; f.t = 1.6; a.rotation.y = lerp_angle(a.rotation.y, atan2(to.x, to.z), minf(dt * 2.2, 1.0)); a.play("lantern", 1.0, .25); return
	if f.path.is_empty():
		a.play("talk1" if f.q and f.st == "hark" else "lantern" if f.st == "hark" else "idle", .7, .3); if f.st == "hark" and not f.q: a.rotation.y += sin(Time.get_ticks_msec() * .0016) * dt * .9
		if f.t <= 0: f.st = ""; f.t = randf_range(1.2, 3.4); _send(f, at(randf_range(-10.5, 10.5), 0, MID[(f["in"] as Array).filter(func(q): return rows_ok(aisle(a.global_position.z), q)).pick_random()] + randf_range(-.6, .6)) if (f["in"] as Array).any(func(q): return rows_ok(aisle(a.global_position.z), q)) else a.global_position, "")
		return
	var g: Vector3 = f.path[0] - a.global_position; g.y = 0; var L := g.length(); var sp: float = f.sp * (1.55 if f.st == "hark" else 1.0)
	if L < .15: f.path.pop_front(); return
	a.global_position += g / L * minf(sp * dt, L); a.rotation.y = lerp_angle(a.rotation.y, atan2(g.x, g.z), 1.0 - exp(-dt * 5.0)); a.play("walk", sp / 1.27, .25)
	if f.path.size() > 0 and f.st == "": f.t = 2.0
func caught(f: Dictionary) -> void:
	## nobody is hurt. You are asked to leave
	if busy: return
	busy = true; var p: Player = Game.player; p.control = false; p.vel_now = Vector3.ZERO; var to: Vector3 = p.global_position - f.a.global_position; f.a.rotation.y = atan2(to.x, to.z); f.a.play("talk_angry", 1.0, .2); Sfx.at("deny", p.global_position, -4); if not f.q: f.l.text = "!"
	Game.flags["tries_stacks"] = int(Game.flags.get("tries_stacks", 0)) + 1; main.director.voice("qc2" if f.q else "qc1"); await get_tree().create_timer(2.3, false).timeout; if not on: return
	await main.hud.fade(1, .6).finished; if not on: return
	var G: Array = vols.filter(func(v): return v.got) if Game.difficulty > 1 else []; if not G.is_empty(): var v: Dictionary = G[-1]; v.got = false; v.n.visible = true; v.l.visible = true
	p.global_position = main.deep.start_at; p.yaw = 0.0; p.facing = PI; for q in folk: q.aw = 0.0; q.path.clear(); q.st = ""; q.t = randf_range(.5, 2.0)
	for i in folk.size(): folk[i].a.global_position = [at(-8, 0, MID[1]), at(7, 0, MID[3]), at(-6, 0, MID[4]), at(2, 0, MID[5])][i]; if not folk[i].q: folk[i].l.text = ""; folk[i].sp = 1.5 * ease_()
	Game.toast.emit("They put you out" + (", and put one of the volumes back" if not G.is_empty() else (". They did not look up your sleeve" if found() > 0 else "")), "warn"); main.hud.fade(0, .8); p.control = true; busy = false
func refuse() -> void:
	## there are things one does not do in a library
	if hush > Game.time: return
	hush = Game.time + 3.0; Game.toast.emit("Not in here. They would hear it on the roof", "warn"); Sfx.ui("deny", -12)

# ------------------------------------------------------------------ the catalogue
func read() -> void:
	if busy or over: return
	busy = true; for f in folk: if not f.q: f.a.visible = false
	quill.a.visible = false; var c: int = await main.director.read_out(at(0, 0, -17.6)); over = true; Game.put("stacks_done", c + 1); Game.gain(int(Data.need(Game.level) * .4)); Game.points += 2; Game.toast.emit("+2 skill points", "soul"); for f in folk: f.a.queue_free()
	folk.clear(); if c == 0: Game.give("re17")
	else: _bind()
	busy = false; Sfx.play_music("stacks", 2.0); Game.changed.emit(); Game.save_game(); if c == 0: main.deep.leave()
func _bind() -> void: main.shore.serve("b_quill", "Perpetua Quill", "never needed to look anything up", "", main.deep.near(at(0, 0, -14.5)))
func read_name() -> void:
	## somebody you have lost, if you have lost anybody. She has them all written down
	Game.flags["read_at"] = Game.time + 360.0; Sfx.ui("page", 0); main.director.voice("qr1"); var L: Array = Field.lost.filter(func(l): return l[0].has("id") and not Game.roster.has(l[0]))
	if L.is_empty(): var n := 60 + 12 * Game.level; Game.souls += n; Game.toast.emit("+%d souls" % n, "soul"); Game.changed.emit(); return
	L.sort_custom(func(a, b): return int(a[0].get("kills", 0)) > int(b[0].get("kills", 0))); var e: Dictionary = L[0][0]; Field.lost.erase(L[0]); Game.roster.append(e); Game.toast.emit("%s has remembered the way back" % e.name, "soul"); Game.changed.emit()
func clear() -> void:
	if on and Game.player: Game.player.dress()
	on = false; dark = false
	for i in 5: main.world.remove("st%d" % i); main.world.open.erase("st%d" % i)
	rows.clear(); folk.clear(); vols.clear(); quill = {}
func objective() -> String: return "" if over else (("Find the catalogue   %d of 3" % found() if found() < 3 else "Read it, at the desk under the clock") + ("   The clock is striking" if ringing > 0 else ""))
func markers() -> Array:
	if over: return []
	return [{"pos": at(0, 0, -16.2), "col": Color(1, .8, .4), "s": 8.0}] if found() == 3 else vols.filter(func(v): return not v.got).map(func(v): return {"pos": v.p, "col": Color(1, .8, .4), "s": 6.0})
