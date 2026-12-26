extends Node
# test=crypts only=0..5 [fight=1] [own=1] : each of the six, walked through by whoever is waiting in it, with the real controls. fight=1 leaves everybody else in, own=1 is at the level that it opens at, bold=1 never puts the shield up
var main: Node; var bad := 0; var p: Player; var K: Crypt; var B: Borrow; var low := 1.0
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, true).timeout
func put(k: int, down: bool): var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e)
func press(k: int, t := .1): put(k, true); await wait(t); put(k, false); await wait(.06)
func mouse(b: int, d: bool): var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = d; Input.parse_input_event(e)
func click(b: int, t := .1): mouse(b, true); await wait(t); mouse(b, false); await wait(.05)
func me() -> Vector3: return K.u.global_position if is_instance_valid(K.u) else p.global_position
func look(q: Vector3) -> void: var d := q - p.cam.global_position if false else q - me(); p.yaw = atan2(-d.x, -d.z)
func walk(x: float, z: float, near := .7, secs := 9.0) -> bool:
	## as far as a tile, on foot
	var q := K.C(x, z); var t := 0.0; put(KEY_W, true)
	while t < secs and K.on and Vector2(q.x - me().x, q.z - me().z).length() > near:
		look(q); await get_tree().process_frame; t += get_process_delta_time()
		if arg("fight") and int(t * 5.0) != int((t - get_process_delta_time()) * 5.0): await scrap()
	put(KEY_W, false); await wait(.12); var r := Vector2(q.x - me().x, q.z - me().z).length() <= near + .8; if not r and K.on: print("      stuck on the way to ", x, ", ", z, " at ", (me() - K.C(7, 7)) / 6.0 + Vector3(7, 0, 7), " hole ", K.hole.get(K.tile_of(me()), "-"), " life ", int(100.0 * K.u.hp / K.u.mhp), "%  busy ", snappedf(K.u.busy, .1), " root ", K.u.root_t, " foes ", K.left(), " near ", Field.within(me(), Data.UNDEAD, 3.0).size(), " act ", B.act_t, " draw ", B.draw)
	return r
func over_(x: float, z: float) -> void:
	## run at it, and jump from the last of the floor
	var q := K.C(x, z); put(KEY_W, true); put(KEY_SHIFT, true); var t := 0.0
	while t < 3.0 and K.on:
		look(q); await get_tree().process_frame; t += get_process_delta_time(); var f: Vector3 = (q - me()); f.y = 0; f = f.normalized()
		if B.on() and B.hop.is_empty() and K.gap(K.tile_of(me() + f * (.6 + K.u.radius))) and B.cd[2] <= 0: await press(KEY_SPACE, .06); break
	while B.on() and not B.hop.is_empty(): await get_tree().process_frame
	put(KEY_W, false); put(KEY_SHIFT, false); await wait(.1)
func under(x: float, z: float) -> void:
	## into the ground, and up again over there
	while B.cd[2] > 0: await get_tree().process_frame
	look(K.C(x, z)); put(KEY_W, true); put(KEY_SPACE, true); var t := 0.0
	while t < 2.5 and Vector2(K.C(x, z).x - me().x, K.C(x, z).z - me().z).length() > .8: look(K.C(x, z)); await get_tree().process_frame; t += get_process_delta_time()
	put(KEY_SPACE, false); put(KEY_W, false); await wait(.35)
func _process(_dt) -> void: if K and K.on and is_instance_valid(K.u): low = minf(low, K.u.hp / K.u.mhp)
func arg(k: String) -> bool: return main.auto.has(k)
func scrap() -> void:
	## anybody close enough to hit
	var R: float = {2: 24.0, 3: 15.0, 4: 40.0}.get(K.i, 3.4); var n: Unit = null; var bd := R
	for w in Field.units: if w.team == Data.HUMAN and not w.dead and w.invuln < 1e6 and w.flat(me()) < bd and (R < 4.0 or main.deep.sees(me(), w.global_position)): bd = w.flat(me()); n = w
	if n == null or not B.on() or K.busy: return
	put(KEY_W, false); var t := 0.0
	while is_instance_valid(n) and not n.dead and t < 6.0 and B.on() and not K.busy and me().distance_to(n.global_position) < R + 4.0:
		var q: Vector3 = n.global_position + Vector3(0, 1.1, 0); look(q); var o := p.cam.global_position; p.pitch = atan2(q.y - o.y, Vector2(q.x - o.x, q.z - o.z).length()); p.yaw = atan2(-(q.x - o.x), -(q.z - o.z)); var far: bool = me().distance_to(n.global_position) > 2.6 and K.i != 2 and K.i != 3; if K.i == 4 and not arg("bold") and n.hit_t > 0 and n.hit_t < .45 and not far: mouse(MOUSE_BUTTON_RIGHT, true); await wait(.5); mouse(MOUSE_BUTTON_RIGHT, false); t += .5; continue
		if far: put(KEY_W, true); await wait(.12); put(KEY_W, false); t += .12
		else: await click(MOUSE_BUTTON_LEFT, .95 if K.i == 2 else .08); t += 1.1 if K.i == 2 else .2
		if randf() < .1 and B.cd[1] <= 0: await click(MOUSE_BUTTON_RIGHT, .06)
	put(KEY_W, true)
func use() -> void: await wait(.1); await press(KEY_E, .08); await wait(.3)
func aim_at(q: Vector3) -> void:
	for i in 30: var o := p.cam.global_position; var d := q - o; p.yaw = atan2(-d.x, -d.z); p.pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1.25, .7); await get_tree().process_frame
func shoot(r: Dictionary) -> void:
	var t := 0; if arg("fight"): for k in 6: await scrap(); put(KEY_W, false)
	while r.up and t < 5: mouse(MOUSE_BUTTON_LEFT, true); await aim_at(r.p); await wait(1.0); await aim_at(r.p); mouse(MOUSE_BUTTON_LEFT, false); await wait(1.4); t += 1
	print("      rope in ", t, " shots")
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); p = Game.player; K = main.crypt; B = main.borrow; Game.step = 5; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; p.control = true; Game.level = 24; for c in main.camps: Game.put("camp_" + c)
	var L := range(6) if not main.auto.has("only") else Array(str(main.auto.only).split(",")).map(func(q): return int(q))
	for r in L:
		if arg("own"): Game.level = Crypt.LV[r]
		p.global_position = main.world.ground(K.doors[r]); main.fight_hold = 0; await wait(.4); ok(main.nearest_thing(p.global_position).get("text", Callable()) is Callable and K.doors[r].distance_to(p.global_position) < 1.0, "%s: a door, and you can stand at it" % Crypt.NAME[r]); Game.put("w_test"); var t0 := Game.time; low = 1.0; Game.save_game(); await press(KEY_E, .1); var t := 0.0
		while not B.on() and t < 6.0: await wait(.1); t += .1
		ok(B.on() and B.bound and K.on and K.i == r, "   in, as %s" % (B._name(B.u) if B.on() else "nobody")); if not B.on(): continue
		await wait(.8); if not arg("fight") and r != 4: for w in K.foes: if is_instance_valid(w): w.remove()
		p.pitch = -.2; ok(me().distance_to(main.deep.start_at) < 1.0, "   standing at the foot of the steps"); var n0 := Crypt.count(); await call(["drain", "warren", "gallery", "quiet", "vigil", "slag"][r]); t = 0.0
		while K.on and t < 8.0: await wait(.2); t += .2
		ok(Crypt.has_(r) and Crypt.count() == n0 + 1 and not main.deep.on and not B.on() and not p.away, "   out, with %s, in %d s   (%d falls, never under %d%%)" % [Crypt.BONE[r][0], int(Game.time - t0), K.falls, int(low * 100)]); ok(Game.roster.any(func(e): return str(e.get("bound", "")) == "wy%d" % r), "   and with %s" % Crypt.DEAD[r].name); await wait(1.2); ok(p.control and p.puppet.visible and p.global_position.distance_to(K.doors[r]) < 5.0, "   back at the door, as yourself")
	print("RESULT failures: ", bad); get_tree().quit()
func drain() -> void:
	await walk(7, 12); await walk(7, 11.2); put(KEY_W, true); await wait(1.0); put(KEY_W, false); ok(me().z > K.C(7, 10.6).z, "   the bars hold"); await under(7, 9.9); ok(me().z < K.C(7, 10.4).z, "   and under them")
	await walk(4, 9.6); await under(4, 8); await walk(4, 7.1); await under(5.2, 5.4) if false else await walk(5, 6.0); await walk(7, 5.9); await walk(9, 5.3); await under(9, 2.8); ok(me().z < K.C(9, 3.4).z, "   under the last of them"); await walk(9, 2.6); await walk(7.5, .75, .8); await use()
func warren() -> void:
	if main.auto.has("nell"): pass
	await walk(5, 11.2); await over_(5, 9); ok(me().z < K.C(5, 9.7).z, "   over the first hole"); await walk(5, 8.2); await over_(5, 6); await walk(3, 6.0); await over_(3, 4); ok(me().z < K.C(3, 4.6).z, "   over two more"); await walk(4, 3.6); await walk(4.7, 2.1); await over_(8.4, 2); await walk(9, 1.8); ok(me().x > K.C(8.5, 2).x, "   across what falls away"); await walk(11, 1.0, 1.0)
	if main.auto.has("nell"): await walk(9.8, 1.0, 1.0); await use(); var t := 0.0; while K.busy and t < 12: await wait(.2); t += .2
	if main.auto.has("nell"): ok(Game.has("wy_nell"), "   she has not forgotten"); await walk(11, 1.0, 1.0)
	await use(); ok(K.said.has("bone"), "   and it has got hold of it"); await walk(12, 2.2, .6)
	for z in [[3.2, 5], [6.2, 8], [9.2, 11]]: await walk(12, z[0], .7, 3.0); await over_(12, z[1])
	await walk(12, 12, 1.0, 3.0); await walk(8, 12, 1.0, 5.0); await walk(6.6, 12, 1.0, 4.0)
func gallery() -> void:
	await walk(7, 12); await walk(7, 11.2); await shoot(K.ropes[0]); await wait(1.0); ok(not K.gap(Vector2i(7, 10)), "   the bridge is down"); await walk(7, 9); ok(me().z < K.C(7, 9.5).z, "   and across it"); await walk(7, 7.4); await walk(5, 7.2); await shoot(K.ropes[2]); await shoot(K.ropes[1]); await wait(1.0); ok(not K.gap(Vector2i(4, 5)), "   and the long one"); await walk(4, 7.2, .5); await walk(4, 4.4, .6); ok(me().z < K.C(4, 4.6).z, "   and across that"); await walk(7, 4.2); await walk(7, 2.4)
	for r in K.ropes.slice(4): await shoot(r); for w in K.foes: if is_instance_valid(w) and not arg("fight"): w.remove()
	ok(K.can_take(), "   the wing is down"); await wait(2.0); if arg("fight"): for k in 9: await scrap(); put(KEY_W, false)
	await walk(6.5, 1.6, .8); await use()
func through(x: float, z: float) -> void: look(K.C(x, z)); await wait(.05); put(KEY_W, true); await wait(.1); await press(KEY_SPACE, .06); await wait(.5); put(KEY_W, false); await wait(.1)
func quiet() -> void:
	await walk(7, 10.2); await through(7, 8.6); ok(me().z > K.C(7, 9.6).z, "   not through the gold ones"); await walk(5, 10.2); await through(5, 8.8); ok(me().z < K.C(5, 9.5).z, "   through one that nobody believes in"); await walk(4, 7.2); await through(4, 5.8); await walk(3.4, 5.6); await click(MOUSE_BUTTON_RIGHT); await wait(1.0); ok(not K.bells[0].up, "   one bell"); await walk(5, 5.2, .6); await through(6.6, 5.2); await walk(8.2, 5.6); await click(MOUSE_BUTTON_LEFT) if false else await wait(5.5); await click(MOUSE_BUTTON_RIGHT); await wait(1.0); await walk(9, 6.2, .7); await through(9, 7.7); await walk(9.4, 7.8); await wait(6.5); await click(MOUSE_BUTTON_RIGHT); await wait(1.0)
	ok(K.wards.is_empty(), "   three, and the gold has gone out"); await walk(8, 7.2, .7); await through(8, 5.6); await walk(7, 4.2, .7); await through(7, 2.6); ok(me().z < K.C(7, 3.5).z, "   and through that"); await walk(6.5, 1.75, .8); await use()
func vigil() -> void:
	await walk(7, 11.4); await walk(7, 9.4); var t := 0.0; var was := -1
	while K.on and not K.ready_ and t < 150.0:
		for w in K.wait:
			if not w.get("now", false) or not is_instance_valid(w.u): continue
			if K.duel != was: was = K.duel; print("      round ", was)
			if arg("fight"): await scrap(); put(KEY_W, false)
			else: w.u.invuln = 0; w.u.take(1e9, K.u, {"nb": true})
		await wait(.25); t += .25
	ok(K.ready_, "   all twelve of them have had their turn"); await walk(7, 3.4); await walk(7, 1.6, .6); await use()
func slag() -> void:
	await walk(7, 12.6); for i in 6: look(K.C(7, 11)); await click(MOUSE_BUTTON_LEFT); await wait(1.0); if not K.walls[0].up: break
	ok(not K.walls[0].up, "   that wall was only bricks"); await walk(7, 10.6); await walk(8, 10.3); for i in 6: look(K.C(8, 9)); await click(MOUSE_BUTTON_LEFT); await wait(1.0); if not K.walls[1].up: break
	await walk(8, 8.2); await over_(8, 6); ok(me().z < K.C(8, 6.6).z, "   over the hot part"); await walk(6, 5.2); await walk(6, 4.2); for i in 6: look(K.C(6, 3)); await click(MOUSE_BUTTON_LEFT); await wait(1.0); if not K.walls[2].up: break
	await walk(6, 3.2); for q in K.walls + K.walls: if q.k == "pin" and q.up:
		var c: Vector3 = (q.p - K.C(7, 7)) / 6.0 + Vector3(7, 0, 7); await walk(c.x, c.z + .5, .8); for i in 6: look(q.p); await click(MOUSE_BUTTON_LEFT); await wait(1.0); if not q.up: break
	for w in K.foes: if is_instance_valid(w) and not arg("fight"): w.remove()
	ok(K.ready_, "   and that is the last of the pins"); await walk(6.8, 1.6, 1.0); await use()
