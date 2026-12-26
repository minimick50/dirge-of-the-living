extends Node
# what the living know: boards all standing and readable, the words fit, the bell is rung or not, refugees spared or not, the company comes three times and goes
var main: Node; var bad := 0; var N: Notice
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func _ready():
	main.director.fast = true; await main.begin(true); N = main.notice; var w: World = main.world; var p: Player = Game.player; Game.level = 14; Game.step = 9
	for k in ["w1", "w2"]: Game.put(k)
	for c in w.info.camps: Game.put("camp_" + c.id)
	p.invuln = 1e9; main.life.evt = 1e9; main.patrol = 1e9; N.due = 1e9; await wait(.5)
	ok(N.boards.size() == Notice.BOARDS, "%d boards" % N.boards.size())
	for b in N.boards:
		var q: Vector3 = b.at; var free := Vector2(q.x, q.z).distance_to(w.push(Vector2(q.x, q.z), .3)) < 1.6; ok(w.h(q.x, q.z) > 0 and free and w.grad(q.x, q.z).length() < .7, "board %d stands at %d, %d in land %d" % [b.i, q.x, q.z, w.region_at(q.x, q.z)])
		p.global_position = w.ground(q + (b.pic as Node3D).global_transform.basis.z * 1.2); await wait(.08); var t: Dictionary = main.nearest_thing(p.global_position); ok(not t.is_empty() and t.text is String and t.text == "Read the notice", "   and can be read")
	for t in N.bells: var q: Vector3 = N.bells[t].at; ok(w.h(q.x, q.z) > 0 and q.distance_to(main.where(t)) < 32, "a bell in %s" % t)
	for st in 5:
		Game.kills = int(Data.FAME[st][0]); ok(N.stage() == st, "%d kills makes you %s" % [Game.kills, Data.FAME[st][1]]); var seen := {}
		for b in N.boards: var s: String = N.words(b.i); seen[s] = 1; if s.contains("%") or s.length() < 20: ok(false, "   words: " + s)
		ok(seen.size() == Data.NOTICES[st].size(), "   every notice is up somewhere"); N.think = 0; await wait(.1); ok(int(Game.flags.get("fame", 0)) == st, "   and they call you that")
	N.read(N.boards[0]); await get_tree().process_frame; ok(main.menu.page == "letter" and get_tree().paused, "reading one stops the world"); main.menu.close(); await wait(.1)
	var had := Game.souls; for b in N.boards: N.tear(b)
	ok(Game.souls > had and ("ch13" in Game.bag) and N.torn() == 14, "all fourteen taken down"); ok(not N.boards[3].pic.visible, "   and gone from the boards")
	## the bell: rung, then not rung
	for t in ["harrow", "fair", "vineyard"]:
		var c: Vector3 = main.where(t); for u in Field.units.duplicate(): if u.team == 1: u.remove()
		main.life.towns.clear(); for k in Life.TOWNS[t][1]: Game.flags.erase("camp_" + k)
		p.global_position = w.ground(c + Vector3(2, 0, 16)); await wait(2.0); var L: Array = main.life.towns.get(t, {}).get("live", []); ok(L.size() > 0, "%s has %d people in it" % [t, L.size()]); if L.is_empty(): continue
		N.ringer.clear(); N.bells[t].quiet = 0; for u in L: if is_instance_valid(u): u.scare = 6.0
		N.think = 0; await wait(.3); ok(not N.ringer.is_empty(), "   somebody goes for the bell"); if N.ringer.is_empty(): continue
		if t == "fair": N.ringer.u.take(1e9, p); await wait(.3); ok(N.ringer.is_empty() and N.bells[t].quiet > 0, "   and is stopped"); continue
		var n0 := Field.units.filter(func(u): return u.team == 1 and not u.def.get("civ", false)).size(); var s := 0.0
		while not N.ringer.is_empty() and s < 27.0: await wait(.5); s += .5
		var n1 := Field.units.filter(func(u): return u.team == 1 and not u.def.get("civ", false)).size(); ok(n1 > n0, "   rung after %d s, and %d came" % [int(s), n1 - n0])
	## people on the road
	for kill in [0, 1, 0, 0]:
		for u in Field.units.duplicate(): if u.team == 1: u.remove()
		main.life.ev = {}; p.global_position = w.ground(main.where("harrow") + Vector3(0, 0, 60)); await wait(.2); var was := int(Game.flags.get("spared", 0)); var tries := 0
		while main.life.ev.is_empty() and tries < 20: tries += 1; refugees(); await wait(.1)
		ok(not main.life.ev.is_empty() and main.life.ev.k == "refugees", "people on the road (%d tries)" % tries); if main.life.ev.is_empty(): continue
		if kill:
			for u in main.life.ev.live.duplicate(): u.take(1e9, p)
			await wait(.6); ok(main.life.ev.is_empty() and int(Game.flags.get("spared", 0)) == was, "   none of them got by"); continue
		main.life.ev.t = 46.0; p.global_position = w.ground(main.life.ev.at + Vector3(0, 0, 90)); await wait(1.2); ok(int(Game.flags.get("spared", 0)) == was + 1, "   let go by")
	ok(("ch15" in Game.bag), "a wooden horse, in the road")
	## three times
	for i in 3:
		Game.kills = 900; for u in Field.units.duplicate(): if u.team == 1: u.remove()
		main.life.ev = {}; p.global_position = on_road(); Game.flags["cw_t"] = 0.0; N.due = 0.0; N.think = 0; main.fight_hold = 0; var s := 0.0
		while N.party.is_empty() and s < 30: await wait(.25); s += .25; N.due = minf(N.due, 0.0) if not main.director.on else N.due
		var T := N.here(); ok(T.size() == 3 and N.met() == i + 1 and p.control, "they come, time %d" % (i + 1)); if T.size() < 3: continue
		ok(N.markers().size() == 3, "   and are marked"); await wait(1.0)
		if i < 2: T[1].hp = T[1].mhp * .3; await wait(1.0); ok(N.party.is_empty() and Field.units.all(func(u): return u.team != 1 or u.person.get("job", "") != "candlewick"), "   and leave in a cloud of smoke"); ok(float(Game.flags.cw_t) > Game.time, "   not back at once")
		else:
			for u in T: u.take(1e9, p)
			await wait(1.2); ok(Game.has("cw_done") and ("st10" in Game.bag) and ("sh11" in Game.bag) and ("ch14" in Game.bag), "   and that is the end of them"); ok(Field.corpses.filter(func(c): return c.person.get("name", "") in ["Tamsin Candlewick", "Brother Nock", "Gaffer Bray"]).size() == 3, "   three bodies, by name")
	N.due = 0; N.think = 0; await wait(1.2); ok(N.party.is_empty(), "and they do not come again")
	print("RESULT failures: ", bad); get_tree().quit()
func on_road() -> Vector3:
	var c: Vector3 = main.where("harrow"); var best := Vector3.INF
	for r in main.world.info.roads:
		for q in r:
			var v: Vector3 = main.world.at(q[0], q[1]); if absf(v.distance_to(c) - 70.0) < absf(best.distance_to(c) - 70.0) if best != Vector3.INF else true: best = v
	return best
func refugees(): seed(randi()); main.life.evt = 1e9; main.life._event_new("refugees")
