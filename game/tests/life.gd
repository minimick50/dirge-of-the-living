extends Node
# townsfolk, champions, letters, events, veterans, recall, rites
var main: Node; var bad := 0
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func clear():
	for u in Field.units.duplicate(): u.remove()
	for c in Field.corpses.duplicate(): c.remove()
func go(p: Vector3): Game.player.global_position = main.world.ground(p)
func _ready():
	main.director.fast = true; await main.begin(true); var L: Life = main.life; var w: World = main.world; var p: Player = Game.player; Game.level = 25; Game.step = 9; Game.points = 0; Game.put("gate"); Game.put("cmd_bonus", 40)
	for k in ["w1", "w2", "w3", "w4", "w6"]: Game.put(k); w.remove(k)
	main.state = "test"; Game.changed.emit(); L.evt = 1e9
	# champions
	for id in Data.CHAMPIONS:
		clear(); L.champs.clear(); var c: Array = Data.CHAMPIONS[id]; var at: Vector3 = main.where(c[5]) + c[6]; go(at + Vector3(6, 0, 6)); p.hp = 1e6; L.towns.clear(); L.think = 0; L.update(.01); var u: Variant = L.champs.get(id)
		if u == null: ok(false, "champion %s never appears" % c[0]); continue
		var d: float = Vector2(u.global_position.x - at.x, u.global_position.z - at.z).length(); var wet: bool = w.h(u.global_position.x, u.global_position.z) < 0; var steep: float = w.grad(u.global_position.x, u.global_position.z).length(); var r: int = w.region_at(u.global_position.x, u.global_position.z)
		var hp0: float = u.mhp; await wait(1.2); u.die(p); await wait(.1); var body: Unit = Field.corpse_near(u.global_position, 2.0); var e: Unit = Field.raise(body) if body else null; await wait(.2)
		ok(d < 6 and not wet and steep < .8 and r == int(c[3]) and Game.has(id) and e != null and e.entry.get("champ", "") == id and e.trait_ == c[7], "champion %-16s land %d moved %.1f slope %.2f hp %d -> servant hp %d dmg %d" % [c[0], r, d, steep, hp0, e.mhp if e else 0.0, e.dmg if e else 0.0])
	ok("re8" in Game.bag, "all twelve give the Crown of Twelve Names"); Game.roster.clear(); clear()
	# letters
	var n := 0
	for i in Data.LORE.size():
		var t: Array = main.things.filter(func(q): return q.text is String and q.text == "Read:  " + Data.LORE[i][0]); if t.size() != 1: ok(false, "letter %d placed %d times" % [i, t.size()]); continue
		var q: Vector3 = t[0].pos; if w.h(q.x, q.z) < -.7 or w.grad(q.x, q.z).length() > .8 or q.length() < 50: ok(false, "letter %d in a bad place %s" % [i, q])
		t[0].call.call(); ok(main.menu.page == "letter" and get_tree().paused, "letter %d opens" % i) if i == 0 else null; main.menu.close(); n += int(Game.has("lore%d" % i))
	ok(n == Data.LORE.size() and Game.points >= 1, "all %d letters can be read, extra skill point given" % n)
	# townsfolk
	for t in Life.TOWNS:
		clear(); L.towns.clear(); go(main.where(t) + Vector3(0, 0, 60)); L.think = 0; L.update(.01); var folk: Array = Field.units.filter(func(u): return u.def.get("civ", false)); var stuckin: int = folk.filter(func(u): return not u.job.has("R") and w.push(Vector2(u.global_position.x, u.global_position.z), .3).distance_to(Vector2(u.global_position.x, u.global_position.z)) > .05).size()
		ok(folk.size() >= int(Life.TOWNS[t][0]) and stuckin == 0, "%s has %d townsfolk, %d inside walls, not counting whoever sits at a table" % [t, folk.size(), stuckin])
	clear(); main.notice.think = 1e9; L.towns.clear(); go(main.where("harrow") + Vector3(0, 0, 60)); L.think = 0; L.update(.01); var fk: Array = Field.units.filter(func(u): return u.def.get("civ", false)); var v: Unit = fk[0]; go(v.global_position + Vector3(5, 0, 0)); p.control = false; p.invuln = 1e6; var d0: float = v.global_position.distance_to(p.global_position); var o0 := v.global_position; await wait(4.0); var ran: float = v.global_position.distance_to(o0) if is_instance_valid(v) else 0.0; var d1: float = v.global_position.distance_to(p.global_position) if is_instance_valid(v) else 0.0
	ok(ran > 6 and d1 > d0, "townsfolk run from you: %.1f m in 4 s, and were %.1f m off and are %.1f" % [ran, d0, d1]); main.mood(); ok(main.fight_hold <= 0 or Field.foes_of(0).any(func(u): return u.awake), "townsfolk alone do not start battle music")
	v.die(p); await wait(.1); var z: Unit = Field.raise(v); ok(z != null and z.kind == "zombie", "townsfolk rise as zombies"); await wait(2.0); clear(); Game.roster.clear()
	# events, each one both seen through and abandoned
	var road := {}; for r in 6: for rd in w.info.roads: for q in rd: if w.region_at(q[0], q[1]) == r and Vector2(q[0], q[1]).length() > 300 and not road.has(r): road[r] = Vector3(q[0], 0, q[1])
	var seen := {}
	for r in 6:
		for k in 40:
			if seen.size() >= 4 and k > 3: break
			clear(); go(road[r]); if k > 8: w.blight(p.global_position.x, p.global_position.z, 60, .01, 60); for s in w.info.shrines: if int(s.region) == r: Game.flags[s.id] = true
			L.ev = {}; Game.level = [5, 10, 14, 19, 25, 17][r]; L._event_new(); if L.ev.is_empty(): continue
			var kind: String = L.ev.k; if kind in ["star", "pedlar", "digging", "bout", "deserter"]: L._end(); continue
			var live: Array = L.ev.live.duplicate(); if not seen.has(kind): seen[kind] = 0
			seen[kind] += 1; if seen[kind] > 1: L.ev = {}; continue
			var start: Array = live.map(func(u): return u.global_position); p.global_position = main.world.ground(L.ev.at + Vector3(45, 0, 45))
			for i in 16:
				await wait(.5)
				if not L.ev.is_empty(): L._event_tick(.5)
			var moved := 0.0; for i in live.size(): if is_instance_valid(live[i]): moved = maxf(moved, live[i].global_position.distance_to(start[i]))
			var s0: int = Game.souls; for u in live: if is_instance_valid(u) and not u.dead: u.die(p)
			await wait(.1); if not L.ev.is_empty(): L._event_tick(.1)
			if kind == "wagon": ok(L.ev.thing.on.call(), "wagon can be searched once its guards are dead"); L.ev.thing.call.call()
			if kind == "deadcart": ok(L.ev.thing.on.call(), "the cart can be tipped out"); L.ev.thing.call.call()
			ok(L.ev.is_empty() and Game.souls > s0, "event %-10s in land %d: %d people, walked %.1f m, ended, +%d souls" % [kind, r, live.size(), moved, Game.souls - s0])
	clear(); L.ev = {}
	# a shrine can be won back by the living
	var sh: Dictionary = w.info.shrines[0]; Game.put(sh.id); L.ev = {"k": "relight", "live": [], "at": w.at(sh.x, sh.z), "t": 0.0, "id": sh.id, "light": 0.0}; go(Vector3(sh.x, 0, sh.z) + Vector3(70, 0, 0)); L._add("c", w.at(sh.x, sh.z) + Vector3(3, 0, 0), 3, [])
	for i in 60: if not L.ev.is_empty(): L._event_tick(.5)
	ok(L.ev.is_empty() and not Game.has(sh.id), "a shrine left alone is relit"); clear()
	# veterans
	Game.roster.clear(); go(main.where("start")); var g: Unit = Field.spawn("guard", p.global_position + Vector3(3, 0, 0), 1, 5); g.die(p); var sk: Unit = Field.raise(g); await wait(.3); var a := [sk.mhp, sk.dmg]; sk.credit(8); var b := [sk.mhp, sk.dmg]; sk.credit(16); var c2 := [sk.mhp, sk.dmg]; ok(sk.rank == 2 and b[0] > a[0] * 1.25 and c2[0] > b[0] * 1.15, "%s: hp %d > %d > %d, dmg %d > %d > %d" % [Data.rank_name(sk.entry), a[0], b[0], c2[0], a[1], b[1], c2[1]])
	g = Field.spawn("archer", p.global_position + Vector3(3, 0, 0), 1, 5); g.die(p); sk = Field.raise(g); await wait(.3); Game.souls = 1000; main.menu.book("horde"); main.menu.exalt(sk.entry, 150); ok(Game.souls == 850 and sk.rank == 1, "souls can exalt a servant"); main.menu.close(); Field.muster(p.global_position); await wait(.2); ok(Field.allies().size() == 2 and Field.allies()[0].rank + Field.allies()[1].rank == 3, "ranks survive travel")
	# recall and rites
	p.control = true; p.invuln = 1e6
	for u in Field.allies(): u.global_position = w.ground(p.global_position + Vector3(35, 0, 0))
	p.recall(); await wait(.2); ok(Field.allies().all(func(u): return u.global_position.distance_to(p.global_position) < 9), "recall brings the horde to you"); p.recall(); var m0: float = Game.minion_dmg(); Game.put("rite_edge", 5); ok(is_equal_approx(Game.minion_dmg(), m0 + .3), "Rite of the Edge raises servant damage")
	main.menu.altar(); await get_tree().process_frame; main.menu.close(); main.menu.book("journal"); await get_tree().process_frame; main.menu.letter(3, true); main.menu.close(); Game.save_game(); var j: Dictionary = Game.flags.duplicate(); Game.load_game(); ok(Game.has("ch3") and Game.has("lore5") and Game.roster.size() == 2 and Data.tier(Game.roster[0]) == 2, "champions, letters and ranks are saved")
	print("RESULT failures: ", bad); get_tree().quit()
