extends Node
# the fair once it is yours: every game played by a pretend player who is good at it, and one who is not; the tickets, the prizes, and a save
var main: Node; var bad := 0; var p: Player; var F: Fair; var W: World
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t).timeout
func use(x: float, z: float, words: String) -> bool:
	p.global_position = F.at(x, z); await wait(1.1); var t: Dictionary = main.nearest_thing(p.global_position); var s: String = "" if t.is_empty() else (t.text.call() if t.text is Callable else t.text)
	if not s.begins_with(words): ok(false, "found '%s', wanted '%s'" % [s, words]); return false
	t.call.call(); await wait(.3); return true
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); p = Game.player; F = main.fair; W = main.world; Game.level = 14; Game.step = 6; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; p.invuln = 1e9; Game.souls = 5000; for k in ["w1", "a_har", "realm0_0", "realm1_0", "realm0_1", "realm1_1"]: Game.put(k)
	for c in main.camps: Game.put("camp_" + c)
	for c in Data.CHAMPIONS: Game.put(c)
	await wait(.3); ok(F.bits.is_empty() and not F.open_(), "no fair of yours yet"); main.shore.finish("fair"); await wait(.4); ok(F.bits.size() > 20, "%d things and people at it" % F.bits.size()); for q in [[-15.5, 19], [10, 16], [-20, 23.4], [0, 11.4], [15.2, 19], [-15, 19], [7.4, 15.4]]: var v := Vector2(F.at(q[0], q[1]).x, F.at(q[0], q[1]).z); ok(W.push(v, .45).distance_to(v) < .05 and W.h(v.x, v.y) > .3, "somewhere to stand at %s" % [q]) if W.push(v, .45).distance_to(v) >= .05 or W.h(v.x, v.y) <= .3 else null
	for i in 9: for e in [["zombie", 30], ["skeleton", 22], ["revenant", 26]]: if i < 3: Game.roster.append({"kind": e[0], "src": "guard", "name": "%s %d" % [e[0], i], "epi": "", "lv": 0, "kills": e[1] - i, "id": Game.next_id}); Game.next_id += 1
	Field.muster(p.global_position); await wait(.4)
	# heads: aim at the nearest one every time
	if await use(-15.5, 19, "Knock"):
		ok(F.on == "shoot" and F.heads.size() == 9 and main.hud.meter.visible, "skulls on the rail"); var t := 0.0
		while F.on == "shoot" and t < 45: var h: Dictionary = F.heads.filter(func(q): return q.gold)[0] if F.heads.any(func(q): return q.gold) else F.heads[0]; var o := p.cam.global_position; p.bot = {"hit": true, "ray": [o, (h.n.global_position - o).normalized()]}; await get_tree().process_frame; t += get_process_delta_time()
		p.bot = {}; ok(F.on == "" and F.tickets() > 0 and p.at_game == null, "%d heads in %d seconds, %d tickets" % [int(Game.flags.best_heads), int(t), F.tickets()])
	# the hammer
	var T := F.tickets(); await wait(.5)
	if await use(10, 16, "Ring the bell"):
		ok(F.man != null, "%s has it" % (F.man.entry.name if F.man else "nobody")); var t := 0.0
		while F.on == "strike" and t < 40: p.bot = {"hit": main.hud.meter.v > .87 and main.hud.meter.v < .95}; await get_tree().process_frame; t += get_process_delta_time()
		p.bot = {}; ok(F.on == "" and F.tickets() >= T + 5, "it rang: %d tickets" % (F.tickets() - T))
	# the hounds, twenty times over
	var won := 0; var s0 := Game.souls
	for n in 6:
		main.auto["end"] = str(n % 5); Game.souls = maxi(Game.souls, 1000); var s := Game.souls; await wait(.3); if not await use(-20, 23.4, "Back"): break
		var t := 0.0; while F.on == "race" and t < 25: p.bot = {"hit": F.dogs.size() == 5 and F.dogs[0].x > 6}; await get_tree().process_frame; t += get_process_delta_time()
		won += int(Game.souls > s); if n == 0: ok(F.on == "" and Game.souls != s and t < 14, "a race, %.1f seconds, %+d souls" % [t, Game.souls - s])
	p.bot = {}; ok(F.on == "" and F.dogs.is_empty(), "six races, %d won" % won)
	# the ring
	main.auto["end"] = "0"; Field.muster(p.global_position); await wait(.4); var beat := 0
	for n in 12:
		if F.rung() >= 5: break
		main.auto["end"] = str(n % 3); if not await use(0, 11.4, "Put"): break
		var t := 0.0; if n == 0: ok(Field.allies().size() == 1 and Field.foes_of(0).size() == 1 and F.crowd.size() == 16, "one of yours, one of theirs, and everybody watching")
		while F.on != "" and t < 100: await get_tree().process_frame; t += get_process_delta_time()
		print("      try %d: %d beaten, %.0f s" % [n, F.rung(), t]); beat = F.rung(); await wait(.3)
	ok(beat >= 1 and F.on == "" and Field.allies().size() == Game.roster.size() and Game.roster.size() == 9, "%d of 5 beaten, and nobody lost" % beat)
	# prizes
	Game.flags["tickets"] = 90; for n in 5: main.auto["end"] = "0"; await wait(.2); await use(15.2, 19, "Prizes")
	ok(Game.has("balloon") and "ch24" in Game.bag and "sh14" in Game.bag and "st13" in Game.bag and Game.has("nan_points"), "one of everything"); await wait(.4); ok(is_instance_valid(F.balloon), "and it follows you"); Game.flags["tickets"] = 1; main.auto["end"] = "0"; var pt := Game.points; await use(15.2, 19, "Prizes"); ok(Game.points == pt, "not for one ticket")
	# leaving half way
	await use(-15.5, 19, "Knock"); F.stop(); ok(F.on == "" and F.heads.is_empty() and p.at_game == null, "you can walk off"); print("RESULT failures: ", bad); get_tree().quit()
