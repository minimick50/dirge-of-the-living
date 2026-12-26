extends Node
# everything under the ground, the horse, grudges, gear sets, new skills, deeds
var main: Node; var bad := 0
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func ready_(): var t := 0.0; while (main.deep.busy or main.director.on) and t < 40: await get_tree().process_frame; t += get_process_delta_time()
func _ready():
	main.director.fast = true; await main.begin(true); var p: Player = Game.player; Game.level = 24; Game.step = 8; Game.put("boss_hale"); Game.points = 60; main.life.evt = 1e9; main.patrol = 1e9; p.invuln = 1e9; var part: String = main.auto.get("part", "abc")
	if part.contains("a"): await layouts(p)
	if part.contains("b"): await runs(p)
	if part.contains("c"): await above(p)
	if part == "p": await speed(p)
	if part.contains("d"): await reviewed(p)
	print("RESULT failures: ", bad); get_tree().quit()

func layouts(p: Player):
	## many floors of every kind: all rooms reachable, the way down and the start on solid ground, everybody standing somewhere they can walk
	var D: Deep = main.deep; var w: World = main.world; p.global_position = w.ground(main.where("barrow0")); main.fight_hold = 0; D.enter("stair"); await ready_(); ok(D.on and w.under == 0 and p.global_position.x > 2000, "the stair opens"); var bads := []; var n := 0; var rooms := 0; var sizes := []; var ms := 0
	for f in int(main.auto.get("floors", "24")):
		var fl := f + 1; if fl % 5 == 0: continue
		var t0 := Time.get_ticks_msec(); await D.floor_(fl); ms = maxi(ms, Time.get_ticks_msec() - t0 - 250); n += 1; rooms += D.rooms.size(); D._flow(D.cell(D.start_at)); var cut := 0; var open_ := 0
		for k in Deep.NC * Deep.NC: if D.walk[k]: open_ += 1; cut += int(D.flow[k] >= Deep.INF_)
		if cut > open_ * .04: bads.append("floor %d: %d of %d cells cut off" % [fl, cut, open_])
		if D.walk[D.cell(D.start_at)] == 0: bads.append("floor %d starts in a wall" % fl)
		for k in Deep.NC * Deep.NC:  # nobody can step from one cell to the next through a wall
			if D.walk[k] and k % Deep.NC < Deep.NC - 1 and D.walk[k + 1]: var a := D.spot(k); var q := w.walk(a, Vector2(1, 0), .45); q = w.walk(q, Vector2(1, 0), .45); if q.distance_to(D.spot(k + 1)) > .5: bads.append("floor %d: a wall between %s and its neighbour" % [fl, a.round()]); break
		var near := INF; for i in 24: var a := i * TAU / 24; var q := D.stair_at + Vector3(sin(a), 0, cos(a)) * 4.3; if D.walk[D.cell(q)] and D.flow[D.cell(q)] < Deep.INF_: near = 0
		if near != 0: bads.append("floor %d: the way down cannot be reached" % fl)
		for l in D.lamps:
			var got := false
			for i in 16: var a := i * TAU / 16; var q: Vector3 = l.p + Vector3(sin(a), 0, cos(a)) * 2.0; got = got or D.flow[D.cell(q)] < Deep.INF_
			if not got: bads.append("floor %d: a lamp is out of reach" % fl)
		for i in range(1, D.rooms.size()): D._people(D.rooms[i], i)
		var st := 0; for u in Field.units: if u.team == 1 and w.push(Vector2(u.global_position.x, u.global_position.z), .35).distance_to(Vector2(u.global_position.x, u.global_position.z)) > .1: st += 1
		if st > 0: bads.append("floor %d: %d people inside walls" % [fl, st])
		sizes.append(Field.units.size())
	ok(bads.is_empty(), "%d floors, %d rooms: %s" % [n, rooms, bads.slice(0, 6)]); print("      people per floor ", sizes, "  slowest floor to build ", ms, " ms")
	await D.leave(); ok(not D.on and w.under == -1 and p.global_position.x < 2000 and main.atmos.sun.visible and get_tree().get_nodes_in_group("x").is_empty(), "and lets you out where you went in"); ok(w.cells.values().all(func(c): return c.all(func(s): return s[8] != "deep")), "no walls are left behind")

func runs(p: Player):
	var D: Deep = main.deep; Game.nb("hall"); Game.put("nb_hall", 1); Game.roster.clear(); for i in 10: Game.roster.append({"kind": ["skeleton", "bulwark", "wraith"][i % 3], "src": "guard", "name": "N%d" % i, "epi": "", "lv": 0, "kills": 0, "id": 500 + i})
	# a barrow, played through
	for i in 6:
		p.global_position = main.world.ground(main.where("barrow%d" % i)); main.auto["end"] = str(i % 2); main.fight_hold = 0; D.enter("barrow", i); await ready_(); ok(D.on and D.kind == "barrow" and D.depth == 1 and Field.allies().size() >= 9, "%s: %s, %d of yours came" % [D.title(), D.goal, Field.allies().size()])
		for f in 2:
			if D.goal == "lamps":
				for l in D.lamps: p.global_position = l.p + Vector3(0, 0, 2); D.dark(l)
			else: D._people(D.rooms[-1], D.rooms.size() - 1); ok(D.warden != null and not D.way_open(), "the warden has the key"); D.warden.die(p)
			await wait(.1); if not D.way_open(): ok(false, "the way down did not open")
			D.descend(); await ready_()
		ok(D.goal == "tomb" and D.depth == 3, "the tomb is at the bottom"); var pts := Game.points; await main.director.sleeper(i, D.rooms[1].mid); await wait(.2)
		ok(Game.has("six%d" % i) and (Game.points >= pts + 1 if i % 2 == 0 else Data.SIX[i][5] in Game.bag), "%s is %s" % [Data.SIX[i][0], "drunk" if i % 2 == 0 else "heard"]); await D.leave()
	ok(int(Game.flags.drunk) == 3 and int(Game.flags.heard) == 3, "three drunk, three heard"); main.fight_hold = 0; D.enter("seventh"); await ready_(); await main.director.seventh(D.rooms[1].mid); ok(Game.has("seventh") and "re11" in Game.bag, "the seventh grave"); await D.leave()
	# guardians and echoes
	Game.level = 28
	for f in [5, 10, 15, 20, 25]:
		p.global_position = main.world.ground(main.where("start")); main.fight_hold = 0; D.enter("stair", 0, f); await ready_(); var b := D.boss; ok(b != null and D.goal == "boss", "level %d is kept by %s, health %d" % [f, b.def.n, b.mhp]); p.global_position = b.global_position + Vector3(0, 0, 9); D.update(.1); ok((b as Boss).active and main.hud.boss == b, "it wakes"); var till := Game.time + 20.0; while is_instance_valid(b) and b.last == "" and Game.time < till: await get_tree().process_frame
		ok(is_instance_valid(b) and b.last != "", "it fights: %s  (target %s, acting %s, phase %d, move %.1f, dead %s, paused %s, player dead %s, team %d)" % [b.last, b.target, b.acting, b.phase, b.move_t, b.dead, Field.paused, p.dead, b.team]); b.invuln = 0; b.die(p); await wait(1.2); ok(D.way_open() and D.stair_at != Vector3.ZERO, "and the stair opens"); await D.leave()
	for e in 5: main.fight_hold = 0; D.enter("echo", e); await ready_(); var b := D.boss; var pts := Game.points; D._wake_boss(); await wait(1.0); b.die(p); await wait(1.0); ok(Game.points >= pts + 1 and Game.has("echo_" + D.echo_kind()), "an echo of %s" % b.def.n); await D.leave()
	# gifts, and dying down there
	main.fight_hold = 0; D.enter("stair"); await ready_(); var h0 := Game.max_hp(); var c0 := Game.command(); D.gifts = ["heart", "crowd", "twice"]; ok(Game.max_hp() > h0 * 1.24 and Game.command() == c0 + 4, "gifts count while you are down there"); p.invuln = 0; p.hp = 10; p.take(500, null); ok(not p.dead and not "twice" in D.gifts, "borrowed time is spent"); var hp0: float = Game.max_hp()
	Game.save_game(); var pos: Vector3 = Game.pos; ok(pos.x < 2000, "a save made underground wakes you at the door"); p.invuln = 0; p.hp = 1; p.take(9999, null); await wait(9.0); ok(not D.on and not p.dead and p.global_position.x < 2000 and Game.max_hp() < hp0, "dying below brings you back up"); p.invuln = 1e9

func above(p: Player):
	var w: World = main.world; var L: Legend = main.legend; p.global_position = w.ground(main.where("start") + Vector3(4, 0, 2)); await wait(.2)
	# every new door can be walked up to
	for k in ["barrow0", "barrow1", "barrow2", "barrow3", "barrow4", "barrow5"]:
		var d: Vector3 = main.where(k); var s: Vector2 = w.push(Vector2(d.x, d.z), .45); var far := []
		for rd in w.info.roads: for q in rd: far.append(w.at(q[0], q[1]))
		var seen := {}; var q := [Vector2(d.x, d.z)]; var h := 0; var hit := -1.0  # walk outward from the door until a road is met
		while h < q.size() and h < 9000 and hit < 0:
			var a: Vector2 = q[h]; h += 1
			for e in [Vector2(1.5, 0), Vector2(-1.5, 0), Vector2(0, 1.5), Vector2(0, -1.5)]:
				var b: Vector2 = a + e; var key := Vector2i((b * 2).round()); if seen.has(key): continue
				seen[key] = 1; var o := w.walk(w.at(b.x, b.y), a - b, .45); if Vector2(o.x, o.z).distance_to(a) < .4: q.append(b)
			for r in far: if a.distance_squared_to(Vector2(r.x, r.z)) < 16: hit = a.distance_to(Vector2(d.x, d.z)); break
		ok(s.distance_to(Vector2(d.x, d.z)) < .1 and w.grad(d.x, d.z).length() < .8 and hit >= 0, "%s: open ground, and the road can be walked to it, %d m away" % [k, hit])
	for t in main.things: if t.text is Callable and (t.text.call() as String).begins_with("The Long Stair") or t.text is String and ((t.text as String).begins_with("Look behind") or (t.text as String).begins_with("Dig up the cart")): var s: Vector2 = w.settle(Vector2(t.pos.x, t.pos.z), .45); ok(s.distance_to(Vector2(t.pos.x, t.pos.z)) < t.r - .3 and w.grad(s.x, s.y).length() < .8, "%s can be reached" % (t.text if t.text is String else "the stair"))
	# the horse
	p.ride(); ok(p.horse == null, "no horse yet"); await main._clover(p.global_position + Vector3(3, 0, 0)); await wait(.3); ok(p.horse != null and Game.has("steed") and "ch8" in Game.bag, "Clover gets up"); p.bot = {"dir": Vector2(0, -1), "sprint": true}; var top := 0.0; for i in 60: await get_tree().process_frame; top = maxf(top, p.speed_now)
	ok(top > 11.0, "she runs at %.1f m/s" % top); p.bot = {}; p.invuln = 0; p.shield = 0; p.hp = Game.max_hp(); p.take(Game.max_hp() * .2, null); ok(p.horse == null and p.puppet.position.y == 0.0 and p.tree.active, "a hard blow puts you off her"); p.horse_cd = 0; p.ride(); p.dismount(); p.invuln = 1e9; await wait(.2)
	# grudges
	var g := Field.spawn("guard", p.global_position + Vector3(8, 0, 0), 1, 9); var nm: String = g.person.name; L.killed_by(g, p.global_position); ok(L.grudges().size() == 1 and L.markers().size() == 1, "%s is remembered" % nm); L.think = 0; L.update(.1); var u := L._live(L.grudges()[0]); ok(u != null and u.elite and u.lv >= Game.level, "and is waiting, level %d with %d health" % [u.lv if u else 0, u.mhp if u else 0])
	var s0 := Game.souls; u.die(p); await wait(.1); ok(L.grudges().is_empty() and Game.souls > s0 + 500 and "ch9" in Game.bag, "settled"); var r := Field.raise(u, true); ok(r != null and r.entry.name == nm, "and serves you now")
	L.killed_by(Field.spawn("archer", p.global_position + Vector3(8, 0, 0), 1, 9), p.global_position + Vector3(300, 0, 0)); L.hunt_t = 0; main.fight_hold = 0; L.think = 0; L.update(.1); ok(L.out.size() == 1, "they come looking for you"); for q in Field.foes_of(0): q.remove()
	# sets, gifts of gear, saving
	for i in ["st6", "sh6", "ch3"]: Game.give(i); Game.equip(i)
	ok(Game.pieces("vigil") == 3 and Game.stat("minion") >= .23, "a full set: +%d%% to your dead" % (Game.stat("minion") * 100)); Game.save_game(); Game.load_game(); ok(Game.worn.charm == "ch3" and Game.has("steed"), "charm and horse are saved"); var old := Game.worn.duplicate(); Game.worn = {"staff": "st0", "shroud": "sh0", "relic": ""}; Game.save_game(); Game.load_game(); ok(Game.worn.has("charm"), "a save from before charms still loads"); Game.worn = old
	# skills
	for s in ["wall", "march", "candle"]: Game.skills[s] = 2
	p.control = true; Game.level = 24; p.ess = 999; p.yaw = 0; p.pitch = -.4; p.aim(); var foe := Field.spawn("guard", p.global_position + Vector3(0, 0, -9), 1, 20); foe.root_t = 99; await wait(.2); var n0: int = w.cells.values().reduce(func(a, c): return a + c.size(), 0); ok(p.cast("wall"), "Rib Wall"); ok(w.cells.values().reduce(func(a, c): return a + c.size(), 0) > n0, "it blocks the way"); await wait(10.6); ok(w.cells.values().reduce(func(a, c): return a + c.size(), 0) == n0, "and is gone again")
	var m: Unit = Field.allies()[0]; m.hp = m.mhp * .3; ok(p.cast("march") and m.hp > m.mhp * .6 and m.hush > 0, "Funeral March heals and shields"); var fh := foe.hp; p.cds.clear(); main.necro.candle(foe.global_position, 3.0, 20.0); await wait(1.6); ok(not is_instance_valid(foe) or foe.hp < fh, "Corpse Candle burns the living")
	Game.kills = 60; Game.souls = 0; for i in 40: L.think = 0; L.update(.01)
	ok(Game.has("dd_k1") and Game.souls >= 80, "deeds are noticed: %d souls" % Game.souls)
	for pg in ["skills", "horde", "relics", "journal", "deeds", "map"]: main.menu.book(pg); await get_tree().process_frame; await get_tree().process_frame; ok(main.menu.body.get_child_count() > 0, "page " + pg)
	main.menu.stair(); await get_tree().process_frame; main.menu.close()

func speed(p: Player):
	## what a crowded floor costs each frame
	for i in 34: Game.roster.append({"kind": ["skeleton", "bulwark", "wraith", "gravewarden"][i % 4], "src": "guard", "name": "N%d" % i, "epi": "", "lv": 0, "kills": 0, "id": 500 + i})
	var D: Deep = main.deep; D.enter("stair", 0, 14); await ready_(); for i in range(1, D.rooms.size()): D._people(D.rooms[i], i)
	for u in Field.units: u.awake = true
	print("units ", Field.units.size()); p.global_position = D.rooms[2].mid; Field.muster(p.global_position)
	for k in 5:
		var t := Time.get_ticks_usec()
		for i in 60: await get_tree().process_frame
		print("%.2f ms a frame, %d alive" % [(Time.get_ticks_usec() - t) / 60000.0, Field.units.size()])

func outside() -> int: var D: Deep = main.deep; return Field.units.filter(func(u): var q: Vector3 = u.global_position; return D.get_(int((q.x - Deep.X0 + Deep.NC) / Deep.T), int((q.z + Deep.NC) / Deep.T)) == 0 or main.world.push(Vector2(q.x, q.z), .3).distance_to(Vector2(q.x, q.z)) > .1).size()
func reviewed(p: Player):
	## one check for everything the review of 1.7 turned up
	var D: Deep = main.deep; var w: World = main.world; for i in 20: Game.roster.append({"kind": ["skeleton", "bulwark", "wraith", "zombie"][i % 4], "src": "guard", "name": "N%d" % i, "epi": "", "lv": 0, "kills": 0, "id": 500 + i})
	p.global_position = w.ground(main.where("barrow1")); await wait(1.5); var before: Array = main.camps.keys().filter(func(k): return Game.has("camp_" + k)); var out_: Array = main.camps.keys().filter(func(k): return main.camps[k].out); main.fight_hold = 0; D.enter("barrow", 1); await ready_(); ok(outside() == 0, "nobody arrives inside a wall")
	await D.leave(); await wait(1.5); ok(out_.size() > 0 and main.camps.keys().filter(func(k): return Game.has("camp_" + k)).size() == before.size(), "%d camps up there are still standing" % out_.size())
	for k in [["echo", 3, 1], ["stair", 0, 5], ["seventh", 0, 1]]:
		main.fight_hold = 0; D.enter(k[0], k[1], k[2]); await ready_(); ok(outside() == 0, "nor on the way into %s" % D.title())
		if k[0] != "echo": await D.leave()
		else:
			var b: Boss = D.boss; p.global_position = D.start_at; await wait(.3); var slept := not b.active; b.take(5, p); await wait(.3); ok(slept and b.active, "a guardian wakes when it is hurt"); var strays := 0; b.invuln = 0
			var blinks := 0
			for i in 50: b.hp = b.mhp; b.acting = false; b.move_t = 1e9; b.target = p; p.global_position = D.near(b.home + Vector3(randf_range(-12, 12), 0, randf_range(-12, 12))); b.special(); await wait(.25); blinks += int(b.last == "blink"); strays += int(b.last == "blink" and D.flow[D.cell(b.global_position)] >= Deep.INF_)
			ok(strays == 0, "Ysolde's echo stays in the room: %d strays in %d blinks" % [strays, blinks]); await D.leave()
	main.fight_hold = 0; D.enter("stair"); await ready_(); while D.goal != "warden": await D.floor_(1)
	D._people(D.rooms[-1], D.rooms.size() - 1); D.warden.die(p); D.warden.queue_free(); await wait(.3); ok(D.way_open(), "the key is kept once the warden's body is gone")
	D.gifts = []; for i in 40: var o := D.offer(); if not o.is_empty(): D.gifts.append(o[0])
	ok(D.gifts.size() == Data.GIFTS.size() * 2 and D.boon("cheap") < .7 and D.boon("ward") < .3, "gifts run out: %d" % D.gifts.size()); while Game.used() < Game.command(): Game.roster.append({"kind": "skeleton", "src": "guard", "name": "X", "epi": "", "lv": 0, "kills": 0, "id": Game.next_id}); Game.next_id += 1
	main.director.fast = false; main.menu.gift(["heart", "crowd", "vein"]); await get_tree().process_frame; var paused := get_tree().paused; for a in ["menu", "book", "map"]: var e := InputEventAction.new(); e.action = a; e.pressed = true; Input.parse_input_event(e); await get_tree().process_frame; await get_tree().process_frame
	ok(paused and main.menu.page == "choice" and main.menu.open, "the gifts wait, whatever is pressed"); main.menu.picked.emit(0); await get_tree().process_frame; ok(not get_tree().paused and D.gifts[-1] == "heart", "and one is taken"); main.director.fast = true
	await D.leave(); ok(Game.used() <= Game.command(), "nobody over the limit comes home: %d of %d" % [Game.used(), Game.command()])
	main.fight_hold = 0; D.enter("stair"); await ready_(); var g := Field.spawn("guard", p.global_position + Vector3(2, 0, 0), 1, 9); g.invuln = 99; p.invuln = 0; p.hp = 1; p.take(9999, g); await wait(9.0); ok(main.legend.grudges().size() == 1 and not D.on, "whoever kills you down there is remembered"); p.invuln = 1e9
	for i in 6: main.legend.killed_by(Field.spawn("guard", p.global_position + Vector3(9, 0, 0), 1, 9, {"name": "G%d" % i, "epi": ""}), p.global_position)
	ok(main.legend.grudges().size() == 3, "but only the last three"); main.menu.book("deeds"); await get_tree().process_frame; var e := InputEventAction.new(); e.action = "book"; e.pressed = true; main.menu._input(e); ok(not main.menu.open, "Tab closes the deeds")
	p.global_position = w.ground(main.where("start")); Game.points = 5; Game.skills["wall"] = 1; p.control = true; p.ess = 999; p.cds.clear(); p.cast("wall"); var ribs := w.marks.keys().filter(func(k): return (k as String).begins_with("rib")).size(); main.fight_hold = 0; D.enter("stair"); await ready_(); ok(ribs == 1 and w.marks.keys().filter(func(k): return (k as String).begins_with("rib")).is_empty(), "rib walls are not carried down"); await D.leave()
