extends Node
# the last service: the door, the building, every window by hand and by lance, the light, dying in there, leaving, and both ways it can end (end=0|1). fight=1 plays it with a real horde and nobody immortal
var main: Node; var bad := 0; var N: Nave; var D: Deep; var p: Player
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func inn():
	p.global_position = main.world.ground(main.where("nave") + Vector3(.5, 0, .5)); main.fight_hold = 0; await wait(.3); var t: Dictionary = main.nearest_thing(p.global_position); ok(not t.is_empty() and t.text is Callable and (t.text.call() as String).begins_with("Go into the cathedral"), "the side door is there, and opens"); D.enter("nave"); var s := 0
	while (D.busy or not D.on or not p.control) and s < 400: s += 1; await get_tree().process_frame
	await wait(.6)
func _ready():
	main.director.fast = true; await main.begin(true); N = main.nave; D = main.deep; p = Game.player; var w: World = main.world; Game.level = 26; Game.step = 16; p.invuln = 1e9; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; var end := int(main.auto.get("end", "1")); Game.skills["lance"] = 3; for k in ["w1", "w2", "w3", "w4", "w6", "gate"]: Game.put(k)
	for c in main.camps: Game.put("camp_" + c)
	var kinds := ["skeleton", "revenant", "skeleton_archer", "wraith", "bulwark", "revenant", "skeleton", "dirge"]
	for i in (14 if main.auto.has("fight") else 5): Game.roster.append({"kind": kinds[i % 8], "src": "guard", "name": "S%d" % i, "epi": "", "lv": 0, "kills": 10, "id": 900 + i})
	Field.muster(p.global_position); ok(not N.open_(), "shut until the plaza is yours"); Game.step = 17; await inn()
	ok(D.on and D.kind == "nave" and N.win.size() == 6 and N.lit() == 6, "six windows"); ok(N.choir.size() == 12 and N.od != null and N.od.active, "twelve singers and somebody to lead them"); ok(Sfx.cur == "hymn", "   singing")
	var n := 0; for k in Deep.NC * Deep.NC: n += int(D.walk[k] and D.flow[k] < Deep.INF_)
	ok(n > 330, "%d squares of floor can be walked on" % n); ok(Field.allies().all(func(u): return D.walk[D.cell(u.global_position)] == 1), "your dead are all standing somewhere sensible")
	for x in N.win: ok(D.flow[D.cell(D.near(x.p))] < Deep.INF_ and D.near(x.p).distance_to(x.p) < 2.6, "   the window at %d, %d can be walked up to" % [x.s, x.z])
	if main.auto.has("fight"): await fight(); return
	var hp0 := p.hp; p.invuln = 0; var hurt := false
	for i in 40: p.hp = Game.max_hp(); p.global_position = N.at(8, 0, 5); await wait(.25); hurt = hurt or p.hp < Game.max_hp()
	ok(hurt, "the light hurts"); p.invuln = 1e9; p.hp = hp0; ok(N.od.def.armor > .7, "she is well protected (%.2f)" % N.od.def.armor)
	## falling in there
	p.invuln = 0; p.ward_cd = 1e9; Game.skills.erase("embrace"); p.take(1e7, null); await wait(9.0); ok(not D.on and not p.dead and p.control and not N.on, "falling puts you outside, on your feet"); p.invuln = 1e9
	await inn(); ok(N.lit() == 6 and N.od.active, "and it is all still going on")
	## leaving
	for i in 2: N.smash(N.win[i])
	ok(N.lit() == 4, "two broken"); main.fight_hold = 0; await D.leave(); await wait(.5); ok(not D.on and w.under == -1, "out by the vestry"); await inn(); ok(N.lit() == 6, "somebody has been up a ladder")
	## by hand, and by lance
	for i in 6:
		var x: Dictionary = N.win[i]; p.global_position = D.near(x.p); await wait(.15)
		if i % 2: var g: Vector3 = x.n.global_position + Vector3(0, 3.0, 0); Proj.fire("lance", Data.UNDEAD, g + Vector3(-x.s * 6.0, 0, 0), g, 34, 5, p, {}); await wait(.5)
		else: var t: Dictionary = main.nearest_thing(p.global_position); ok(not t.is_empty() and t.text is String and t.text == "Break the window", "   can be reached"); if not t.is_empty(): t.call.call()
		await wait(.3); ok(not x.lit, "window %d %s" % [i, "by lance" if i % 2 else "by hand"])
	ok(N.lit() == 0 and Sfx.cur == "softly" and N.objective() == "Finish it", "only the singing now"); await wait(.2); ok(N.od.def.armor < .01, "   and nothing protecting her"); ok(N.guard.size() > 6, "   %d came to help" % N.guard.size())
	main.auto["end"] = str(end); N.od.phase = 2; N.od.take(1e9, p); var s := 0.0
	while not Game.has("nave_done") and s < 40: await wait(.5); s += .5
	await wait(1.0); ok(int(Game.flags.get("nave_done", 0)) == end + 1, "it is over"); ok("re16" in Game.bag if end == 0 else Game.roster.any(func(e): return e.name == "Precentor Odile"), "   and paid for"); ok(p.control and N.over and main.fight_hold <= 0 and main.hud.boss == null, "   quiet"); await D.leave(); await wait(.5); ok(not D.on, "outside"); await inn(); ok(N.over and N.od == null and N.lit() == 0, "going back in: nobody there"); await D.leave(); await wait(.3)
	main.menu.book("journal"); await get_tree().process_frame; main.menu.close(); print("RESULT failures: ", bad); get_tree().quit()
func fight():
	print("a ray does ", int(Data.dmg("guard", 26) * 1.7), " of ", int(Game.max_hp())); for k in Data.SKILLS: while Game.can_learn(k) and Game.points > 0: Game.learn(k)
	p.invuln = 0; p.hp = Game.max_hp(); var s := 0.0; var low := 1.0; var broke := []; var n0 := Game.roster.size()
	while not Game.has("nave_done") and s < 420 and not p.dead:
		var x: Array = N.win.filter(func(q): return q.lit)
		if not x.is_empty() and s > 6 + broke.size() * 14:
			var q: Dictionary = x[0]; p.global_position = p.global_position.move_toward(D.near(q.p), 4.0)
			if p.global_position.distance_to(q.p) < 3.4: N.smash(q); broke.append(int(s))
		elif N.od and is_instance_valid(N.od) and not N.od.dead: p.aim_unit = N.od; p.aim_point = N.od.eye(); p.bot = {"dir": Vector2(sin(s * .7), 0), "attack": true, "slot1": int(s * 2) % 4 == 0}; if N.lit() == 0: Field.tell("attack", N.od.global_position, N.od)
		if randf() < .5 and p.dodge_cd <= 0: p.dodge()
		if p.hp < Game.max_hp() * .5: var c := Field.corpse_near(p.global_position, 30.0); if c: p.global_position = c.global_position; p.near_corpse = c; p.devour()
		low = minf(low, p.hp / Game.max_hp()); await wait(.5); s += .5
	print("FIGHT %s after %d s, windows at %s, lowest health %d%%, your dead %d of %d" % ["won" if Game.has("nave_done") else ("lost" if p.dead else "still going"), int(s), str(broke), int(low * 100), Field.allies().size(), n0]); get_tree().quit()
