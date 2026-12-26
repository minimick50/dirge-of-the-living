class_name Nave extends Node
## The cathedral, and a service that has never once been missed.
## Six great windows lend the precentor their light. Break them, and she has only the singing.

const BAY := [-15.0, 5.0, 25.0]
const PIERS := [-30, -20, -10, 0, 10, 20, 30]
var main: Node; var on := false; var win: Array = []; var choir: Array = []; var od: Boss; var t := 0.0; var guard: Array = []; var vault: Array = []; var over := false; var lost := false; var ease := 1.0  # they tire too, if you keep coming back

func at(x: float, y: float, z: float) -> Vector3: return Vector3(Deep.X0 + x, Deep.Y + y, z - 3.0)
func lit() -> int: return win.filter(func(w): return w.lit).size()
func open_() -> bool: return Game.step >= 17
func place() -> void:
	## a side door, by the great ones
	var d: Vector3 = main.wdir(); var c: Vector3 = main.where("flame") + Vector3(-d.z, 0, d.x) * 9.0; var s: Vector2 = main.world.settle(Vector2(c.x, c.z), .8); var p: Vector3 = main.world.at(s.x, s.y); main.places["nave"] = p
	main.thing(p, 3.4, func(): return "Go into the cathedral" if Game.has("nave_done") else "Go into the cathedral   (there is singing)", func(): main.deep.enter("nave"), func(): return open_() and main.boss_live == "", Color(1, .86, .6))
func air() -> void: main.atmos.override = Atmos.profile(-1, {"top": Color(.01, .01, .014), "hor": Color(.02, .02, .025), "cloud": Color(.01, .01, .012), "sunc": Color(0, 0, 0), "e": 0.0, "amb": Color(.62, .55, .48).lerp(Color(.26, .32, .5), 1.0 - lit() / 6.0), "ae": 1.7, "fog": Color(.11, .09, .06).lerp(Color(.03, .04, .06), 1.0 - lit() / 6.0), "fd": .009, "cov": 0.0, "st": 0.0, "au": 0.0, "di": 0.0})

# ------------------------------------------------------------------ the building
func build() -> void:
	var D: Deep = main.deep; var W: World = main.world; on = true; over = Game.has("nave_done"); win.clear(); choir.clear(); guard.clear(); vault.clear(); od = null; D.goal = "nave"; D.rooms[0]["mid"] = at(0, 0, 0); D.start_at = at(0, 0, 23)
	var m := Mats.prop("nave"); D.add_child(m); m.global_position = at(0, 0, 0)
	for s in [-1, 1]:
		W.add_box(Deep.X0 + s * 15.4, -3, .9, 37, 0, Deep.Y + 12, "deep"); for z in PIERS: W.add_circle(Deep.X0 + s * 7.2, z - 3, 1.15, Deep.Y + 9, "deep")
		W.add_box(Deep.X0 + s * 5.0, -26.5, 1.6, 4.9, 0, Deep.Y + 2.2, "deep")
		for z in BAY: _window(s, z)
	W.add_box(Deep.X0, -39.5, 15, 1.6, 0, Deep.Y + 12, "deep"); W.add_box(Deep.X0, -34.6, 6.9, 3.9, 0, Deep.Y + 2, "deep"); W.add_box(Deep.X0, 29.0, 15, 3.6, 0, Deep.Y + 5, "deep")
	for z in [-13.0, 0.0, 12.0]: var r := Mats.prop("nave_ring"); D.add_child(r); r.global_position = at(0, 0, z); D.glow(at(0, 7.6, z), Color(1, .74, .42), 1.6, 15)
	for z in [-22.0, -4.0, 16.0]: vault.append(D.glow(at(0, 15.5, z), Color(1, .84, .6), 1.5, 17))
	D.glow(at(0, 3.4, -29), Color(1, .8, .5), 2.0, 14); D.glow(at(0, 3, 23), Color(.6, .72, .95), 1.0, 9)
	D.thing(at(0, 0, 25), 4.0, "Go out by the vestry", func(): D.leave(), func(): return main.fight_hold <= 0, Color(.6, .72, .95))
	if over: return
	for i in 12:
		var s := -1.0 if i < 6 else 1.0; var row := i % 6 / 3; var a := Puppet.new(); D.add_child(a); a.setup(["alto", "tenor"][(i + row) % 2]); a.global_position = at(s * (4.25 + row * 1.35), .3 + row * .52, -26.3 + (i % 3) * 2.7 + row * .7); a.rotation.y = -s * PI / 2; a.scale = Vector3.ONE * randf_range(.94, 1.04); a.play("talk1" if i % 2 else "talk2", randf_range(.4, .55), 0); a.anim.advance(randf() * 2.0); choir.append(a)
	var lv: int = maxi(24, Game.level); od = Field.spawn("odile", at(0, 0, -14), Data.HUMAN, lv); od.rotation.y = PI; var worn := mini(int(Game.flags.get("tries_odile", 0)), 5) if Game.difficulty < 2 else 0; od.mhp *= 1.0 - .08 * worn; od.hp = od.mhp; od.dmg *= 1.0 - .06 * worn; ease = 1.0 - .1 * worn; od.phase_changed.connect(func(n): main.director.voice("precentor_%d" % n)); od.visible = true
func _window(s: float, z: float) -> void:
	var D: Deep = main.deep; var n := Mats.prop("nave_window" if not over else "nave_broken"); D.add_child(n); n.global_position = at(s * 14.7, 0, z); n.rotation.y = -s * PI / 2; var w := {"s": s, "z": z, "lit": not over, "n": n, "p": at(s * 13.0, 0, z)}; win.append(w)
	w["l"] = D.glow(at(s * 9.5, 4.2, z), Color(1, .83, .52) if w.lit else Color(.35, .5, .9), 2.2 if w.lit else .5, 14)
	var h := Mats.prop("nave_shaft"); D.add_child(h); h.global_position = n.global_position; h.rotation.y = n.rotation.y; w["shaft"] = h; h.set_instance_shader_parameter("moon", 0.0 if w.lit else 1.0)
	if not w.lit: return
	D.thing(w.p, 3.0, "Break the window", func(): smash(w), func(): return w.lit and not over and od != null and od.active, Color(1, .85, .4))
func begin() -> void:
	## they do not stop because you have come in
	if over: return
	if not Game.has("nave_met"): Game.put("nave_met"); await main.director.service(at(0, 0, -14))
	if not on or od == null or not is_instance_valid(od): return
	od.active = true; od.awake = true; main.hud.boss = od; main.hud.boss_n.text = od.def.n; t = 4.0; _guard(["knight", "knight"]); if not Game.has("nave_tip"): Game.put("nave_tip"); get_tree().create_timer(6.0, false).timeout.connect(func(): if on and lit() > 3 and not main.director.on: main.director.voice("nv_w"))
func _guard(k: Array) -> void:
	for i in k.size(): var s := -1.0 if i % 2 else 1.0; var u := Field.spawn(k[i], main.deep.near(at(s * 10.5, 0, -12.0 + i * 2.0)), Data.HUMAN, maxi(1, od.lv - 2)); u.awake = true; u.worth = .6; guard.append(u); Fx.pillar(u.global_position, Fx.HOLY, 6, .5, .8)

# ------------------------------------------------------------------ the windows
func smash(w: Dictionary) -> void:
	if not w.lit or over: return
	w.lit = false; var n: Node3D = w.n; var g := n.global_position + Vector3(-w.s * .6, 4.5, 0); var b := Mats.prop("nave_broken"); main.deep.add_child(b); b.global_transform = n.global_transform; n.queue_free(); w.n = b
	for c in [Color(.95, .2, .12), Color(.2, .32, .95), Color(1, .75, .25), Color(.2, .8, .4)]: Fx.burst(g, {"n": 22, "col": c, "speed": 7.5, "size": .16, "grav": -11.0, "add": false, "chunk": true, "life": 1.3, "r": 2.0, "dir": Vector3(-w.s, .3, 0), "spread": 60.0})
	Fx.burst(g, {"n": 14, "pic": "smoke", "col": Color(.6, .7, .9, .3), "speed": 4.0, "size": 2.4, "grav": -.6, "life": 2.0, "r": 1.6, "dir": Vector3(-w.s, 0, 0), "spread": 25.0, "grow": true})
	Sfx.at("ice", g, 5, .8); Sfx.at("crumble", g, 2); Fx.shake(.45); Fx.light(g, Color(.5, .65, 1), 7, .6, 16); w.l.light_color = Color(.4, .55, 1); w.l.light_energy *= .4; for q in vault: q.light_energy *= .74; q.light_color = q.light_color.lerp(Color(.45, .55, .95), .28)
	air()
	var h: MeshInstance3D = w.shaft; h.create_tween().tween_method(func(q: float): h.set_instance_shader_parameter("moon", q), 0.0, 1.0, .7)
	var k := lit(); Game.gain(30 + 6 * Game.level); if k > 0: Game.toast.emit("%d still lit" % k, "quest")
	if k in [5, 3, 1]: _guard([["templar", "vesper"], ["halberdier", "templar", "archer", "archer"], ["templar", "halberdier", "priest", "knight"]][[5, 3, 1].find(k)])
	if k == 0: _dark()
func struck(p: Vector3) -> void:
	## a lance through the glass does just as well
	for w in win: if w.lit and p.y > Deep.Y + 1.4 and Vector2(p.x - w.n.global_position.x, p.z - w.n.global_position.z).length() < 3.6: smash(w); return
func _dark() -> void:
	Game.toast.emit("It is only the singing now", "quest"); Sfx.play_music("softly", 2.5); main.director.voice("nv6")
	for a in choir: if is_instance_valid(a): a.play("pray" if randf() < .5 else "idle", .7, .8)
func update(dt: float) -> void:
	var p: Player = Game.player; if od == null or over: return
	if p.dead and not lost: Game.flags["tries_odile"] = int(Game.flags.get("tries_odile", 0)) + 1
	lost = p.dead
	if not is_instance_valid(od) or od.dead: return
	if not od.active: return
	main.fight_hold = 3.0; var k := lit(); od.def.armor = .13 * k; if k > 0 and od.hp < od.mhp: od.hp = minf(od.mhp, od.hp + od.mhp * .0011 * k * dt)
	main.hud.boss_t.text = "Who has never once missed" if k == 6 else ("%d windows still lit" % k if k > 0 else "Singing alone"); Sfx.play_music("hymn" if k > 0 else "softly", 1.5); t -= dt
	if t > 0 or k == 0: return
	t = (randf_range(1.8, 2.7) + (6 - k) * .22) / ease; var w: Dictionary = win.filter(func(q): return q.lit).pick_random(); var z: float = w.n.global_position.z; var near: Array = Field.allies().filter(func(u): return absf(u.global_position.z - z) < 9.0)
	var tg: Vector3 = p.global_position + p.vel_now * .5 if absf(p.global_position.z - z) < 9.0 and randf() < .4 else (near.pick_random().global_position if not near.is_empty() else at(randf_range(-11, 11), 0, z + 3.0 + randf_range(-3, 3))); _ray(tg)
func _ray(p: Vector3) -> void:
	p.y = Deep.Y; Fx.telegraph(p, 2.9, 1.0, Color(1, .8, .35)); Sfx.at("holy_small", p, -4); await get_tree().create_timer(1.0, false).timeout
	if not on or over or lit() == 0: return
	Fx.pillar(p, Fx.HOLY, 14, 1.8, .7); Fx.holy(p + Vector3.UP, 26); Fx.dome(p, 2.9, Fx.HOLY, .35); Fx.light(p + Vector3.UP * 2, Fx.HOLY, 7, .5, 12); Sfx.at("holy", p, -5); Field.harm(p, Data.HUMAN, 2.9, Data.dmg("guard", maxi(24, Game.level)) * 1.25 * ease, od if is_instance_valid(od) else null, {"knock": 5.0})

# ------------------------------------------------------------------ and the end of it
func on_died(u: Unit) -> void:
	if u != od or over: return
	over = true; var p := od.global_position; Engine.time_scale = .3; await get_tree().create_timer(.6, true, false, true).timeout; Engine.time_scale = 1.0; main.hud.boss = null
	for g in guard: if is_instance_valid(g) and not g.dead: g.remove()
	for w in win: if w.lit: w.lit = false; w.l.light_energy *= .4; w.l.light_color = Color(.4, .55, 1); w.shaft.set_instance_shader_parameter("moon", 1.0)
	main.fight_hold = 0.0; var c: int = await main.director.service_end(p); Game.put("nave_done", c + 1); main.deep.gone_down = true; Game.gain(int(Data.need(Game.level) * .35)); Game.points += 2; Game.toast.emit("+2 skill points", "soul")
	if c == 0: Game.give("re16")
	else: main.shore.serve("b_odile", "Precentor Odile", "never once missed", "holy", p)
	Sfx.play_music("softly", 2.0); Game.changed.emit(); Game.save_game()
func clear() -> void: on = false; win.clear(); choir.clear(); guard.clear(); od = null
func objective() -> String: return "" if over else ("Break the great windows   %d still lit" % lit() if lit() > 0 else "Finish it")
func markers() -> Array: return [] if over or od == null else win.filter(func(w): return w.lit).map(func(w): return {"pos": w.p, "col": Color(1, .82, .4), "s": 7.0})
