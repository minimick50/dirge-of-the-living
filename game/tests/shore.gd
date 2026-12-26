extends Node
# the seven shores: ground you can stand on, every story both ways, the duel, the ship, Old Mercy, the lamp. part=a|b|c, end=0|1 picks the answers
var main: Node; var bad := 0; var S: Shore
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func clear():
	for u in Field.units.duplicate(): u.remove()
	for c in Field.corpses.duplicate(): c.remove()
func use(p: Player, at: Vector3, words: String) -> bool:
	## walk up to a thing and press the key
	p.global_position = main.world.ground(at); await get_tree().process_frame; var t: Dictionary = main.nearest_thing(p.global_position); var s: String = "" if t.is_empty() else (t.text.call() if t.text is Callable else t.text)
	if not s.contains(words): print("      found '%s'" % s); return false
	await t.call.call(); await wait(.4)
	while main.director.on: await get_tree().process_frame
	await wait(.4)
	return true
func quiet(k: String): Game.put("camp_" + k); clear()
func slay(k: String): await wait(.6); var b: Boss = main.bosses.get(k); if not is_instance_valid(b): ok(false, "%s never came" % k); return
func _ready():
	main.director.fast = true; await main.begin(true); S = main.shore; var w: World = main.world; var p: Player = Game.player; Game.level = 26; Game.step = 8; for k in ["w1", "w2", "w3", "w4", "w6"]: Game.put(k); w.remove(k)
	p.invuln = 1e9; main.life.evt = 1e9; main.patrol = 1e9; var part: String = main.auto.get("part", "abc"); var e := int(main.auto.get("end", "1"))
	if part.contains("a"): await ground(w); await folk(w, p, e)
	if part.contains("b"): await wood(w, p, e); await lake(w, p, e)
	if part.contains("c"): await rest(w, p, e)
	print("RESULT failures: ", bad); get_tree().quit()

func ground(w: World):
	for k in Shore.ALL:
		var free := 0; var steep := 0; var c: Vector3 = main.where(k)
		for i in 40: var a := i * 2.4; var v := Vector2(c.x + sin(a) * (3 + i * .5), c.z + cos(a) * (3 + i * .5)); free += int(w.push(v, .45).distance_to(v) < .05 and w.h(v.x, v.y) > -.75); steep += int(w.grad(v.x, v.y).length() > .9)
		ok(free > 20 and steep < 6, "%s: %d of 40 spots free, %d steep" % [main._pname(k), free, steep])
	for i in 7:
		var j: Dictionary = w.info.jetties[i]; var low := 9.0; var stuck := 0
		for t in range(0, int(j.L) - 1): var x: float = j.x + j.ux * t; var z: float = j.z + j.uz * t; low = minf(low, w.h(x, z)); stuck += int(w.push(Vector2(x, z), .45).distance_to(Vector2(x, z)) > .3)
		var q := S.mooring(i).origin; ok(low > .3 and stuck == 0 and w.h(q.x, q.z) < -1.2, "landing %d: %.1f above the water, %d blocked, %.1f deep where she lies" % [i, low, stuck, -w.h(q.x, q.z)])

func folk(w: World, p: Player, e: int):
	var n0 := Game.roster.size(); p.global_position = S.spot("weir", 0, -14); await wait(1.4); ok(main.camps.weir.out, "Low Weir is held by %d" % main.camps.weir.live.size()); quiet("weir")
	ok(await use(p, S.spot("weir", -3, 5), "Ring the bell"), "the bell can be rung"); ok(S.done("weir") and Game.roster.size() == n0 + 3 and "st9" in Game.bag, "the drowned answer: %d, and the Sluice-Key" % (Game.roster.size() - n0)); clear()
	var u := Field.spawn("peasant", p.global_position + Vector3(2, 0, 0), Data.HUMAN, 5); u.take(1e9, p); await wait(.3); var r: Unit = Field.raise(u, true); ok(r.kind == "drowned", "raised by the lake: %s" % r.kind); p.global_position = main.where("ws0"); u = Field.spawn("peasant", p.global_position + Vector3(2, 0, 0), Data.HUMAN, 5); u.take(1e9, p); await wait(.3); r = Field.raise(u, true); ok(r.kind == "zombie", "raised far from it: %s" % r.kind); clear()
	quiet("fair"); for k in ["skeleton_archer", "wraith", "skeleton_archer", "palerider"]: Game.roster.append({"kind": k, "src": "guard", "name": "N", "epi": "", "lv": 0, "kills": 0, "id": Game.next_id}); Game.next_id += 1
	main.lieutenant("d_bram"); Field.muster(S.spot("fair", 0, 12)); ok(await use(p, main.where("nan"), "ring"), "the ring can be stepped into"); await wait(.8); var b: Boss = main.bosses.get("nan"); ok(main.boss_live == "nan" and Field.ring != Vector3.INF and S.crowd.size() == 15, "Nan Oxley, a ring, and %d watching" % S.crowd.size())
	await wait(5.0); var near := Field.allies().filter(func(x): return x.flat(Field.ring) < 8.5).size(); ok(near == 0 and b.hp == b.mhp, "your dead stand outside it and keep their hands to themselves (%d inside)" % near); p.global_position = Field.ring + Vector3(14, 0, 0); await wait(.3); ok(Vector2(p.global_position.x - Field.ring.x, p.global_position.z - Field.ring.z).length() < 7.6, "you cannot leave the ring")
	b.phase = 2; b.take(1e9, p); await wait(5.0); ok(S.done("fair") and Field.ring == Vector3.INF and main.boss_live == "" and "ch10" in Game.bag, "she loses once"); var nan := Field.allies().filter(func(x): return x.kind == "b_nan"); ok(nan.size() == 1 and nan[0].trait_ == "swift", "and serves"); var used := Game.used()
	if nan.size(): nan[0].invuln = 0; nan[0].take(1e9, null); await wait(.3); ok(Game.roster.any(func(q): return q.kind == "b_nan"), "a named servant is not lost when they fall"); Game.time += 70; await wait(5.0); ok(Field.allies().any(func(x): return x.kind == "b_nan") and Game.used() == used, "they come back, and cost no command")

func wood(w: World, p: Player, e: int):
	clear(); Game.roster.clear(); quiet("sawyer"); var got := 0
	for i in 7: var t: Transform3D = w.spots["gallows"][i]; got += int(await use(p, t * Vector3(.55, 0, .4), "Cut them down"))
	await wait(1.2); ok(got == 7 and S.hung() == 7 and Game.roster.size() == 7, "seven cut down, %d get up" % Game.roster.size()); await wait(2.0); ok(is_instance_valid(S.reeve), "the Reeve objects"); if not is_instance_valid(S.reeve): return
	var at: Vector3 = S.reeve.global_position; S.reeve.take(1e9, p); await wait(.5); ok(Game.has("sh_reeve"), "the Reeve is dead"); ok(await use(p, at, "Decide"), "and it is up to you"); ok(S.done("sawyer") and (Game.roster.any(func(q): return q.kind == "b_crane") if e == 1 else "ch11" in Game.bag), "answer %d: %s" % [e, "he serves" if e == 1 else "his rope"])

func lake(w: World, p: Player, e: int):
	main.auto["event"] = "5"  # they would like to sing, every time: the fog lands you somewhere else
	clear(); quiet("harbour"); ok(await use(p, S.spot("harbour", 1.5, 11.5), "Board"), "you can ask to come aboard"); await wait(1.0); var b: Boss = main.bosses.get("captain"); ok(main.boss_live == "captain" and is_instance_valid(b), "the captain objects")
	if is_instance_valid(b): b.phase = 2; b.take(1e9, p); await wait(5.0)
	ok(S.done("harbour") and not w.nodes["halcyon"][0].visible and S.ship and S.ship.visible, "the ice goes out, and she floats"); var q := S.spot("harbour", 6, 18); ok(w.push(Vector2(q.x, q.z), .4).distance_to(Vector2(q.x, q.z)) < .1, "nothing left where she stood")
	Game.roster.clear(); for i in 12: Game.roster.append({"kind": "skeleton", "src": "guard", "name": "N", "epi": "", "lv": 0, "kills": 0, "id": 7000 + i})
	for i in [0, 1, 2, 4, 5, 6, 3]:
		await S.sail(3 if i == 0 else 0, i); var v := p.global_position; var h := w.h(v.x, v.z); var wet := Field.allies().filter(func(u): return w.h(u.global_position.x, u.global_position.z) < -.8).size(); ok(wet == 0 and Field.allies().size() >= 12, "%d ashore with you, %d in the lake" % [Field.allies().size() - wet, wet]); clear(); await wait(.7); ok(v.distance_to(S.quay(i)) < 3 and h > .2 and S.berth == i and p.control, "she lands you at %s (%.1f above the water)" % [main._pname(Shore.ALL[i]), h])
		var z := S.quay(i) + S.dir(Shore.ALL[i]) * -30.0 if i < 6 else Vector3(0, 0, 10); var g := v
		for s in 260: g = w.walk(g, Vector2(z.x - g.x, z.z - g.z).normalized() * .15, .42)
		ok(g.distance_to(w.ground(z)) < 9 or g.distance_to(v) > 22, "and you can walk up from there (%d paces)" % int(g.distance_to(v)))
	ok(int(Game.flags.get("sails", 0)) == 7, "seven crossings counted")

func rest(w: World, p: Player, e: int):
	clear(); Game.roster.clear(); quiet("kings"); ok(await use(p, S.spot("kings", 0, -11), "kings"), "the kings are at home"); await wait(.5); ok(S.done("kings") and Game.roster.size() == 1 and "re13" in Game.bag, "%s gets up" % (Game.roster[0].name if Game.roster.size() else "nobody")); ok(await use(p, S.spot("kings", -3.4, -9.4), "Hear"), "the Queen goes on reading")
	quiet("engine"); var n0: int = main.camps.bone1.left.size(); var t0 := S.targets().size(); ok(await use(p, S.spot("engine", 4.2, 5), "Old Mercy"), "Old Mercy can be loaded"); ok(S.done("engine") and S.targets().size() == t0 - 1 and "sh10" in Game.bag, "she throws: %d camps left in reach" % S.targets().size()); var k: String = ["ash0", "bone0", "bone1", "bone2", "titanwatch", "ash1"].filter(func(x): return Game.has("merc_" + x))[0]; Game.flags.erase("merc_bone1"); var b1: Dictionary = main.camps.bone1; p.global_position = main.where("bone1"); Game.flags.erase("camp_bone1"); b1.out = false; b1.left = main.garrison(b1.info); await wait(1.0); var bn: int = b1.live.size(); S.smash("bone1"); await wait(.8); ok(b1.live.filter(func(u): return is_instance_valid(u) and not u.dead).size() <= int(ceil(bn * .5)) and bn > 3, "and half of one that was awake (%d)" % bn); clear(); ok(main.camps[k].left.size() <= int(ceil(main.garrison(main.camps[k].info).size() * .5)), "half of %s is gone" % k)
	Game.put("boss_hale"); main.necro.siege = {"live": [], "wave": 1, "rest": 9.0, "hp": 1.0}; var foe := range(5).map(func(i): return Field.spawn("knight", main.where("start") + Vector3(i * .8, 0, 10), Data.HUMAN, 20)); main.necro.siege = {}; var h0: float = foe[0].hp; S.drop(foe[0].global_position, 5.2, 400.0); await wait(2.0); var f0: Variant = foe[0]; ok(not is_instance_valid(f0) or f0.dead or f0.hp < h0, "a stone from the Ashfields"); clear()
	p.invuln = -1; p.hp = Game.max_hp(); p.global_position = w.ground(Vector3(0, 0, 24)); await wait(.2); var burnt := 0.0; var clear_ := 0
	for i in 40: p.hp = Game.max_hp(); await wait(.4); burnt = maxf(burnt, 1.0 - p.hp / Game.max_hp()); clear_ += int(p.hp == Game.max_hp())
	ok(burnt > .04 and clear_ > 24, "the lamp comes round: at most %d%% of your life each time, %d of 40 moments safe" % [int(burnt * 100), clear_]); p.invuln = 1e9
	Game.give("ch0"); var pts := Game.points; ok(await use(p, S.spot("isle", 0, 5.2), "Knock"), "somebody answers the door"); ok(S.done("isle") and Game.points >= pts + 1 and (Game.has("isle_kept") if e == 1 else (S.done("dark") and not S.light.visible)), "answer %d: %s" % [e, "it burns" if e == 1 else "it is dark"]); ok(("ch12" if e == 1 else "re14") in Game.bag, "and something to carry")
	Game.save_game(); var f: Dictionary = Game.flags.duplicate(); var rs := Game.roster.size(); Game.reset(); ok(Game.load_game() and Game.roster.size() == rs and Game.has("sh_isle"), "saved and loaded"); await main.start(false); await wait(.6); ok(S.done("kings") and S.light.visible == (e == 1) and f.size() == Game.flags.size(), "the world remembers"); main.menu.ferry(0); await get_tree().process_frame; main.menu.book("journal"); await get_tree().process_frame; main.menu.book("map"); await get_tree().process_frame; main.menu.book("deeds"); await get_tree().process_frame; main.menu.close(); ok(main.legend.tally("shores") == S.tally(), "%d shores counted" % S.tally())
