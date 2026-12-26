extends Node
# the new people, living and otherwise. part=living|dead|all
var main: Node; var bad := 0; var p: Player; var at := Vector3.ZERO
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t).timeout
func put(k: String, team: int, z: float, x := 0.0) -> Unit: var u := Field.spawn(k, main.world.ground(at + Vector3(x, 0, -z)), team, 16); u.awake = true; u.temp = false; return u
func clear():
	for u in Field.units.duplicate() + Field.corpses.duplicate(): if is_instance_valid(u): u.remove()
	for q in Field.root.get_children(): if q is Miasma: q.queue_free()
	await wait(.1)
func until(f: Callable, t := 12.0) -> bool:
	while t > 0 and not f.call(): await wait(.1); t -= .1
	return f.call()
func still(u: Unit) -> Unit: u.def.spd = 0.0; u.dmg = .01; u.mhp = 9e5; u.hp = 9e5; u.skill_t = 1e9; return u
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); p = Game.player; Game.level = 20; Game.step = 12; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; main.legend.hunt_t = 1e9; p.invuln = 1e9; for c in main.camps: Game.put("camp_" + c)
	Game.roster.clear(); at = main.world.ground(main.where("start") + Vector3(14, 0, -34)); p.global_position = main.world.ground(at + Vector3(0, 0, 22)); await clear(); await call("_" + str(main.auto.get("part", "living"))); print("RESULT failures: ", bad); get_tree().quit()
func _living():
	var c := put("cordon", 1, 0); var s := still(put("skeleton", 0, 2.4)); c.target = s; ok(await until(func(): return s.root_t > 0), "a cordon man holds on"); await clear()
	var u := put("carter", 1, 0); s = still(put("skeleton", 0, 2.4)); var b := put("guard", 1, 4, 2); b.die(p); u.skill_t = 0; ok(await until(func(): return not is_instance_valid(b) or b.gone), "a cart-man takes one away"); await clear()
	var d := put("doctor", 1, 0); s = still(put("skeleton", 0, 9)); d.target = s; ok(await until(func(): return Field.root.get_children().any(func(q): return q is Miasma and q.team == 1)), "a doctor's bottle"); var h := s.hp; ok(await until(func(): return s.hp < h, 9.0), "burns the dead"); var g := put("guard", 1, 9, 1); g.hp = g.mhp * .4; h = g.hp; await wait(1.0); ok(g.hp > h, "and mends the living"); await clear()
	var f := put("flagel", 1, 0); var full := f.hit(); f.hp = f.mhp * .2; ok(f.hit() > full * 1.9, "worse when hurt: %d, and then %d" % [int(full), int(f.hit())]); await clear()
	var l := put("limer", 1, 0); s = still(put("skeleton", 0, 8)); b = put("guard", 1, 8, 1); b.die(p); l.skill_t = 0; ok(await until(func(): return not is_instance_valid(b) or b.gone), "lime"); await clear()
	var r := put("ratter", 1, 0); s = still(put("skeleton", 0, 3)); r.skill_t = 0; r.target = s; ok(await until(func(): return Field.units.any(func(q): return q.kind == "rat")), "rats"); for q in Field.units.duplicate(): if q.kind == "rat": q.die(p)
	await wait(.3); ok(not Field.corpses.any(func(q): return q.kind == "rat" and not q.gone), "which leave nothing behind"); await clear()
	var z := put("surgeon", 1, 0); s = still(put("skeleton", 0, 1.8)); z.target = s; z.hp = z.mhp * .3; z.skill_t = 0; h = z.hp; ok(await until(func(): return z.hp > h * 1.8), "a surgeon sews himself up"); z.hp = z.mhp * .3; z.skill_t = 0; h = z.hp; await until(func(): return z.puppet.current == "cast"); z.take(z.mhp * .16, p, {"nb": true}); await wait(1.6); ok(z.hp < h, "unless you stop him"); await clear()
	var y := put("falconer", 1, 0); s = still(put("skeleton", 0, 12)); y.target = s; h = s.hp; ok(await until(func(): return s.hp < h), "a hawk"); await clear()
	var n := put("fencer", 1, 0); n.def.block = 1.0; n.skill_t = 1e9; n.def.atk = ["thrust"]; n.cd = 1e9; n.def.spd = 0.0; s = still(put("skeleton", 0, 1.6)); h = s.hp; n.busy = 0; n.take(10, s); ok(await until(func(): return s.hp < h, 2.0), "a blow, answered"); await clear()
	var B := put("bear", 1, 0); s = still(put("skeleton", 0, 4)); s.def.erase("block"); B.skill_t = 0; B.target = s; ok(await until(func(): return s.puppet.current == "kneel_idle"), "a bear, and what they remember about bears")
func _dead():
	for k in ["cordon", "carter", "doctor", "flagel", "limer", "ratter", "surgeon", "falconer", "fencer", "bear"]:
		await clear(); Game.roster.clear(); var u := put(k, 1, 3); u.die(p); await wait(.3); var r := Field.raise(u, true); var into: String = Data.UNITS[k]["raise"]; ok(r != null and r.kind == into and Game.roster.size() == 1, "%s gets up as %s" % [Data.UNITS[k].n, Data.UNITS[into].n]); await wait(2.4); r.skill_t = 0; p.global_position = main.world.ground(at + Vector3(0, 0, 5)); var v := still(put("guard", 1, 11 if Data.UNITS[into].get("rng", 2) > 10 else 4)); v.def.erase("block"); var c := put("guard", 1, 5, 2); c.die(p); var h := v.hp; ok(await until(func(): return v.hp < h, 14.0), "      and does its work"); Game.save_game()
		if into == "undertaker": ok(await until(func(): return Field.units.any(func(q): return q.kind == "shade"), 14.0), "      and somebody helps")
		if into == "piper": ok(await until(func(): return Field.units.any(func(q): return q.kind == "deadrat"), 14.0), "      with rats")
		r.credit(8); ok(r.rank == 1 and Data.rank_name(r.entry) == Data.TIERS[into][0], "      and gets on: %s" % Data.rank_name(r.entry))
	main.menu.book("horde"); await get_tree().process_frame; ok(main.menu.page == "horde", "the page"); main.menu.close()
func _all():
	## where they are to be found
	var seen := {}
	for c in main.world.info.camps:
		for l in main.garrison(c):
			var k: String = Data.LETTER[l]; if not seen.has(k): seen[k] = []
			if not int(c.region) in seen[k]: seen[k].append(int(c.region))
	for k in ["cordon", "carter", "doctor", "flagel", "limer", "ratter", "surgeon", "falconer", "fencer", "bear"]: ok(seen.has(k), "      %s: %s" % [Data.UNITS[k].n, seen.get(k, []).map(func(r): return Data.REGIONS[r])]); ok(Data.MEET.has(k) and Data.TIERS.has(Data.UNITS[k]["raise"]) and Data.UNITS[Data.UNITS[k]["raise"]].has("desc"), "      and what is said of them")
	var home := OS.get_user_data_dir().path_join("was"); DirAccess.make_dir_recursive_absolute(home); var f := FileAccess.open(home.path_join("save.json"), FileAccess.WRITE); f.store_string("{\"level\": 7}"); f.close(); if FileAccess.file_exists("user://save.json"): DirAccess.remove_absolute(OS.get_user_data_dir().path_join("save.json"))
	ok(Settings.inherit(home) == 1 and FileAccess.get_file_as_string("user://save.json").contains("7"), "a save from before the name was changed"); f = FileAccess.open("user://save.json", FileAccess.WRITE); f.store_string("{\"level\": 9}"); f.close(); ok(Settings.inherit(home) == 0 and FileAccess.get_file_as_string("user://save.json").contains("9"), "but not over a newer one"); ok(OS.get_user_data_dir().ends_with("Bring Out the Dead"), "kept in %s" % OS.get_user_data_dir().get_file())
