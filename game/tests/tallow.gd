extends Node
# Tallowcross, from the gate to the bell. part=gate|row|rowb|pits|limed|orrins|bell|bellb|after|carts
var main: Node; var bad := 0; var p: Player; var T: Shut; var D: Deep
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t).timeout
func folk(n: int): for i in n: Game.roster.append({"kind": ["skeleton", "revenant", "leech", "sawbones"][i % 4], "src": "guard", "name": "N%d" % i, "epi": "", "lv": 0, "kills": 9, "id": Game.next_id}); Game.next_id += 1
func near(at: Vector3) -> Dictionary: p.global_position = at; await wait(.2); return main.nearest_thing(p.global_position)
func words(t: Dictionary) -> String: return "" if t.is_empty() else (t.text.call() if t.text is Callable else t.text)
func use(at: Vector3, t := "") -> bool:
	var q := await near(at); if q.is_empty() or t != "" and not words(q).begins_with(t): ok(false, "wanted '%s', and found '%s'" % [t, words(q)]); return false
	q.call.call(); return true
func slay(f: Callable) -> int:
	var n := 0
	for u in Field.units.duplicate(): if is_instance_valid(u) and u.team == Data.HUMAN and not u.dead and f.call(u): u.die(p); n += 1
	await wait(.3); return n
func until(f: Callable, t := 20.0) -> bool:
	while t > 0 and not f.call(): await wait(.2); t -= .2
	return f.call()
func reach(at: Vector3) -> bool: return D.near(at).distance_to(at) < 2.6
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); p = Game.player; T = main.tallow; D = main.deep; Game.level = int(main.auto.get("lv", "20")); Game.step = 12; Game.souls = 5000; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; p.invuln = 1e9; Game.roster.clear(); for c in main.camps: Game.put("camp_" + c)
	for k in ["w1", "w2", "w3", "w4", "w6"]: Game.put(k); main.world.remove(k)
	for k in ["tip_cart", "tip_smoke", "tip_cured"]: Game.put(k)
	folk(6); p.global_position = main.world.ground(T.gate_p + T.way_ * 6.0); Field.muster(p.global_position); await wait(.3); await call("_" + str(main.auto.get("part", "gate"))); print("RESULT failures: ", bad); get_tree().quit()
func go(n: int):
	if D.on: await D.leave(true)
	main.fight_hold = 0; await D.enter("shut", 0, n); await wait(.5)
func _gate():
	Game.level = 9; ok(words(await near(main.world.ground(T.gate_p + T.way_ * 3.4))).contains("level 14"), "not yet"); T.go_in(); await wait(.4); ok(not D.on, "and it means it"); Game.level = 20; var s: Vector2 = main.world.push(Vector2(T.gate_p.x + T.way_.x * 3.4, T.gate_p.z + T.way_.z * 3.4), .5); ok(s.distance_to(Vector2(T.gate_p.x + T.way_.x * 3.4, T.gate_p.z + T.way_.z * 3.4)) < .3, "there is room to stand at the gate")
	T.go_in(); ok(await until(func(): return D.on and not D.busy, 8.0), "in"); ok(T.q == 1 and Field.allies().size() == 6 and T.foes.size() > 15, "the fence: %d of them" % T.foes.size()); ok(reach(T.at(0, 0, -32)) and reach(T.at(-14, 0, 14)) and reach(T.at(16, 0, -15)), "a way through"); ok(T.objective().contains("Ferrow") and T.markers().size() == 1, "somebody to look for"); ok(words(await near(T.at(3.4, 0, 29))) == "Read it", "something to read"); T.greet(); await wait(.2)
	await slay(func(u): return u != T.chief); T.chief.die(p); ok(await until(func(): return T.cleared, 4.0), "his key"); await wait(3.0); ok(words(await near(T.at(0, 0, -32.4))).begins_with("Go on"), "the way in"); T.move_on(2); ok(await until(func(): return T.q == 2 and not D.busy and not T.busy, 10.0), "Tallow Row"); ok(T.far() == 2, "remembered"); Game.save_game(); Game.load_game(); ok(T.far() == 2, "and in the save"); main.fight_hold = 0; await D.leave(); await wait(.5); ok(not D.on and p.global_position.distance_to(T.gate_p) < 14.0 and not T.on, "and out again")
func _row(): await _round("0")
func _rowb(): await _round("1")
func _round(c: String):
	main.auto["end"] = c; await go(2); ok(T.doors.size() == 8 and T.cart != null, "eight doors, and a cart"); await slay(func(_u): return true)
	for d in T.doors: ok(reach(d.p), "      a way to the door at %d" % int(d.s)) if not reach(d.p) else null
	var pts := 0; var L := T.len_
	for i in int(L): var c0: Array = T.path(float(i)); var v: Vector2 = main.world.push(Vector2(Deep.X0 + c0[0].x, c0[0].y), 1.1); pts += int(v.distance_to(Vector2(Deep.X0 + c0[0].x, c0[0].y)) > .25)
	ok(pts == 0, "nothing in the way of the cart (%d paces)" % int(L)); var h: Vector3 = T.cart.get_meta("thing").pos; ok(words(await near(D.near(h))) == "Take the handles", "the handles"); T.handles(); await wait(.3); ok(T.pulling, "you have got it")
	await until(func(): return not main.director.on, 8.0); var t := 0.0; var k := 0
	while t < 150.0 and bad < 9 and T.s_ < T.len_ - 3.0:
		var nx: Array = T.doors.filter(func(d): return not d.done); var stop: float = nx[0].s if not nx.is_empty() else T.len_
		if absf(T.s_ - stop) < 2.0 and not nx.is_empty():
			p.bot = {}; var d: Dictionary = nx[0]; var was := T.load_; T.pulling = false; ok(await use(D.near(d.p), "Knock"), "      a door: %s" % d.k); await until(func(): return not T.busy, 25.0); k += 1; await slay(func(_u): return true); print("            %d on the cart, was %d" % [T.load_, was]); T.handles(); await wait(.1); continue
		if not T.pulling: T.handles()
		var c1: Array = T.path(T.s_ + 2.0); p.yaw = atan2(-c1[1].x, -c1[1].y); p.bot = {"dir": Vector2(0, -1), "sprint": true}; await wait(.1); t += .1
	p.bot = {}; T.pulling = false; ok(k == 8 and T.s_ >= T.len_ - 5.0, "all eight, and the end of the row, in %d seconds" % int(t)); ok(T.load_ >= 9, "%d on the cart" % T.load_); ok(Game.has("tc_sat") == (c == "0") and int(Game.flags.get("tc_deny", 0)) == int(c) + 1, "what you said at the doors"); ok("ch34" in Game.bag, "his bell"); if c == "0": ok(Game.roster.any(func(e): return str(e.get("bound", "")) == "b_ossie"), "and Ossie")
	var n := Game.roster.size(); ok(await use(D.near(T.at(14, 0, -36)), "Tip it out"), "the end of the round"); ok(await until(func(): return not T.busy, 20.0), "and they are off"); ok(Game.has("tc_round") and Game.roster.size() > n and "st18" in Game.bag and T.rounds() == 1, "%d of them are yours" % (Game.roster.size() - n)); ok(words(await near(D.near(T.at(14, 0, -39.5)))).begins_with("Go on"), "and on")
	await go(2); await slay(func(_u): return true); ok(T.doors.size() == 8 and T.load_ == 0, "and again another night"); for d in T.doors: T.s_ = d.s; T.knock(d); await until(func(): return not T.busy, 25.0); await slay(func(_u): return true)
	T.s_ = T.len_ - 3.0; T.tip(); await until(func(): return not T.busy, 20.0); ok(T.rounds() == 2, "a second round, with %d" % T.load_)
func _pits():
	await go(3); ok(T.pits.size() == 3 and T.pits.all(func(w): return w.men.size() == 3), "three pits"); for w in T.pits: ok(D.near(w.p + Vector3(6.4, 0, 0)).distance_to(w.p) < 9.0, "      a way to it")
	ok(reach(T.at(-26, 0, -36)), "a way to the gate"); p.global_position = T.pits[1].p + Vector3(0, 0, 14); await wait(3.0); ok(T.pits[1].k > 1.0, "they are liming it: %d%%" % int(T.pits[1].k)); ok(is_instance_valid(T.chief) and T.chief.route.size() > 5 and T.chief.global_position.distance_to(T.at(20, 0, 26)) > 1.0, "somebody is walking round and round")
	for w in T.pits: for m in w.men: if is_instance_valid(m) and not m.dead: m.die(p)
	await wait(.6); ok(T.pits.all(func(w): return w.end) and range(3).all(func(i): return int(Game.flags["tc_pit%d" % i]) == 2), "all three are yours"); ok("sh15" in Game.bag and Field.allies().size() > 20, "%d on your side" % Field.allies().size()); T.chief.die(p); await wait(.4); ok("ma3" in Game.bag and Game.has("tc_walk"), "his mask"); await slay(func(_u): return true); ok(words(await near(D.near(T.at(-26, 0, -36.4)))).begins_with("Go on"), "and on")
func _limed():
	await go(3); for w in T.pits: w.k = 99.8; p.global_position = w.p + Vector3(0, 0, 12); await until(func(): return w.end, 5.0)
	ok(range(3).all(func(i): return int(Game.flags.get("tc_pit%d" % i, 0)) == 1) and not "sh15" in Game.bag, "too late for all three"); await slay(func(_u): return true); await go(3); ok(T.pits.all(func(w): return w.end), "and they stay white"); ok(words(await near(D.near(T.at(-26, 0, -36.4)))).begins_with("Go on"), "but you can still get on")
func _orrins():
	await go(4); ok(T.valves.size() == 3 and T.valves.all(func(v): return D.near(v.p).distance_to(v.p) < 2.6), "three valves, and a way to each"); for a in Field.allies(): a.dmg = .01
	var u: Unit = T.foes[-1]; u.hp = u.mhp * .5; var was := u.hp; await wait(1.5); ok(u.hp > was, "it mends them")
	for i in 3: await slay(func(_u): return true); ok(await use(D.near(T.valves[i].p), "Turn it off"), "      one off"); await until(func(): return not T.busy, 9.0)
	await wait(3.5); ok(T.cleared and "ma0" in Game.bag, "and up it goes"); await slay(func(_u): return true); ok(words(await near(D.near(T.at(0, 0, -29.0)))).begins_with("Go on"), "and on")
func _bell(): await _sorrel("0")
func _bellb(): await _sorrel("1")
func _sorrel(c: String):
	main.auto["end"] = c; await go(5); T.greet(); ok(await until(func(): return T.boss.active, 12.0), "Doctor Sorrel"); for a in Field.allies(): a.dmg = .01
	ok(main.hud.boss == T.boss and T.boss.mhp > 500, "life %d" % int(T.boss.mhp)); var b := T.boss; b.move_t = 99; b.target = p; p.global_position = D.near(T.at(4, 0, 2)); var n := Field.root.get_child_count()
	b.special("vials"); await wait(3.6); ok(Field.root.get_children().any(func(q): return q is Miasma and q.team == Data.HUMAN) or Field.root.get_child_count() >= n, "bottles"); await until(func(): return not b.acting, 6.0)
	b.turn_over(1); await wait(2.0); ok(T.censers.all(func(z): return z.lit) and b.shell < 1.0, "the smoke"); for z in T.censers: ok(D.near(z.p).distance_to(z.p) < 2.6 and await use(D.near(z.p), "Tip it over"), "      one over"); b.move_t = 99
	await wait(.4); ok(b.shell == 1.0 and b.reel > 0, "and she sits down"); await until(func(): return b.reel <= 0 and not b.acting, 9.0); b.turn_over(2); await wait(2.0); for a in Field.allies(): if a.kind == "leech": a.remove()
	for q in Field.root.get_children(): if q is Miasma: q.queue_free()
	await wait(1.5); for q in Field.root.get_children(): if q is Miasma: q.queue_free()
	b.sick_t = 0.0; await wait(.3); b.hp = b.mhp * .2; var h := b.hp; await wait(2.0); ok(b.hp > h, "it works: %d, and then %d of %d, phase %d, sick %d, down %.1f, %s" % [int(h), int(b.hp), int(b.mhp), b.phase, b.sick, b.reel, T.on]); b.ail(3); await wait(.2); h = b.hp; await wait(1.6); ok(b.hp < h, "not while she is sick")
	b.sick_t = 0; await until(func(): return not b.acting, 6.0); b.move_t = 99; b.special("cure"); await wait(1.2); ok(b.brk > 0, "you could stop it"); await until(func(): return not b.acting, 9.0); ok(Field.units.any(func(q): return q.charm > 0), "she has cured one of yours"); b.hp = 5.0; b.take(500.0, p); ok(await until(func(): return Game.has("tc_done"), 30.0), "the end of it"); await until(func(): return not main.director.on, 9.0); await wait(1.0)
	ok(int(Game.flags.tc_done) == int(c) + 1 and "st17" in Game.bag and ("re25" if c == "0" else "re26") in Game.bag, "and what you did with the bottle"); if c == "1": ok(Game.roster.any(func(e): return str(e.get("bound", "")) == "b_sorrel"), "she is doing the rounds")
	main.fight_hold = 0; await D.leave(); await wait(.5); ok(not D.on and main.hud.boss == null, "and home")
func _after():
	for c in ["1", "2"]:
		Game.put("tc_done", int(c)); Game.put("tc_round"); Game.put("tc_q", 5); for i in range(1, 6): await go(i); ok(T.q == i and not Field.units.any(func(u): return u.kind == "sorrel"), "      quarter %d, afterwards (%s)" % [i, c]); T.greet(); await wait(.4)
		await go(2); for d in T.doors.slice(0, 4): T.s_ = d.s; T.knock(d); await until(func(): return not T.busy, 25.0)
		main.fight_hold = 0; await D.leave(); await wait(.4)
	ok(not D.on, "and out"); ok(main.legend.tally("tallow") == 1 and main.growth.sources().size() > 5, "it counts")
func _carts():
	## the cart, out in the lands, and the faces
	p.global_position = main.world.ground(main.where("bone1") + Vector3(8, 0, 8)); await wait(.4); main.life.ev = {}; for i in 6: if main.life.ev.is_empty(): p.global_position = main.world.ground(main.where(["ws5", "bone1", "dunmere", "toll", "chapel", "ws1"][i]) + Vector3(6, 0, 6)); await wait(.3); main.life._event_new("deadcart")
	ok(main.life.ev.get("k", "") == "deadcart", "a cart on the road"); if main.life.ev.is_empty(): return
	var c: Node3D = main.life.ev["cart"]; var a := c.global_position; p.global_position = main.world.ground(a + Vector3(0, 0, 70)); await wait(6.0); ok(is_instance_valid(c) and c.global_position.distance_to(a) > 2.0, "it goes along: %d paces" % int(c.global_position.distance_to(a))); for u in main.life.ev.live: if is_instance_valid(u) and not u.dead: u.die(p)
	await wait(.4); var n := Field.corpses.size(); ok(await use(main.world.ground(c.global_position + Vector3(2, 0, 0)), "Tip out"), "the cart"); await wait(.4); ok(Field.corpses.size() >= n + 4, "four more of them")
	for id in Data.FACES:
		var q: Array = Data.FACES[id]; var o: Vector3 = main.where(q[0]) + q[1]; var t := {}
		for z in main.things: if z.text is String and z.text == "Take the face down" and Vector2(z.pos.x - o.x, z.pos.z - o.z).length() < 9.0: t = z
		ok(not t.is_empty() and main.world.h(t.pos.x, t.pos.z) > 1.0 and main.world.grad(t.pos.x, t.pos.z).length() < .8, "      a face near %s" % q[0]); if not t.is_empty(): p.global_position = t.pos + Vector3(1.4, 0, 0); await wait(.2); t.call.call(); ok(id in Game.bag, "      %s" % Data.ITEMS[id].n)
	for k in ["ma0", "ma3"]: Game.give(k)
	main._all_faces(); await wait(5.4); ok("ma7" in Game.bag, "and one more"); for id in Game.bag: if Data.ITEMS[id].s == "mask": Game.equip(id); await wait(.05); ok(p.puppet.held.has("mask") and Game.face(Data.ITEMS[id].face), "      wearing %s" % Data.ITEMS[id].n)
	main.menu.book("relics"); await get_tree().process_frame; ok(main.menu.page == "relics", "the page"); main.menu.close()
