extends Node
var main: Node; var bad := 0
func check(n: String, ok: bool): print(("ok    " if ok else "FAIL  ") + n); bad += 0 if ok else 1
func secs(t: float): for i in int(t * 30): await get_tree().process_frame
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; main.menu.diff = 1; await main.begin(true); var p: Player = Game.player; Game.level = 14; Game.step = 8; for w in ["w1", "w2", "w3", "w4", "w6"]: Game.put(w)
	for b in ["hale", "elowen", "bram"]: Game.put("boss_" + b); Game.put("met_" + b)
	main.things.clear(); main.build_state(); p.hp = Game.max_hp(); p.invuln = 9999
	var n := 0; var s0 := Game.souls
	for t in main.things.duplicate(): if t.text is String and (t.text.begins_with("Desec") or t.text.begins_with("Open")) and t.on.call(): p.global_position = main.world.ground(t.pos); t.call.call(); n += 1
	check("shrines and chests used: %d (want 48)" % n, n == 48); check("every findable item found: %d" % Game.bag.size(), Game.bag.size() == 14); check("souls gained", Game.souls > s0)
	var k := 0
	for t in main.things.duplicate(): if t.text is String and t.text.begins_with("Take a") and t.on.call(): t.call.call(); k += 1
	check("keepsakes %d" % main.ks(), main.ks() == 5); await main.director.talk_tobias(); check("Tobias joins", "d_tobias" in Game.lts); await secs(1)
	for b in ["bone0", "bone1", "bone2"]: Game.put(b)
	await main.director.titan(); check("Titan ability granted and on bar", Game.rank("titan") == 1 and "titan" in Game.bar)
	for s in Data.SKILLS: Game.skills[s] = Data.SKILLS[s].max
	Game.points = 3; p.global_position = main.world.ground(main.where("har1")); await secs(.5); main.state = "test"
	for s in Data.SKILLS:
		if not Data.SKILLS[s].get("act", false): continue
		for u in Field.units.duplicate(): u.remove()
		for c in Field.corpses.duplicate(): c.remove()
		var foes := []; for i in 6: var u := Field.spawn("guard", p.global_position + Vector3(sin(i) * 3, 0, -5 - i * .4), 1, 6); foes.append(u); u.awake = true
		for i in 3: var u := Field.spawn("peasant", p.global_position + Vector3(i - 1, 0, -3), 1, 4); u.die(p)
		await secs(.2); p.yaw = 0; p.pitch = -.12; p.ess = 999; p.act_t = 0; p.cds.clear(); p.aim_unit = foes[0]; p.aim_point = foes[0].eye(); var h := 0.0; for u in foes: h += u.hp
		if s == "lancet": for u in foes: u.ail(4)
		var r := true; if s == "drain": for i in 20: p.aim_unit = foes[0]; p.drain(.05); await get_tree().process_frame
		else: p.bot = {"dir": Vector2.ZERO}; r = p.cast(s)
		await secs(2.6); var h2 := 0.0; for u in foes: if is_instance_valid(u) and not u.dead: h2 += u.hp
		var fx: bool = h2 < h or s == "march" or p.shield > 0 or Field.frenzy > 0 or Field.allies().size() > 0 or foes.any(func(u): return is_instance_valid(u) and (u.curse > 0 or u.flee > 0 or u.root_t > 0 or u.charm > 0)); check("ability %-8s cast %s, enemy health %d -> %d, allies %d" % [s, r, h, h2, Field.allies().size()], r and fx)
	for u in Field.units.duplicate(): u.remove()
	main.state = "play"; Game.roster.clear()
	for i in 4: var u := Field.spawn("peasant", p.global_position + Vector3(i, 0, 2), 1, 4); u.die(p); await secs(.1); Field.raise(u)
	await secs(4); check("raised four, all standing", Field.allies().filter(func(u): return u.kind == "zombie" and not u.dead).size() == 4)
	for pg in ["skills", "horde", "relics", "journal", "map"]: main.menu.book(pg, pg == "map"); await get_tree().process_frame; await get_tree().process_frame
	main.menu._click_slot(1); main.menu._click_lt("d_tobias"); main.menu.altar(); await get_tree().process_frame; main.menu.pause(); await get_tree().process_frame; main.menu.controls(); await get_tree().process_frame; main.menu.settings(func(): pass); await get_tree().process_frame; main.menu.close(); check("all menus open and close", not get_tree().paused)
	Game.give("st5"); Game.equip("sh5"); check("gear raises power", Game.power() > 1.5); Game.respec(); check("respec returns points: %d" % Game.points, Game.points > 20)
	await main.travel(3); check("fast travel", p.global_position.distance_to(main.where("ws3")) < 3)
	p.invuln = 0; p.control = true; p.take(99999, null); check("you can die", p.dead); await secs(9); check("and rise again at a waystone", not p.dead and p.hp > 0)
	Game.save_game(); var lv := Game.level; var rs := Game.roster.size(); await main.begin(false); check("save and load keep level %d and horde %d" % [Game.level, Game.roster.size()], Game.level == lv and Game.roster.size() == rs); print("RESULT failures: ", bad); get_tree().quit()
