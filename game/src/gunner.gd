class_name Gunner extends Node
## Old Mercy, and you behind her. They have come to get her back

const AMMO := [["Stone", 999, 2.7, 6.0], ["Pitch", 5, 3.4, 6.5], ["The Dead", 4, 3.6, 3.0], ["Teeth", 4, 3.2, 9.5]]
const WAVES := [[["guard", 7], ["archer", 3]], [["guard", 6], ["templar", 3], ["archer", 4]], [["knight", 5], ["guard", 8], ["bearer", 1]], [["knight", 6], ["halberdier", 5], ["arbalest", 4], ["bearer", 1]]]
var main: Node; var on := false; var free_ := false; var wave := 0; var rest_ := 0.0; var wait_ := 0.0; var kind := 0; var left: Array = []; var hp := 100.0; var foes: Array = []; var towers: Array = []; var cam: Camera3D; var yaw := 0.0; var range_ := 60.0; var fires: Array = []; var felled := 0; var fwd := Vector3.ZERO

func S() -> Shore: return main.shore
func o() -> Vector3: return S().spot("engine", 0, 2)
func best() -> int: return int(Game.flags.get("gun_best", 0))
func place() -> void:
	on = false; foes = []; towers = []; fires = []; cam = null
	main.thing(S().spot("engine", -5, 9), 3.6, func(): return "Work her yourself   (they are coming to take her back)" if not Game.has("gun_done") else "Work her yourself   (they have come again.   Best: %d)" % best(), func(): begin(), func(): return S().done("engine") and not on, Color(1, .6, .3))
func target() -> Vector3: var d := fwd.rotated(Vector3.UP, yaw); return main.world.ground(o() + d * range_)
func begin() -> void:
	if on or main.fight_hold > 0 or main.player.combat > 0: Game.toast.emit("Not while somebody is trying to kill you", "warn"); return
	on = true; var p: Player = main.player; p.dismount(); await main.hud.fade(1, .5).finished; fwd = -S().dir("engine"); wave = 0; rest_ = 4.0; hp = 100.0; kind = 0; left = AMMO.map(func(a): return a[1]); foes = []; towers = []; fires = []; felled = 0; yaw = 0.0; range_ = 62.0; wait_ = 0.0
	for u in Field.allies(): u.remove()
	main.stand_down()
	p.global_position = S().spot("engine", 0, 9.5); p.at_game = self; main.atmos.override = Atmos.profile(5, {"v": .15, "top": Color(.1, .03, .05), "hor": Color(1.0, .42, .16), "cloud": Color(.4, .14, .1), "sunc": Color(1.0, .5, .25), "e": 2.6, "el": 24.0, "az": 300.0, "amb": Color(.62, .5, .52), "ae": 1.5, "fog": Color(.42, .22, .2), "fd": .0008, "cov": .5}); p.invuln = 1e9; p.visible = false; p.facing = atan2(fwd.x, fwd.z); main.life.evt = 1e9; main.patrol = 1e9; if not Game.has("gn_met"): Game.put("gn_met"); main.director.voice("gn1")
	cam = Camera3D.new(); cam.fov = 60; cam.far = 1400; main.add_child(cam); cam.current = true; main.hud.meter.show_("Old Mercy", ""); _aim(); main.hud.fade(0, .7); Sfx.play_music("boss", 1.0)
func _aim() -> void:
	yaw = clampf(yaw, -.75, .75); range_ = clampf(range_, 26.0, 118.0); var d := fwd.rotated(Vector3.UP, yaw); var c := o() - d * 26.0 + Vector3(0, 25.0, 0); c.y = maxf(c.y, main.world.h(c.x, c.z) + 9.0); var at := o() + d * (20.0 + range_ * .42)
	if cam: cam.look_at_from_position(c, at)
func over(won: bool) -> void:
	if not on: return
	on = false; var p: Player = main.player; await main.hud.fade(1, .5).finished; for u in foes: if is_instance_valid(u): u.remove()
	for t in towers: if is_instance_valid(t.n): t.n.queue_free()
	for f in fires: if is_instance_valid(f.n): f.n.queue_free()
	foes = []; towers = []; fires = []; if is_instance_valid(cam): cam.queue_free()
	cam = null; main.atmos.override = {}; p.cam.current = true; p.at_game = null; p.visible = true; p.invuln = 3.0; p.combat = 0; main.fight_hold = 0; main.hud.meter.visible = false; main.life.evt = 60.0; main.patrol = 40.0; S()._cock(0.0); S().ball.visible = true; Field.muster(p.global_position); main.hud.fade(0, .8)
	var pay := felled * (6 + Game.level) + (400 if won else 0); Game.souls += pay; Game.toast.emit("%s   %d of them.   +%d souls" % ["She is still yours." if won else "They have thrown a rope over her, and gone home.", felled, pay], "soul"); Game.flags["gun_best"] = maxi(best(), felled)
	if won and not Game.has("gun_done"): Game.put("gun_done"); main.shore.after("engine"); Game.give("st15"); Game.points += 1; Game.toast.emit("+1 skill point", "soul"); main.director.voice("gn3"); Game.gain(int(Data.need(Game.level) * .4))
	elif not won: main.director.voice("gn4")
	Game.changed.emit(); Game.save_game()

# ------------------------------------------------------------------ throwing things
func hands(_dt: float) -> void:
	var p: Player = main.player; if not on: return
	for i in 4: if Input.is_action_just_pressed("slot%d" % (i + 1)) or p.bot.get("kind", -1) == i: if kind != i: kind = i; Sfx.ui("ui_click", -6)
	if Input.is_action_just_pressed("alt"): kind = (kind + 1) % 4; Sfx.ui("ui_click", -6)
	if p.tap("dodge"): over(false); return
	if (Input.is_action_pressed("attack") or p.bot.get("hit", false)) and wait_ <= 0 and wave > 0: throw_()
func look(rel: Vector2) -> void: yaw -= rel.x * .0016 * Settings.sens; range_ -= rel.y * .11 * Settings.sens
func throw_() -> void:
	if left[kind] <= 0: Game.toast.emit("There is no more of that", "warn"); Sfx.ui("deny", -8); wait_ = .4; return
	left[kind] -= 1; var a: Array = AMMO[kind]; wait_ = a[2]; var k := kind; var t := target(); var tw := create_tween(); tw.tween_method(S()._cock, 0.0, 1.0, .5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); tw.tween_callback(func(): S().ball.visible = false; Sfx.at("slam", o(), 2, .8); Fx.shake(.25); Fx.dust(o(), 3, 14)); tw.tween_method(S()._cock, 1.0, 0.0, maxf(wait_ - .8, .5)).set_delay(.15); tw.tween_callback(func(): if on: S().ball.visible = true)
	await get_tree().create_timer(.46, false).timeout; if not on: return
	var from := o() + Vector3(0, 14.0, 0) + fwd * 2.0; var fly := .45 + from.distance_to(t) / 92.0
	for i in (3 if k == 2 else 1):
		var b: Node3D
		if k == 2: var z := Puppet.new(); z.setup.call_deferred(["peasant", "woman", "peasant2"][i]); b = z
		else: b = Mats.prop("boulder" if k != 3 else "fx_skull"); b.scale = Vector3.ONE * (1.3 if k != 3 else 1.6)
		main.add_child(b); if k == 1: var fl := Fx.flame(from, 1.0, b); fl.position = Vector3.ZERO
		var to := t + Vector3(randf_range(-2.4, 2.4), 0, randf_range(-2.4, 2.4)) if k == 2 else t; var up := 11.0 + from.distance_to(to) * .16; var tb := create_tween(); tb.tween_method(func(q: float): b.global_position = from.lerp(to, q) + Vector3(0, sin(q * PI) * up, 0); b.rotation = Vector3(q * 9.0, 0, q * 4.0 * (i + 1)), 0.0, 1.0, fly + i * .12); tb.tween_callback(func(): _hits(k, to, i); b.queue_free())
func _hits(k: int, p: Vector3, i: int) -> void:
	if not on: return
	p = main.world.ground(p); var r: float = AMMO[k][3]; var hurt: float = Data.hp("guard", Game.level) * float([1.8, .6, .3, .5][k])
	match k:
		0: Fx.dust(p, 3, 26); Fx.shake(.4); Sfx.at("slam", p, 8); Fx.ring(p, r, Color(1, .6, .3), .4)
		1: Fx.explode(p, 5.0); Sfx.at("explode", p, 6); var f := Fx.flame(p, 2.2, main, "state"); fires.append({"p": p, "t": 9.0, "k": 0.0, "n": f}); for q in 5: var g := q * 1.256; var e := main.world.ground(p + Vector3(sin(g), 0, cos(g)) * 3.4) as Vector3; fires.append({"p": e, "t": 9.0, "k": 9.0, "n": Fx.flame(e, 1.5, main, "state")})
		2: Fx.blood(p + Vector3.UP); Fx.dust(p, 1.2, 10); Sfx.at("devour", p, 2); var u := Field.spawn("zombie", p, Data.UNDEAD, Game.level); u.temp = true; u.life = 26.0; u.mhp *= 2.0; u.hp = u.mhp; u.appear(); Fx.rise(p); foes.append(u)
		3: Fx.bone(p + Vector3.UP * 2.0, 60); Fx.ring(p, r, Fx.SOUL, .5); Sfx.at("crumble", p, 8, .7)
	for u in Field.within(p, Data.UNDEAD, r):
		if not u is Unit: continue
		u.take(hurt * randf_range(.85, 1.15), null, {"nb": true, "knock": 9.0 if k == 0 else 3.0}); if k == 3 and not u.dead: u.root_t = maxf(u.root_t, 3.2); u.busy = 0.0
	for t in towers: if is_instance_valid(t.n) and Vector2(t.n.global_position.x - p.x, t.n.global_position.z - p.z).length() < r + 1.4: t.hp -= [1.0, .8, .1, .15][k]; t.sh = .3; Sfx.at("crumble", t.n.global_position, 4); if t.hp <= 0: _topple(t)
func _topple(t: Dictionary) -> void:
	var n: Node3D = t.n; towers.erase(t); felled += 6; var tw := n.create_tween(); tw.tween_property(n, "rotation:z", 1.5, 1.1).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); tw.tween_callback(func(): Fx.dust(n.global_position, 5, 40); Fx.shake(.5); Sfx.at("slam", n.global_position, 8, .7)); tw.tween_interval(1.6); tw.tween_callback(n.queue_free); Game.toast.emit("That is eight carpenters' work", "quest")

# ------------------------------------------------------------------ and who is coming
func _send(n: int) -> void:
	var L: Array = WAVES[mini(n, WAVES.size() - 1)]; var i := 0; var d := fwd; var s := Vector3(-d.z, 0, d.x); Sfx.ui("horn", 0); main.hud.banner("Wave %d of %d" % [n + 1, WAVES.size()], ["They have come for her", "More of them, and better dressed", "With a tower", "With two"][mini(n, 3)], "", 2.2)
	for q in L:
		for k in q[1]:
			var lane := [-20.0, 0.0, 20.0][i % 3] as float; var at: Vector3 = o() + d * (86.0 + (i / 3) * 3.2) + s * (lane + randf_range(-4, 4)); var c: Vector2 = main.world.settle(Vector2(at.x, at.z), .7); var u := Field.spawn(q[0], main.world.at(c.x, c.y), Data.HUMAN, maxi(1, Game.level - 1)); u.worth = .35; u.awake = false; u.route = [o() + d * 60.0 + s * lane * .7, o() + d * 6.0 + s * randf_range(-4, 4)]; u.march = 3.2 + randf() * .5; u.set_meta("mercy", 1); foes.append(u); i += 1
	for k in [0, 0, 1, 2][mini(n, 3)]: var at: Vector3 = o() + d * 96.0 + s * [-12.0, 14.0][k]; var b := Mats.prop("belfry"); b.add_to_group("state"); main.add_child(b); b.global_position = main.world.ground(at); b.rotation.y = atan2(-d.x, -d.z); towers.append({"n": b, "hp": 2.6, "sh": 0.0, "s": [-12.0, 14.0][k]})
func update(dt: float) -> void:
	if not on or cam == null: return
	var p: Player = main.player; wait_ -= dt; _aim(); p.global_position = S().spot("engine", 0, 9.5); p.ess = Game.max_ess(); var j := Input.get_vector("look_l", "look_r", "look_u", "look_d"); yaw -= j.x * dt * .7; range_ -= j.y * dt * 42.0; var w := Input.get_vector("left", "right", "up", "down"); yaw -= w.x * dt * .5; range_ -= w.y * dt * 34.0
	for f in fires:
		f.t -= dt; f.k -= dt; if f.k <= 0: f.k = .5; for u in Field.within(f.p, Data.UNDEAD, 4.6): if u is Unit: u.take(Data.hp("guard", Game.level) * .09, null, {"nb": true, "dot": true})
		if f.t <= 0 and is_instance_valid(f.n): f.n.queue_free()
	fires = fires.filter(func(f): return f.t > 0)
	for u in foes:
		if not is_instance_valid(u) or not u.has_meta("mercy"): continue
		if u.dead: u.remove_meta("mercy"); felled += 1; continue
		if u.flat(o()) < 9.0: hp -= 5.0; Fx.shake(.2); Sfx.at("hit_metal", o(), 2, .6); u.remove_meta("mercy"); u.remove()
		elif u.target == p or u.target == null: u.target = null; u.awake = false
	for t in towers.duplicate():
		if not is_instance_valid(t.n): towers.erase(t); continue
		t.sh -= dt; var n: Node3D = t.n; var q := n.global_position - fwd * dt * 2.7; n.global_position = main.world.ground(q) + Vector3(sin(q.x * 9.0) * .06 * float(t.sh > 0), 0, 0); if Vector2(q.x - o().x, q.z - o().z).length() < 13.0: hp -= 30.0; Fx.shake(.8); _topple(t); felled -= 6
	foes = foes.filter(func(u): return is_instance_valid(u) and not u.gone); var up := foes.filter(func(u): return u.has_meta("mercy")).size() + towers.size(); var M: Meter = main.hud.meter; M.lo = 0.0; M.hi = clampf(hp / 100.0, 0, 1); M.v = clampf(1.0 - wait_ / float(AMMO[kind][2]), 0, 1); M.bad = wait_ > 0; M.head = "%s%s   -   %d still coming" % [AMMO[kind][0], " (%d left)" % left[kind] if kind > 0 else "", up]; M.foot = "    ".join(range(4).map(func(i): return "%d %s" % [i + 1, AMMO[i][0]])) + "    Space: leave"
	M.dots = foes.filter(func(u): return is_instance_valid(u) and not u.dead and not cam.is_position_behind(u.global_position)).map(func(u): return [cam.unproject_position(u.global_position + Vector3.UP * 2.3), Color(1, .85, .55, .95) if u.has_meta("mercy") else Color(.4, 1, .7, .95), 6.0]) + towers.filter(func(t): return is_instance_valid(t.n)).map(func(t): return [cam.unproject_position(t.n.global_position + Vector3.UP * 12.0), Color(1, .6, .2), 9.0]) + [[cam.unproject_position(target() + Vector3.UP * .5), Color(1, 1, 1) if wait_ <= 0 else Color(.6, .6, .6, .7), 7.0]]
	var L := PackedVector2Array(); var tg := target(); for i in 25: var g := i * TAU / 24; L.append(cam.unproject_position(tg + Vector3(sin(g) * float(AMMO[kind][3]), .6, cos(g) * float(AMMO[kind][3]))))
	M.loop = L; M.loop_col = Color(.5, 1, .75) if wait_ <= 0 else Color(.7, .7, .7, .6)
	if hp <= 0: over(false); return
	if up == 0:
		rest_ -= dt; if rest_ > 0: return
		if wave >= WAVES.size(): over(true); return
		rest_ = 1.6; _send(wave); wave += 1; if wave == 3: main.director.voice("gn2")
		for i in [1, 2, 3]: if wave > 1: left[i] = mini(left[i] + 2, AMMO[i][1])
