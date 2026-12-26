class_name Hart extends Unit
## It is not one of theirs, and it is not one of yours. It is only very large, and very old, and has noticed you

var doing := ""; var clock := 1.6; var way := Vector3.ZERO; var hurt: Array = []; var side := 1.0; var herds := 0; var kneeling := false; var awake_ := false

func brain(_dt: float) -> void: pass
func tick(dt: float) -> void:
	cd -= dt; invuln -= dt; curse -= dt; busy = 0.0; if knock.length_squared() > .01: knock = Vector3.ZERO  # nothing pushes it anywhere
	visible = true; if kneeling or dead or not awake_ or Game.player == null: return
	clock -= dt; var p: Vector3 = Game.player.global_position; var d := flat(p)
	match doing:
		"": # round you, at its own pace, with its head up
			var to := p - global_position; to.y = 0; var round_ := to.normalized().rotated(Vector3.UP, side * (1.25 if d < 16.0 else .7)); _step(round_, 6.4 if d > 9.0 else 8.6, dt); puppet.play("run", 1.15, .25)
			if clock <= 0: _choose(d)
		"aim":
			turn(p, dt * 1.3); if clock <= 0: doing = "go"; clock = 1.15; hurt = []; way = Vector3(sin(rotation.y), 0, cos(rotation.y)); puppet.play("run", 2.1, .1); Sfx.at("whinny", global_position, 0, .5)
		"go":
			var was := global_position; _step(way, 21.0, dt, false); if int(clock * 12) % 2 == 0: Fx.dust(global_position, .8, 3)
			for u in Field.within(global_position + way * 1.2, team, 1.7): if not u in hurt: hurt.append(u); u.take(dmg * (1.0 if u is Unit else .8), self, {"knock": 13.0, "nb": true}); Sfx.at("hit_flesh", u.global_position, 0, .6); Fx.shake(.4)
			if clock <= 0 or was.distance_to(global_position) < 21.0 * dt * .3: _rest_(1.2)
		"still": if clock <= 0: _rest_(.4)
func _step(v: Vector3, sp: float, dt: float, face := true) -> void:
	global_position = World.I.walk(global_position, Vector2(v.x, v.z) * sp * dt, .9); var y := atan2(v.x, v.z); if face: rotation.y = lerp_angle(rotation.y, y, 1.0 - exp(-dt * 5.0))
	speed_now = sp
func _rest_(t: float) -> void: doing = ""; clock = t + randf_range(.4, 1.4); if randf() < .5: side = -side
func _choose(d: float) -> void:
	var q := hp / mhp
	if herds == 0 and q < .66 or herds == 1 and q < .33: herds += 1; _herd(); return
	if randf() < .42 and d < 34: _bloom()
	else: doing = "aim"; clock = 1.0 - .25 * float(q < .4); puppet.play("roar", 1.5, .12, true); Sfx.at("howl", global_position, -2, .55); var f: Vector3 = Game.player.global_position - global_position; f.y = 0; f = f.normalized(); for i in 8: Fx.telegraph(global_position + f * (3.0 + i * 2.9), 1.5, 1.0, Color(.6, .85, 1.0))
func _bloom() -> void:
	## flowers, under whoever has been standing still. It is the only thing it knows how to do to the dead
	doing = "still"; clock = 2.0; puppet.play("roar", 1.0, .15, true); Sfx.at("choir_hit", global_position, -4, .8); var L: Array = Field.foes_of(team).filter(func(u): return u.global_position.distance_to(global_position) < 34.0); L.shuffle(); var at: Array = [Game.player.global_position]
	for u in L.slice(0, 6): at.append(u.global_position)
	for q in at: Fx.telegraph(q, 2.5, 1.2, Color(.75, .92, 1.0))
	await get_tree().create_timer(1.2, false).timeout; if not is_inside_tree() or kneeling: return
	for q in at:
		for i in 4: var m := Mats.prop("hartsfoot"); m.add_to_group("state"); get_parent().add_child(m); m.global_position = World.I.ground(q + Vector3(sin(i * 1.6), 0, cos(i * 1.6)) * randf_range(.5, 1.9)); m.rotation.y = randf() * TAU; m.scale = Vector3.ONE * .01; var tw := m.create_tween(); tw.tween_property(m, "scale", Vector3.ONE * randf_range(1.2, 2.0), .35).set_trans(Tween.TRANS_BACK); tw.tween_interval(5.0); tw.tween_property(m, "scale", Vector3.ONE * .01, .8); tw.tween_callback(m.queue_free)
		Fx.light(q, Color(.6, .85, 1.0), 3.0, .8, 8.0)
		for u in Field.within(q, team, 2.5):
			if u is Unit:
				u.take(dmg * .5, self, {"nb": true})
				if not u.dead: u.busy = 3.4; u.target = null; u.puppet.play(u.def.get("idle", "idle"), .2, .4); u.puppet.fade("flash", .8, 0.0, 1.2)
			else: u.take(dmg * .35, self, {"nb": true}); u.ess = maxf(0.0, u.ess - 35.0)
func _herd() -> void:
	## everything it was ever the father of
	doing = "still"; clock = 3.4; puppet.play("roar", .7, .15, true); Sfx.ui("howl", 2); Fx.shake(.5); var c: Vector3 = Game.player.global_position; var a := randf() * TAU; var f := Vector3(sin(a), 0, cos(a)); var s := Vector3(-f.z, 0, f.x); var lanes := [-10.0, -6.0, -2.0, 2.0, 6.0, 10.0]; lanes.shuffle(); lanes = lanes.slice(0, 4 + int(herds > 1))
	for k in lanes: for i in 9: Fx.telegraph(World.I.ground(c + s * k + f * (i - 4) * 4.0), 1.7, 1.5, Color(.6, .85, 1.0))
	await get_tree().create_timer(1.35, false).timeout; if not is_inside_tree() or kneeling: return
	for k in lanes:
		var g := Puppet.new(); g.add_to_group("state"); get_parent().add_child(g); g.setup("hart"); g.scale = Vector3.ONE * .95; g.param("dye", Color(.5, .8, 1.3)); g.param("rim", Color(.6, .9, 1.0, 1.0)); g.param("dissolve", .35); g.play("run", 1.7, 0); g.anim.advance(randf()); g.rotation.y = a; var from: Vector3 = c + s * k - f * 26.0; var hit_ := []
		var tw := g.create_tween(); tw.tween_method(func(q: float):
			g.global_position = World.I.ground(from + f * q * 52.0)
			for u in Field.within(g.global_position, team, 1.5): if not u in hit_: hit_.append(u); u.take(dmg * .7, self, {"knock": 9.0, "nb": true}), 0.0, 1.0, 1.9)
		tw.tween_callback(g.queue_free)
	Sfx.at("quake", c, 2, 1.3)
func die(_by: Node) -> void:
	if kneeling: return
	kneeling = true; hp = 1.0; invuln = 1e9; doing = ""; puppet.play("idle", .5, .8); Game.main.hunt.fell()
