extends Node
# test=wyrm part=1..4 [keep=1 end=1 | end=0] : the six pieces laid out, the raising, the calling, flying her about with the real keys, and everything that they send up
var main: Node; var bad := 0; var p: Player; var W: Wyrm; var A: Aloft; var keep := false; var c: Vector3
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, true).timeout
func put(k: int, down: bool): var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e)
func press(k: int, t := .1): put(k, true); await wait(t); put(k, false); await wait(.08)
func mouse(b: int, d: bool): var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = d; Input.parse_input_event(e)
func aim_at(q: Vector3) -> void: var o := p.cam.global_position; var d := q - o; p.yaw = atan2(-d.x, -d.z); p.pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1.25, .7)
func hunt(q: Callable, up: Callable, secs := 40.0, near := 34.0) -> float:
	## fly at something and burn it until it is not there
	var t := 0.0; put(KEY_W, true)
	while up.call() and t < secs and W.on:
		var g: Vector3 = q.call(); aim_at(g); var L := W.pos.distance_to(g); mouse(MOUSE_BUTTON_LEFT, L < near + 10.0); put(KEY_W, L > near); put(KEY_S, L < near * .6); put(KEY_SPACE, W.pos.y < g.y + 4.0 and L < 160.0 and t < secs * .8); await get_tree().process_frame; t += get_process_delta_time()
	mouse(MOUSE_BUTTON_LEFT, false); put(KEY_W, false); put(KEY_S, false); put(KEY_SPACE, false); return t
func up_at(q: Vector3) -> void: W.pos = q; W.hp = 1.0; W.speed = 20.0
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); p = Game.player; W = main.wyrm; A = main.sky; Game.step = 5; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; p.control = true; Game.level = 24; for c in main.camps: Game.put("camp_" + c)
	keep = main.auto.has("keep"); var L := str(main.auto.get("part", "1234")); c = main.world.ground(Vector3(0, 0, 300))
	if not "1" in L: for i in 6: Game.put("wy_b%d" % i)
	if not "1" in L: Game.put("wyrm", 1 + int(keep)); main.build_state(); p.global_position = main.world.ground(W.bed_at() + Vector3(0, 0, 9)); await wait(.3); W._aboard(W.pos + Vector3(0, 30, 0), 10.0)
	for k in 4: if str(k + 1) in L: await call(["ground", "people", "posts", "gale"][k])
	print("RESULT failures: ", bad); get_tree().quit()
func ground():
	p.global_position = main.world.ground(W.bed_at() + Vector3(9, 0, 12)); await wait(.3); await press(KEY_H, .8); ok(not W.on and not W.busy, "nobody comes, before there is anybody")
	for i in 6: Game.put("wy_b%d" % i); W.brought(); await wait(.15); ok(W.bed.size() == i + 1, "piece %d laid down" % (i + 1))
	for m in W.bed: var y: float = m.global_position.y - main.world.h(m.global_position.x, m.global_position.z); if absf(y) > 1.6: ok(false, "   one of them is %.1f off the ground" % y)
	p.global_position = main.world.ground(W.bed_at() + Basis(Vector3.UP, W.BED_YAW) * Vector3(0, 0, 9.5)); await wait(.3); ok(main.nearest_thing(p.global_position).size() > 0, "there is something to press there")
	await W.wake(); await wait(.5); ok(W.raised(), "up")
	ok(W.kept() == keep and W.P != null and W.state == "bed", "   and lying on the grass, %s" % ("herself" if W.kept() else "yours")); ok(p.control and not main.director.on, "   and you have your hands back")
	p.global_position = main.world.ground(main.where("start") + Vector3(20, 0, 20)); await wait(.5); var g0 := 0.0; for i in 200: await get_tree().process_frame; g0 += Performance.get_monitor(Performance.TIME_PROCESS)
	print("      %.1f ms of thinking to a frame, on the ground" % (g0 * 5.0)); var h0 := p.global_position; put(KEY_H, true); await wait(.8); put(KEY_H, false); var t := 0.0
	while not W.on and t < 6.0: await wait(.1); t += .1
	ok(W.on and p.away, "hold H, and she comes for you (%.1f s)" % t); p.pitch = .15; put(KEY_W, true); await wait(3.0); ok(W.pos.y > main.world.h(W.pos.x, W.pos.z) + 12.0 and W.speed > 22.0, "up and away: %.0f m up, %.0f m/s" % [W.pos.y - main.world.h(W.pos.x, W.pos.z), W.speed]); ok(p.global_position.distance_to(W.pos) < 1.0, "   with you on her")
	put(KEY_SHIFT, true); await wait(2.0); ok(W.speed > 36.0, "   faster: %.0f m/s" % W.speed); put(KEY_SHIFT, false); put(KEY_W, false); put(KEY_S, true); await wait(2.4); ok(W.speed < 9.0, "   and slower: %.0f m/s" % W.speed); put(KEY_S, false); var y0 := W.pos.y; put(KEY_SPACE, true); await wait(1.4); put(KEY_SPACE, false); ok(W.pos.y > y0 + 6.0, "   and straight up, %.0f m" % (W.pos.y - y0))
	Game.save_game(); ok(Game.pos.distance_to(h0) < 4.0, "it is where you got on that is remembered")
	var lo := 1e9; var tt := 0.0; put(KEY_W, true); put(KEY_SHIFT, true); p.pitch = -.5
	var c0 := 0.0; var c1 := 0
	while tt < 14.0: p.yaw += get_process_delta_time() * .25; await get_tree().process_frame; c0 += Performance.get_monitor(Performance.TIME_PROCESS); c1 += 1; tt += get_process_delta_time(); lo = minf(lo, W.pos.y - main.world.h(W.pos.x, W.pos.z)); if not W.on: break
	print("      %.1f ms of thinking to a frame, up there" % (c0 / c1 * 1000.0))
	put(KEY_W, false); put(KEY_SHIFT, false); ok(lo > 1.4 and W.on, "nose down for fourteen seconds, and never in the ground (%.1f m at the least)" % lo)
func people():
	var tt := 0.0; var t := 0.0; up_at(c + Vector3(0, 22, 26)); await wait(.2); var L := []; for k in 5: var u := Field.spawn("guard", main.world.ground(c + Vector3(k * 1.6 - 3, 0, 0)), Data.HUMAN, 10); L.append(u)
	var mine := Field.conscript({"kind": "zombie", "src": "peasant", "name": "Z", "epi": "", "lv": 0, "kills": 0, "id": 900}, main.world.ground(c + Vector3(0, 0, 3))); mine.hp = mine.mhp * .4; var hh := mine.hp; tt = 0.0
	while tt < 5.0: aim_at(c); mouse(MOUSE_BUTTON_LEFT, true); put(KEY_S, true); await get_tree().process_frame; tt += get_process_delta_time()
	mouse(MOUSE_BUTTON_LEFT, false); put(KEY_S, false); var n := L.filter(func(u): return not is_instance_valid(u) or u.dead).size()
	if keep: ok(n == 0 and L.all(func(u): return u.busy > 1.0), "her fire stops them (%d dead)" % n); ok(mine.hp > hh, "   and mends yours")
	else: ok(n >= 3, "she breathes on five of them, and %d are left" % (5 - n))
	for u in Field.units.duplicate(): u.remove()
	if not keep:
		var u := Field.spawn("guard", c, Data.HUMAN, 10); u.def.spd = 0; up_at(c + Vector3(0, 6, 5)); W.snatch = 0; await get_tree().process_frame; mouse(MOUSE_BUTTON_RIGHT, true); await wait(.1); mouse(MOUSE_BUTTON_RIGHT, false); await wait(.2); ok(W.catch_ == u, "one of them picked up"); p.pitch = .4; put(KEY_SPACE, true); await wait(2.0); put(KEY_SPACE, false); W.snatch = 0; mouse(MOUSE_BUTTON_RIGHT, true); await wait(.1); mouse(MOUSE_BUTTON_RIGHT, false); await wait(4.0); ok(not is_instance_valid(u) or u.dead, "   and let go"); ok(int(Game.flags.get("dropped", 0)) == 1, "   and counted")
	up_at(c + Vector3(0, 16, 0)); await wait(.1); await press(KEY_H, .1); t = 0.0
	while W.on and t < 6.0: await wait(.1); t += .1
	ok(not W.on and not p.away and p.control, "H, and she comes down (%.1f s)" % t); ok(absf(p.global_position.y - main.world.h(p.global_position.x, p.global_position.z)) < .3 and p.puppet.visible, "   and you are standing on the ground"); await wait(1.4); ok(main.nearest_thing(p.global_position).size() > 0, "   and she is waiting"); await press(KEY_E, .1); await wait(.4); ok(W.on, "E, and on again")
func posts():
	var tt := 0.0
	ok(A.posts.size() == 8 and A.bags.size() == 5, "eight posts and five balloons")
	for q in A.posts.slice(0, 3): up_at(q.p + Vector3(50, 24, 40)); tt = await hunt(func(): return q.p - Vector3(0, 1, 0), func(): return q.hp > 0); ok(q.hp <= 0 and W.on, "post %d burnt in %.0f s, and %d%% of her left" % [q.i, tt, int(W.hp * 100)]); W.hp = 1.0
	var q4: Dictionary = A.posts[4]; await press(KEY_H, .1) if false else null; W.off(true); W.state = "bed"; for u in Field.units.duplicate(): u.remove()
	p.global_position = main.world.ground(q4.p + Vector3(2.8, 0, 0)); main.fight_hold = 0; await wait(.6); for u in Field.units.duplicate(): if u.team == Data.HUMAN: u.remove()
	main.fight_hold = 0; await wait(.2); await press(KEY_E, .1); await wait(.3); ok(q4.hp <= 0, "one of them done on foot, with a knife")
	W._aboard(p.global_position + Vector3(0, 40, 0), 10.0); for b in A.bags.duplicate(): up_at(b.m.global_position + Vector3(40, 14, 40)); tt = await hunt(func(): return b.m.global_position + Vector3(0, 8, 0), func(): return b.hp > 0); ok(b.hp <= 0, "%s down in %.0f s, and %d%% of her left" % [A.BAGS[b.i][0], tt, int(W.hp * 100)]); W.hp = 1.0
	await wait(7.6); ok(not A.gale.is_empty(), "and then something larger")
func gale():
	var tt := 0.0; var t := 0.0
	if A.gale.is_empty(): A._second()
	up_at(A.gale.m.global_position + Vector3(70, 10, 40)); await wait(.3); W.dodge = 0.0; var hits := 0; var last := 1.0
	while not A.gale.is_empty() and not A.gale.d and tt < 90.0 and W.on: tt += await hunt(func(): return A.gale.m.global_position + Vector3(0, 12, 0), func(): return not A.gale.is_empty() and not A.gale.d, 6.0, 38.0); hits += int(W.hp < last - .05); last = W.hp; print("      %d s, her %d%%, them %d%%" % [int(tt), int(W.hp * 100), int(A.gale.hp * 100) if not A.gale.is_empty() else 0]); if W.hp < .5: W.hp = 1.0; print("      (she would have had to lie down before long)")
	ok(A.gale.is_empty() or A.gale.d, "the Second Wind, in %.0f s" % tt); t = 0.0
	while not A.done() and t < 25.0: await wait(.5); t += .5
	ok(A.done(), "   is only down"); if keep: ok("ch44" in Game.bag, "   and something is left at the gate")
	else: ok(Game.roster.any(func(e): return e.name == "Captain Harriet Gale"), "   and she is one of yours")
	W.hp = .02; W.dodge = 0.0; W.hurt(.1); await wait(.6); ok(not W.on and W.tired > 0 and p.control and not p.away, "hit too often, she has to lie down, and you walk"); W.call_(); await wait(1.0); ok(not W.on, "   and she will not come until she has"); W.tired = .1; await wait(.4); Game.save_game(); Game.load_game() if false else null; ok(W.P != null, "   and then she is up");
