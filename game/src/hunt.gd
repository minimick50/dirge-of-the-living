class_name Hunt extends Node
## The White Hart. Bram Thorne looked for it for thirty years, and was very glad not to find it

const LEGS := [["It has been here", "hh2"], ["Three of the Huntsmaster's people, round a cold fire. None of them looks unhappy", ""]]
var main: Node; var on := false; var path: Array = []; var bits: Array = []; var beast: Hart; var ghost: Puppet; var said := {}; var busy := false; var cool := 0.0

func stage() -> int: return int(Game.flags.get("hart", 0))
func ready_() -> bool: return Game.has("boss_bram") and not Game.has("hart_done")
func place() -> void:
	on = false; beast = null; ghost = null; bits = []; said = {}; busy = false; main.atmos.held.erase(2); if Game.has("hart_done") and int(Game.flags.hart_done) == 2: _left()
	var h: Vector3 = main.where("lodge"); var s: Vector2 = main.world.settle(Vector2(h.x + 7.0, h.z + 9.0), .7); var p: Vector3 = main.world.at(s.x, s.y); main.thing(p, 3.4, func(): return "Read what Bram wrote about it" if stage() == 0 else "Go out after it again", func(): begin(), func(): return ready_() and not on, Color(.6, .85, 1.0))
	if ready_(): var m := Mats.prop("notice_board"); m.add_to_group("state"); main.add_child(m); m.global_position = p + Vector3(0, 0, -.9)
func begin() -> void:
	if on or not ready_(): return
	on = true; Game.put("hart", maxi(stage(), 1)); main.atmos.held[2] = 3; Sfx.ui("page"); if not Game.has("hh_met"): Game.put("hh_met"); main.director.voice("hh1")
	main.hud.hint("SEVENTEEN HANDS, AND WHITE. ONLY AT NIGHT. FLOWERS WHERE IT HAS BEEN.\nI HAVE TOLD THE LADS IT IS NOT REAL.\nFollow the flowers. Do not run when you are close to it.", 14); _lay()
func _lay() -> void:
	## the same way through the wood every time: four places, and flowers from each to the next
	for m in bits: if is_instance_valid(m): m.queue_free()
	bits = []; path = []; var W: World = main.world; var rn := RandomNumberGenerator.new(); rn.seed = 77; var at: Vector3 = main.where("lodge"); at = W.at(W.settle(Vector2(at.x + 10.0, at.z + 14.0), 1.0).x, W.settle(Vector2(at.x + 10.0, at.z + 14.0), 1.0).y); path.append(at); var end: Vector3 = main.where("stones"); var side := (end - at).normalized().rotated(Vector3.UP, PI / 2)
	for i in [1, 2, 3]:
		var best := at.lerp(end, i / 4.0); var bd := 1e9
		for k in 400:
			var q: Vector3 = at.lerp(end, i / 4.0) + side * ([26.0, -24.0, 20.0][i - 1]) + Vector3(rn.randf_range(-22, 22), 0, rn.randf_range(-22, 22)); if W.region_at(q.x, q.z) != 2 or W.h(q.x, q.z) < 1.5 or W.grad(q.x, q.z).length() > .35 or W.info.camps.any(func(c): return Vector2(c.x - q.x, c.z - q.z).length() < 24.0): continue
			var bad := 0.0
			for z in 10: var u := Vector2(q.x + sin(z * .63) * 3.4, q.z + cos(z * .63) * 3.4); bad += W.push(u, .7).distance_to(u)
			if bad < bd: bd = bad; best = q
			if bad < .05: break
		path.append(W.ground(best))
	path.append(W.ground(end))
	for i in range(maxi(stage() - 1, 0), path.size() - 1): _trail(i)
	_scene()
func _trail(i: int) -> void:
	var a: Vector3 = path[i]; var b: Vector3 = path[i + 1]; var L := a.distance_to(b); var s := (b - a).normalized().rotated(Vector3.UP, PI / 2); var n := int(L / 5.2)
	for k in range(1, n):
		var u := float(k) / n; var q := a.lerp(b, u) + s * sin(u * PI * 2.0 + i) * 6.0; var z: Vector2 = main.world.settle(Vector2(q.x, q.z), .5)
		for j in 3: var m := Mats.prop("hartsfoot"); m.add_to_group("state"); main.add_child(m); m.global_position = main.world.at(z.x + sin(j * 2.1) * .7, z.y + cos(j * 2.1) * .7); m.rotation.y = j * 1.7; m.scale = Vector3.ONE * (1.6 - .25 * j); m.set_meta("leg", i); bits.append(m); m.visibility_range_end = 75.0
		if k % 2 == 0: var l := OmniLight3D.new(); l.light_color = Color(.55, .82, 1.0); l.light_energy = 1.5; l.omni_range = 6.5; l.distance_fade_enabled = true; l.distance_fade_begin = 50; l.add_to_group("state"); main.add_child(l); l.global_position = main.world.at(z.x, z.y) + Vector3(0, .8, 0); l.set_meta("leg", i); bits.append(l)
func _scene() -> void:
	## what is waiting at each of them
	if path.size() < 5: return
	var f := _at
	f.call(1, "stump", Vector3(1.4, 0, 0), .4, 1.3); f.call(1, "log", Vector3(-1.8, 0, 1.2), 1.0); for i in 5: f.call(1, "hartsfoot", Vector3(sin(i * 1.2) * 1.6, 0, cos(i * 1.2) * 1.6), i, 1.8)
	f.call(2, "campfire", Vector3.ZERO, 0, .8); for i in 6: f.call(2, "hartsfoot", Vector3(sin(i * 1.05) * 2.0, 0, cos(i * 1.05) * 2.0), i, 1.9)
	for i in 8: f.call(4, "hartsfoot", Vector3(sin(i * .785) * 5.0, 0, cos(i * .785) * 5.0), i, 2.0)
	if stage() <= 2 and not Game.has("hart_men"): for i in 3: var a := i * 2.1; var u := Field.spawn(["archer", "guard", "archer"][i], path[2] + Vector3(sin(a), 0, cos(a)) * 2.6, Data.HUMAN, 15); u.worth = 0.0; u.take(1e9, null, {"nb": true})
	Game.put("hart_men")
	if stage() <= 3: ghost = Puppet.new(); ghost.add_to_group("state"); main.add_child(ghost); ghost.setup("hart"); ghost.scale = Vector3.ONE * 1.3; ghost.global_position = path[3]; ghost.rotation.y = randf() * TAU; ghost.play("idle", .8, 0); bits.append(ghost)
func _at(i: int, n: String, off: Vector3, y: float, k := 1.0) -> void: var m := Mats.prop(n); m.add_to_group("state"); main.add_child(m); m.global_transform = Transform3D(Basis(Vector3.UP, y).scaled(Vector3.ONE * k), main.world.ground(path[i] + off)); bits.append(m)
func update(dt: float) -> void:
	if not on and ready_() and not Game.has("hh_told") and main.fight_hold <= 0 and not main.director.on and not main.dying and Game.time - float(Game.flags.get("mind_t", 0.0)) > 20.0:
		var z: Vector3 = main.player.global_position
		if main.world.region_at(z.x, z.z) == 2: Game.put("hh_told"); main.hud.hint("There is a board outside the Huntsmaster's lodge, with a page on it that he did not show anybody. It is marked in pale blue on your compass.", 10)
	cool -= dt; if not on or busy or main.director.on or main.dying: return
	var p: Vector3 = main.player.global_position; if main.world.region_at(p.x, p.z) != 2 or Vector2(p.x, p.z).length() < 190:
		if path.is_empty() or p.distance_to(path[0]) > 260.0: over()
		return
	var s := stage(); if s < 1 or s > 4 or path.size() < 5: return
	if s < 4:
		var at: Vector3 = path[s]; var d := p.distance_to(at)
		if s == 3 and is_instance_valid(ghost):
			var to := p - ghost.global_position; ghost.rotation.y = lerp_angle(ghost.rotation.y, atan2(to.x, to.z), 1.0 - exp(-dt * .8)); if d < 40 and not said.has("near"): said["near"] = 1; main.director.voice("hh3")
			if d < 15.0 or d < 30.0 and main.player.speed_now > 5.6: _bolt(); return
		elif d < 9.0: _next(s)
	elif beast == null and p.distance_to(path[4]) < 15.0 and cool <= 0: _stand()
func _next(s: int) -> void:
	Game.put("hart", s + 1); Game.toast.emit(LEGS[s - 1][0], "quest"); if LEGS[s - 1][1] != "": main.director.voice(LEGS[s - 1][1])
	Game.gain(20 * Game.level); Sfx.ui("choir_hit", -14); Game.save_game()
func _bolt() -> void:
	busy = true; Game.put("hart", 4); Sfx.at("howl", ghost.global_position, -4, .6); var a := ghost.global_position; var b: Vector3 = path[4]; ghost.play("roar", 1.4, .1, true); await get_tree().create_timer(.9, false).timeout; if not is_instance_valid(ghost): busy = false; return
	ghost.rotation.y = atan2(b.x - a.x, b.z - a.z); ghost.play("run", 1.8, .2); var tw := ghost.create_tween(); tw.tween_method(func(k: float): ghost.global_position = main.world.ground(a.lerp(b, k)), 0.0, 1.0, a.distance_to(b) / 17.0); await tw.finished; if is_instance_valid(ghost): ghost.queue_free()
	ghost = null; Game.toast.emit("It has let you see which way it went", "quest"); busy = false
func _stand() -> void:
	busy = true; main.director.voice("hh4"); Sfx.play_music("dread", 1.0); beast = Field.spawn("hart", path[4], Data.HUMAN, maxi(16, Game.level)); beast.scale = Vector3.ONE; beast.puppet.scale = Vector3.ONE * 1.42; beast.invuln = 2.6; var to: Vector3 = main.player.global_position - beast.global_position; beast.rotation.y = atan2(to.x, to.z); beast.puppet.play("roar", .7, 0, true); Sfx.at("howl", beast.global_position, 4, .5); Fx.shake(.4); var l := OmniLight3D.new(); l.light_color = Color(.6, .85, 1.0); l.light_energy = 3.2; l.omni_range = 13; beast.add_child(l); l.position.y = 2.6
	main.hud.boss = beast; main.hud.boss_n.text = "The White Hart"; main.hud.boss_t.text = "Nobody's"; main.hud.banner("The White Hart", "It has heard of you", "", 3.0); main.fight_hold = 5.0; await get_tree().create_timer(2.4, false).timeout; if is_instance_valid(beast): beast.awake_ = true
	busy = false
func fell() -> void:
	busy = true; main.hud.boss = null; Sfx.play_music("softly", 1.5); Engine.time_scale = .35; await get_tree().create_timer(.6, true, false, true).timeout; Engine.time_scale = 1.0; main.player.invuln = 6.0; Game.toast.emit("It has stopped. It is only looking at you.", "quest"); main.director.voice("hh5"); await get_tree().create_timer(6.4, false).timeout
	while main.dying or main.player.dead: await get_tree().process_frame
	get_tree().paused = true; var c: int = await main.menu.choose("The White Hart", ["You will carry me.   (you ride it from now on, and it is faster)", "Leave it be.   (a long white hair, and the wood keeps its flowers)"]); get_tree().paused = false; Game.put("hart_done", c + 1); var p: Vector3 = beast.global_position if is_instance_valid(beast) else path[4]
	if c == 0:
		main.director.voice("hh6"); main.player.act("raise", .8); Fx.sigil(p, 5, .5, 1.6); Fx.pillar(p, Fx.SOUL, 12, 1.4, 1.6); Sfx.at("raise", p, 2); if is_instance_valid(beast): beast.puppet.fade("undeath", 0.0, 1.0, 1.4)
		Game.put("mount", 1); Game.put("steed"); await get_tree().create_timer(2.4, false).timeout; main.hud.hint("Press H to ride. It goes faster than anything on a road has any right to.", 8)
	else:
		main.director.voice("hh7"); Game.give("ch23"); Game.points += 2; Game.toast.emit("+2 skill points", "soul"); if is_instance_valid(beast): var a := beast.global_position; var f: Vector3 = a - main.player.global_position; f.y = 0; f = f.normalized(); beast.puppet.play("walk", 1.0, .5); beast.rotation.y = atan2(f.x, f.z); var tw := beast.create_tween(); tw.tween_method(func(k: float): beast.global_position = main.world.ground(a + f * k * 26.0), 0.0, 1.0, 9.0); await tw.finished
		_left()
	if is_instance_valid(beast): beast.puppet.fade("dissolve", 0.0, 1.0, 1.2); await get_tree().create_timer(1.3, false).timeout; if is_instance_valid(beast): beast.remove()
	beast = null; Game.gain(int(Data.need(Game.level) * .35)); Game.souls += 900; Game.toast.emit("+900 souls", "soul"); main.atmos.held.erase(2); on = false; busy = false; main.fight_hold = 0.0; Game.changed.emit(); Game.save_game()
func _left() -> void:
	## it was here first, and it does not mind you
	var W: World = main.world; var rn := RandomNumberGenerator.new(); rn.seed = 78; var ts := []
	for i in 900:
		if ts.size() >= 260: break
		var g := deg_to_rad(-120.0 + rn.randf_range(-30, 30)); var r := rn.randf_range(210, 530); var x := sin(g) * r; var z := cos(g) * r; if W.region_at(x, z) != 2 or W.h(x, z) < 1.3 or W.grad(x, z).length() > .5: continue
		for j in 3: var u := x + rn.randf_range(-1.6, 1.6); var v := z + rn.randf_range(-1.6, 1.6); ts.append(Transform3D(Basis(Vector3.UP, rn.randf() * TAU).scaled(Vector3.ONE * rn.randf_range(1.2, 2.0)), Vector3(u, W.h(u, v), v)))
	if not W.nodes.has("hartsfoot"): W._lay("hartsfoot", ts, 80, {})
func over() -> void:
	## it can wait
	if not on: return
	on = false; busy = false; main.atmos.held.erase(2); if is_instance_valid(beast): beast.remove(); main.hud.boss = null
	beast = null; cool = 4.0
	for m in bits: if is_instance_valid(m): m.queue_free()
	bits = []; ghost = null; if stage() == 4: Game.put("hart", 3)
func markers() -> Array:
	if not on and ready_() and not main.dying: var p: Vector3 = main.player.global_position; return [{"pos": main.where("lodge") + Vector3(7, 0, 9), "col": Color(.6, .85, 1.0), "s": 5.0}] if main.world.region_at(p.x, p.z) == 2 else []
	if not on or path.size() < 5: return []
	return [{"pos": path[mini(stage(), 4)], "col": Color(.6, .85, 1.0), "s": 5.0}] if stage() < 5 and main.player.global_position.distance_to(path[mini(stage(), 4)]) < 60.0 else []
