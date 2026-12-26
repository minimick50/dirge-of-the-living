class_name Shore extends Node
## The seven shores of the lake: what the living kept on each, what you do about it, and the ship that goes between them.

const ALL := ["weir", "fair", "sawyer", "harbour", "kings", "engine", "isle"]
const WARDS := ["", "w1", "w2", "w3", "w4", "w6", ""]
const SPIN := .42  # how fast the last lamp turns
var main: Node; var ship: MeshInstance3D; var berth := -1; var seat := Transform3D.IDENTITY; var light: Node3D; var glare: OmniLight3D; var beams: Array = []; var a := 0.0; var think := 0.0; var burn := 0.0; var crowd: Array = []; var reeve: Unit; var shot_t := 12.0; var arm: MeshInstance3D; var ball: MeshInstance3D; var here := ""; var aim := INF; var wash: SpotLight3D

func reset() -> void: crowd.clear(); reeve = null; berth = -1; here = ""; Field.ring = Vector3.INF
func dir(k: String) -> Vector3: var c: Vector3 = main.where(k); return -Vector3(c.x, 0, c.z).normalized() if c.length() > 60 else Vector3(0, 0, 1)
func yaw(k: String) -> float: var u := dir(k); return atan2(u.x, u.z)
func spot(k: String, x: float, z: float) -> Vector3: var u := dir(k); return main.world.ground(main.where(k) + Vector3(u.z, 0, -u.x) * x + u * z)
func done(k: String) -> bool: return Game.has("sh_" + k)
func tally() -> int: return ALL.filter(done).size()
func isle(p: Vector3) -> bool: return Vector2(p.x, p.z).length() < 110.0
func open(i: int) -> bool: return Game.level >= 25 if i == 6 else (i == 0 or Game.has(WARDS[i]))
func quay(i: int) -> Vector3: var j: Dictionary = main.world.info.jetties[i]; return main.world.at(j.x + j.ux * (j.L - 3.0), j.z + j.uz * (j.L - 3.0))
func mooring(i: int) -> Transform3D: var j: Dictionary = main.world.info.jetties[i]; var u := Vector3(j.ux, 0, j.uz); return Transform3D(Basis(Vector3.UP, atan2(u.x, u.z) + PI / 2), quay(i) * Vector3(1, 0, 1) + u * 7.4 + Vector3(0, -.35, 0))
func seconds() -> int: return ALL.filter(func(k): return Game.has("sx_" + k)).size()
func after(k: String, how := 1) -> void:
	## and the other thing that there was to do there
	if Game.has("sx_" + k): return
	Game.put("sx_" + k, how); Game.toast.emit("%s: nothing left to do   (%d of 7)" % [main._pname(k), seconds()], "quest"); if seconds() == 7: Game.points += 2; Game.toast.emit("All round the lake.   +2 skill points", "soul")
func finish(k: String, xp := 1.0) -> void:
	Game.put("sh_" + k); Game.gain(int((90 + 45 * Game.level) * xp)); Game.toast.emit("%s is yours   (%d of 7 shores)" % [main._pname(k), tally()], "quest"); Sfx.ui("quest"); Game.changed.emit(); Game.save_game.call_deferred()  # after whatever comes with it has been handed over
	get_tree().create_timer(9.0, false).timeout.connect(func(): main.hud.hint("%s.   It is in the journal." % Data.AFTER[k][0], 10))
	if k == "fair": main.fair.place.call_deferred()
	elif k == "sawyer": main.court._yard.call_deferred()
func serve(kind: String, nm: String, epi: String, gift: String, at: Vector3) -> void:
	## somebody with a name joins you for good: no command, and they always come back
	for q in Game.roster: if str(q.get("bound", "")) == kind: Game.toast.emit("%s was yours already" % nm, "soul"); return
	var e := {"kind": kind, "src": kind, "name": nm, "epi": epi, "lv": 0, "kills": 8, "id": Game.next_id, "bound": kind, "gift": gift}; Game.next_id += 1; Game.roster.append(e); Field.conscript(e, at); Game.raised += 1; Game.toast.emit("%s serves you, and costs no command" % nm, "soul"); Game.changed.emit()

# ------------------------------------------------------------------ what stands where
func place() -> void:
	## called whenever the world is laid out afresh
	for n in main.world.nodes.get("halcyon", []): n.visible = not done("harbour")
	if done("harbour"): main.world.remove("halcyon")
	elif main.world.open.has("halcyon"): var hs: Transform3D = main.world.spots["halcyon"][0]; var hp := hs * Vector3(0, 0, -.5); main.world.open.erase("halcyon"); main.world.add_box(hp.x, hp.z, 3.4, 12.6, hs.basis.get_euler().y, hp.y + 8.0, "halcyon")
	if light == null: _build_lamp()
	tint(); var gold := Color(1, .85, .5); var grave := Color(.4, 1, .75)
	main.thing(spot("weir", -3, 7), 3.6, "Ring the bell of Low Weir", func(): main.director.weir(), func(): return Game.has("camp_weir") and not done("weir"), gold)
	main.places["nan"] = spot("fair", 0, 3); main.places["captain"] = spot("harbour", -6, 3)
	main.thing(main.where("nan"), 6.0, "Step into the ring   (alone)", func(): bout(), func(): return Game.has("camp_fair") and not done("fair") and main.boss_live == "", gold)
	for i in 7:
		var t: Transform3D = main.world.spots["gallows"][i]
		if Game.has("hang%d" % i): continue
		var m := Mats.prop("hanged"); m.add_to_group("state"); main.add_child(m); m.global_transform = t; var p: Vector3 = main.world.ground(t * Vector3(.55, 0, .4)); main.thing(p, 2.6, "Cut them down", func(): cut(i, m, p), func(): return Game.has("camp_sawyer") and not Game.has("hang%d" % i), gold)
	if Game.has("sh_reeve") and not done("sawyer"): _verdict()
	main.thing(spot("harbour", 1.5, 11.5), 4.5, "Board the Halcyon", func(): main.start_boss("captain"), func(): return Game.has("camp_harbour") and not done("harbour") and main.boss_live == "", gold)
	main.thing(spot("kings", 0, -11), 4.0, "Go in to the kings", func(): main.director.kings(), func(): return Game.has("camp_kings") and not done("kings"), gold)
	if done("kings"): _queen()
	arm = Mats.prop("treb_arm"); ball = Mats.prop("boulder"); for m in [arm, ball]: m.add_to_group("state"); main.add_child(m)
	_cock(0.0); main.thing(spot("engine", 4.2, 5), 4.2, func(): return "Load Old Mercy" if not done("engine") else "Load Old Mercy   (%d camp%s in reach)" % [targets().size(), "" if targets().size() == 1 else "s"], func(): _aim(), func(): return Game.has("camp_engine") and (not done("engine") or not targets().is_empty()), gold)
	main.thing(spot("isle", 0, 4.6), 3.4, "Knock", func(): main.director.last_lamp(), func(): return not done("isle"), gold)
	for i in 7: main.thing(quay(i), 4.6, "Call the Halcyon", func(): main.menu.ferry(i), func(): return done("harbour") and main.boss_live == "" and main.necro.siege.is_empty() and main.raid.on.is_empty(), grave)

func _build_lamp() -> void:
	## the lamp in the middle of the lake. It can be seen from every land there is
	light = Node3D.new(); add_child(light); light.global_position = main.world.ground(spot("isle", 0, -3)) + Vector3(0, 33.4, 0); var m := ShaderMaterial.new(); m.shader = load("res://shaders/lamp.gdshader")
	for s in [0.0, PI]:
		var q := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 13.0; c.bottom_radius = 1.0; c.height = 330.0; c.radial_segments = 20; c.rings = 6; c.cap_top = false; c.cap_bottom = false; q.mesh = c; q.material_override = m; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; light.add_child(q); q.set_meta("s", s); q.transform = Transform3D(Basis(Vector3.UP, s) * Basis(Vector3.RIGHT, PI / 2 + .055), Vector3(sin(s), 0, cos(s)) * 165.0 + Vector3(0, -9, 0))
		var l := SpotLight3D.new(); l.light_color = Color(1, .87, .6); l.light_energy = 26.0; l.spot_range = 90.0; l.spot_angle = 9.0; l.spot_attenuation = .6; light.add_child(l); l.transform = Transform3D(Basis(Vector3.UP, s + PI) * Basis(Vector3.RIGHT, -.72), Vector3.ZERO); beams.append(l)
	wash = SpotLight3D.new(); wash.light_energy = 38.0; wash.spot_range = 520.0; wash.spot_angle = 17.0; wash.spot_attenuation = .35; wash.light_specular = .2; wash.light_volumetric_fog_energy = .2; wash.visible = false; light.add_child(wash); wash.transform = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -.07), Vector3(0, 6, 0))
	glare = OmniLight3D.new(); glare.light_color = Color(1, .85, .55); glare.light_energy = 5.0; glare.omni_range = 52.0; add_child(glare); glare.global_position = light.global_position
func tint() -> void:
	## yours, or still hers. It only shines when it has been told where to
	if light == null: return
	var on_: bool = not done("dark") or aim != INF; light.visible = on_; glare.visible = on_; var c := Color(1, .87, .6) if not done("isle") or aim == INF else Fx.SOUL.lerp(Color.WHITE, .3); glare.light_color = c; wash.visible = aim != INF; wash.light_color = c; for l in beams: l.light_color = c
	for q in light.get_children(): if q is MeshInstance3D: q.set_instance_shader_parameter("tint", c); q.set_instance_shader_parameter("bold", float(aim != INF)); q.visible = aim == INF or float(q.get_meta("s")) < 1.0
func douse() -> void: Game.put("sh_dark"); light.visible = false; glare.visible = false

# ------------------------------------------------------------------ as you walk about
func update(dt: float) -> void:
	think -= dt; var p: Vector3 = main.player.global_position; if light.visible: _shine(p, dt)
	if ship and ship.visible: ship.global_transform = seat * Transform3D(Basis(Vector3.BACK, sin(a * 1.9) * .022) * Basis(Vector3.RIGHT, sin(a * 1.3) * .009), Vector3(0, sin(a * 1.6) * .1, 0))
	a += dt
	if Field.ring != Vector3.INF: _hold_ring(p)
	if not main.necro.siege.is_empty() and done("engine"): _mercy(dt)
	if think > 0: return
	think = .5; var near := ""
	for k in ALL: if Vector2(p.x - main.where(k).x, p.z - main.where(k).z).length() < 44: near = k
	if near != here:
		here = near
		if near != "" and not main.said.has("sh_" + near): main.said["sh_" + near] = 1; main.hud.banner(main._pname(near), Data.SHORES[near][0], "", 3.2); if near == "isle" and not done("isle"): main.director.voice("lm0"); main.hud.hint("The lamp burns what is dead. When it comes round, keep a rock between you and it.", 10)
	if done("harbour"): _moor(p)
	if hung() == 7 and not done("sawyer") and not Game.has("sh_reeve") and here == "sawyer" and not is_instance_valid(reeve) and not main.director.on: _posse()
func _shine(p: Vector3, dt: float) -> void:
	light.rotation.y = a * SPIN if aim == INF else aim; if done("isle") or not isle(p) or main.player.dead or main.director.on: return
	burn -= dt; if burn > 0: return
	burn = .2; var hit := lit(p); if hit: main.player.take(Game.max_hp() * .075, null, {"nb": true}); Fx.holy(p + Vector3.UP, 10)
	for u in Field.allies(): if not u.def.get("lt", false) and lit(u.global_position): u.take(u.mhp * .11, null, {"nb": true}); if randf() < .3: Fx.holy(u.eye(), 6)
func lit(p: Vector3) -> bool:
	## in the beam, with nothing between you and the lamp
	var o := light.global_position; var v := Vector2(p.x - o.x, p.z - o.z); var L := v.length(); if L < 9.0 or L > 52.0: return false
	var d := absf(wrapf(atan2(v.x, v.y) - light.rotation.y, -PI / 2, PI / 2)); if d > .15: return false
	v /= L
	for i in range(1, 9): var q := Vector2(p.x, p.z) - v * i * .8; if main.world.inside(q.x, main.world.h(q.x, q.y) + 1.0, q.y): return false
	return true
func place_ship() -> void: berth = -1; _moor(main.player.global_position)
func _moor(p: Vector3) -> void:
	## she is always at whichever landing you are nearest
	var b := -1; var bd := 130.0
	for i in 7: var d := quay(i).distance_to(p); if d < bd: bd = d; b = i
	if b == berth: return
	if b >= 0 and berth >= 0 and quay(berth).distance_to(p) < 90.0: return
	if ship == null: ship = Mats.prop("halcyon_dead"); add_child(ship); var l := OmniLight3D.new(); l.light_color = Fx.SOUL; l.light_energy = 2.5; l.omni_range = 18; l.position = Vector3(0, 6, 0); ship.add_child(l); main.lake.dress(ship)
	berth = b; ship.visible = b >= 0; if b >= 0: seat = mooring(b)

# ------------------------------------------------------------------ the fair
func bout() -> void:
	## one in the ring, one across from them
	for c in crowd: if is_instance_valid(c): c.queue_free()
	crowd.clear(); var c0: Vector3 = main.where("nan")
	for i in 15:
		var g := i * TAU / 15 + .1; var s: Vector2 = main.world.settle(Vector2(c0.x + sin(g) * 9.4, c0.z + cos(g) * 9.4), .5); var q := Puppet.new(); q.add_to_group("state"); main.add_child(q); q.setup(["woman", "peasant", "peasant2"][i % 3]); q.global_position = main.world.at(s.x, s.y); q.rotation.y = atan2(c0.x - s.x, c0.z - s.y); q.param("livery", Data.LIVERY[1]); q.play("cheer" if i % 2 else "idle", randf_range(.8, 1.1)); crowd.append(q)
	await main.start_boss("nan"); Field.ring = c0; main.player.global_position = main.world.ground(c0 + (main.player.global_position - c0).normalized() * 5.0); main.hud.hint("Your dead will watch. They will not help.", 7); var n := 0
	for u in Field.allies(): var g := n * TAU / maxf(Field.allies().size(), 8) + .25; n += 1; var s: Vector2 = main.world.settle(Vector2(c0.x + sin(g) * 12.4, c0.z + cos(g) * 12.4), .5); u.global_position = main.world.at(s.x, s.y)
func _hold_ring(p: Vector3) -> void:
	if main.boss_live != "nan": Field.ring = Vector3.INF; return
	var v := Vector2(p.x - Field.ring.x, p.z - Field.ring.z); if v.length() > 7.3 and not main.player.dead: v = v.normalized() * 7.3; main.player.global_position = main.world.at(Field.ring.x + v.x, Field.ring.z + v.y)
func disperse() -> void:
	## the crowd finds it has somewhere else to be
	for c in crowd:
		if not is_instance_valid(c): continue
		var u := Field.spawn("civ", c.global_position, Data.HUMAN, 6); u.flee = 30.0; c.queue_free()
	crowd.clear()

# ------------------------------------------------------------------ the hanging wood
func hung() -> int: return range(7).filter(func(i): return Game.has("hang%d" % i)).size()
func cut(i: int, m: Node3D, p: Vector3) -> void:
	Game.put("hang%d" % i); main.player.act("slash2", 1.0); Sfx.at("swing", p); var q: Array = Data.HANGED[i]; var tw := create_tween(); tw.tween_property(m, "position:y", m.position.y - .8, .28).set_ease(Tween.EASE_IN); tw.tween_callback(func(): Fx.dust(p, 1.2, 14); Sfx.at("crumble", p, -8); m.queue_free())
	if hung() == 1: main.director.voice("sw1")
	await get_tree().create_timer(.7, false).timeout; main.hud.hint("%s.   Hanged for a necromancer: %s." % [q[0], q[1]], 7)
	if Game.used() < Game.command(): var e := {"kind": "zombie", "src": q[2], "name": q[0], "epi": q[1], "lv": 0, "kills": 8, "id": Game.next_id}; Game.next_id += 1; Game.roster.append(e); Field.conscript(e, p); Fx.rise(p); Sfx.at("raise", p, -4); Game.raised += 1
	else: Game.souls += 40; Fx.soul(p + Vector3.UP, 20); Game.toast.emit("+40 souls", "soul")
	Game.gain(20 + 8 * Game.level); Game.changed.emit()
func _posse() -> void:
	reeve = Field.spawn("guard", spot("sawyer", -13, 0), Data.HUMAN, 14, {"name": "Reeve Crane", "epi": "hanged seven people for being you", "job": "reeve"}); reeve.make_elite("Reeve Crane", "stone"); var P := [reeve]
	for i in 6: P.append(Field.spawn(["guard", "archer", "guard", "archer", "knight", "bearer"][i], spot("sawyer", -13 + (i - 2.5) * 1.7, 3.0), Data.HUMAN, 13))
	if not Game.has("met_reeve"): Game.put("met_reeve"); await main.director.reeve()
	for u in P: if is_instance_valid(u): u.awake = true; u.target = main.player
func on_died(u: Unit) -> void:
	if u != reeve or done("sawyer"): return
	reeve = null; u.claimed = true; Game.flags["reeve_at"] = [u.global_position.x, u.global_position.z]; Game.put("sh_reeve"); _verdict()
func _verdict() -> void:
	var q: Array = Game.flags["reeve_at"]; main.thing(main.world.at(q[0], q[1]), 3.6, "Decide what becomes of Reeve Crane", func(): _judge(main.world.at(q[0], q[1])), func(): return not done("sawyer"), Color(1, .85, .5))
func _judge(p: Vector3) -> void:
	get_tree().paused = true; var c: int = await main.menu.choose("There is an empty rope.", ["Hang him with it.   (The Reeve's Rope)", "Raise him.   (He serves you, and costs no command)"]); get_tree().paused = false; if done("sawyer"): return
	finish("sawyer"); for b in Field.corpses.duplicate(): if is_instance_valid(b) and b.person.get("job", "") == "reeve": b.vanish()
	if c == 0: main.director.voice("rv4"); Game.give("ch11")
	else: Fx.rise(p); Sfx.at("raise", p); serve("b_crane", "Reeve Crane", "was so sure", "stone", p); main.director.voice("rv5")

# ------------------------------------------------------------------ the kings
func crowned(i: int) -> void:
	## one of the three gets up
	var p := spot("kings", 0, -8.5); finish("kings", 1.3); Fx.rise(p); Sfx.at("raise", p, 2); var k: Array = Data.KINGS[i]; serve(k[0], k[1], k[2], k[3], p); Game.give("re13"); _queen()
func _queen() -> void:
	var p := spot("kings", -3.4, -11.2); var q := Puppet.new(); q.add_to_group("state"); main.add_child(q); q.setup("queen"); q.global_position = p; q.rotation.y = yaw("kings") + .5; q.play("throne" if q.anim.has_animation("throne") else "idle", .5); var s := Mats.prop("crate"); s.add_to_group("state"); main.add_child(s); s.global_position = p - Vector3(0, .32, 0)

# ------------------------------------------------------------------ Old Mercy
const SC := 1.15
func targets() -> Array: return ["ash0", "bone0", "bone1", "bone2", "titanwatch", "ash1"].filter(func(k): return not Game.has("camp_" + k) and not Game.has("merc_" + k))
func _cock(k: float) -> void:
	## 0 is wound back, 1 is thrown
	var y := yaw("engine"); var b := Basis(Vector3.UP, y).scaled(Vector3.ONE * SC); var o := spot("engine", 0, 2); arm.global_transform = Transform3D(b * Basis(Vector3.RIGHT, -k * 2.15), o + Vector3(0, 6.25 * SC, 0)); ball.global_transform = Transform3D(b, o + b * Vector3(0, .75, 2.9))
func _aim() -> void:
	var T := targets()
	if T.is_empty(): main.director.voice("en1"); Game.give("sh10"); finish("engine"); return  # nobody left to throw at, but she is still yours
	var names := {"ash0": "The camp at the pass", "ash1": "The outer pickets", "titanwatch": "The Titan's watch"}; get_tree().paused = true; var c: int = await main.menu.choose("Which way does she throw?", T.map(func(k): return names.get(k, (main._pname(k) as String).trim_prefix("Crusader Camp: "))) + ["Leave her be"]); get_tree().paused = false
	if c < T.size(): await main.director.mercy(T[c])
func smash(k: String) -> void:
	## half of them never hear the second half
	Game.put("merc_" + k); var c: Dictionary = main.camps[k]
	if not c.out: c.left = c.left.slice(0, int(ceil(c.left.size() * .5)))
	else: for u in c.live.slice(0, c.live.size() / 2): if is_instance_valid(u) and not u.dead: u.take(1e9, null, {"nb": true})
	main.fire(main.where(k), 2.4); main.taint(main.where(k), 26); Game.gain(40 + 10 * Game.level)
	if not done("engine"): Game.give("sh10"); finish("engine")
func _mercy(dt: float) -> void:
	## in a siege she throws for you, all the way from the Ashfields
	shot_t -= dt; if shot_t > 0: return
	shot_t = randf_range(15, 21); var F: Array = main.necro.foes(); if F.size() < 3: return
	var best: Vector3 = F[0].global_position; var n := 0
	for u in F: var m := Field.within(u.global_position, Data.UNDEAD, 5.0).size(); if m > n: n = m; best = u.global_position
	drop(main.world.ground(best), 5.2, Data.dmg("knight", Game.level) * 5.0)
func drop(p: Vector3, r: float, dmg: float) -> void:
	Fx.telegraph(p, r, 1.5); Sfx.at("swing", p, 4, .5); var b := Mats.prop("boulder"); main.add_child(b); var from := p + Vector3(-34, 46, 8); var tw := create_tween(); tw.tween_method(func(k: float): b.global_position = from.lerp(p, k) + Vector3(0, sin(k * PI) * 7.0, 0); b.rotation.x = k * 7.0, 0.0, 1.0, 1.5)
	tw.tween_callback(func(): Field.harm(p, Data.UNDEAD, r, dmg, null, {"nb": true}); Fx.ring(p, r, Color(1, .5, .2), .5); Fx.dust(p, r * .5, 30); Fx.burst(p + Vector3.UP * .4, {"n": 40, "col": Color(.4, .36, .32), "col2": Color(.2, .18, .16), "speed": 9.0, "size": .22, "grav": -13.0, "add": false, "chunk": true, "life": 1.1}); Fx.shake(.6); Sfx.at("slam", p, 6); b.queue_free())

# ------------------------------------------------------------------ the ship
func sail(from: int, to: int) -> void:
	main.menu.close(); if main.dying or main.player.dead or main.director.on: return
	main.player.dismount(); Game.flags["sails"] = int(Game.flags.get("sails", 0)) + 1; main.fight_hold = 0.0; main.stand_down(); var ev: Array = main.lake.meets(from, to); var c := -1
	if ev.is_empty() and main.lake.fit("sails"): main.player.control = false; await main.hud.fade(1, .6).finished; Sfx.ui("bell", -4); await get_tree().create_timer(.5, false).timeout
	else: c = await main.director.sail(from, to, ev)
	if c >= 0: to = main.lake.met(ev[0], c, to)
	land(to); main.lake.ashore(to); main.player.control = true; main.hud.fade(0, .8); main.capture(true); main.lake.boarders()
func land(i: int) -> void:
	var p := quay(i); main.player.global_position = p; main.player.yaw = atan2(p.x, p.z) if i < 6 else 0.0; berth = -1; var j: Dictionary = main.world.info.jetties[i]; Field.muster(main.world.at(j.x - j.ux * 3.0, j.z - j.uz * 3.0)); main.boss_reset(); main.region = -1; main.atmos.update(p, 1, true); here = ""; Game.save_game()
func markers() -> Array:
	var o := []; var p: Vector3 = main.player.global_position
	for i in 6: var k: String = ALL[i]; if not done(k) and open(i) and (i > 0 or Game.step > 1): var c: Vector3 = main.where(k); if c.distance_to(p) < 160: o.append({"pos": c, "col": Color(.45, .8, 1), "s": 6.0})
	return o
