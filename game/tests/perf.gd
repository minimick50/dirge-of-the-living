extends Node
# milliseconds of game logic per frame, with nothing drawn, in the heaviest places
var main: Node
func _ready():
	OS.low_processor_usage_mode_sleep_usec = 1; Engine.max_fps = 0; main.director.fast = true; await main.begin(true); var w: World = main.world; var p: Player = Game.player; Game.level = 30; Game.step = 15; Game.put("gate"); Game.put("cmd_bonus", 12); Game.skills["legion"] = 6
	for k in ["w1", "w2", "w3", "w4", "w6"]: Game.put(k); w.remove(k)
	Game.lts = ["d_hale", "d_cassian"]; Game.lt_on = Game.lts.duplicate(); main.state = "play"
	for a in [["quiet moor, no horde", "start", 0], ["quiet moor, full horde", "start", 1], ["Harrow village", "harrow", 1], ["city plaza battle", "plaza", 1], ["barracks battle", "barracks", 1]]:
		for u in Field.units.duplicate(): u.remove()
		for c in Field.corpses.duplicate(): c.remove()
		Game.roster.clear()
		if a[2]:
			var k := ["zombie", "skeleton", "skeleton_archer", "bone_hound", "skeleton", "wraith", "revenant"]; var i := 0
			while Game.used() + int(Data.UNITS[k[i % 7]].cost) <= Game.command(): Game.roster.append({"kind": k[i % 7], "src": "guard", "name": "x", "epi": "", "lv": 0, "kills": 0, "id": i}); i += 1
		p.global_position = w.ground(main.where(a[1]) + Vector3(0, 0, 14)); p.invuln = 1e9; Field.muster(p.global_position); main.region = -1; await get_tree().create_timer(1.5).timeout
		var fr: Array = []; var t0 := Time.get_ticks_usec(); var n0 := Field.units.size()
		while fr.size() < 600: await get_tree().process_frame; var t := Time.get_ticks_usec(); fr.append((t - t0) / 1000.0); t0 = t
		var tot: float = fr.reduce(func(x, y): return x + y, 0.0); fr.sort(); print("%-26s units %3d>%3d horde %2d   average %5.2f ms   typical %5.2f   worst 5%% %5.2f   worst %5.2f" % [a[0], n0, Field.units.size(), Field.allies().size(), tot / fr.size(), fr[300], fr[570], fr[599]])
	get_tree().quit()
