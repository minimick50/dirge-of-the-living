extends Node
# plays every cutscene at full length (no skipping) and reports length and anything left behind
var main: Node
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); main.director.fast = false; var d: Director = main.director; var p: Player = Game.player; Game.level = 20; Game.lts = ["d_hale"]; for w in ["w1", "w2", "w3", "w4", "w6"]: Game.put(w)
	var list := {"prologue": func(): await d.prologue(), "dunmere": func(): await d.dunmere(), "ward": func(): await d.ward(main.ward("w1")), "harrow": func(): await d.harrow_scene(), "frost": func(): await d.frost_scene(), "wall": func(): await d.wall_scene(), "gate": func(): await d.gate(), "letter": func(): await d.letter(), "titan": func(): await d.titan(), "tobias": func(): await d.talk_tobias()}
	for k in ["hale", "elowen", "bram", "ysolde", "cassian"]: list[k + " intro"] = func(): await d.boss_intro(k)
	for k in ["hale", "elowen", "bram", "ysolde", "cassian"]: list[k + " outro"] = func(): var u := Field.spawn(k, main.where(k), 1, 5); u.die(p); await d.boss_outro(k, u)
	for i in 5: Game.put("ks%d" % i)
	if not is_instance_valid(main.tobias): main._tobias()
	list["restless 0"] = func(): main.auto["end"] = "0"; await d.restless(0, main.where("crypt") + Vector3(13, 0, 10))
	list["restless 5"] = func(): main.auto["end"] = "1"; await d.restless(5, main.where("bone0") + Vector3(14, 0, 11))
	for n in 3: list["company %d" % n] = func(): await d.company(n, main.where("harrow") + Vector3(0, 0, 60))
	for k in 12:
		if k / 2 == 5: continue
		list["stay %d%s" % [k / 2, "ab"[k % 2]]] = func(): var i := k / 2; main.auto["end"] = str(k % 2); main.state = "play"; Game.step = 18; p.global_position = main.world.ground(main.stay.home(i) + Vector3(2, 0, 2)); main.stay._body(i, main.stay.home(i)); main.stay.folk[i].a.visible = true; await main.stay._finish(i, main.stay.folk[i].a, [["st0h", "st0i", "st0j"], ["st1g", "st1h"], ["st2e", "st2f"], ["st3e"], ["st4e", "st4f", "st4g", "st4h"]][i])
	for e in 2:
		list["field %d" % e] = func(): main.state = "play"; Game.step = 14; Game.flags.erase("bt_met"); main.fight_hold = 0; main.auto["end"] = str(e); await main.battle.begin(); await d.field_end(); main.battle.over()
	for e in 2:
		list["stacks %d" % e] = func():
			main.state = "play"; Game.step = 12; Game.flags.erase("stacks_done"); Game.put("stacks_met"); main.fight_hold = 0; main.auto["end"] = str(e); d.fast = true; await main.deep.enter("stacks"); main.stacks.busy = true; d.fast = false; await d.after_hours(main.stacks.at(0, 0, -17.6)); await d.read_out(main.stacks.at(0, 0, -17.6)); d.fast = true; main.stacks.busy = false; await main.deep.leave(); d.fast = false
	for e in 2:
		list["nave %d" % e] = func():
			main.state = "play"; Game.step = 17; Game.flags.erase("nave_done"); Game.put("nave_met"); main.fight_hold = 0; main.auto["end"] = str(e); d.fast = true; await main.deep.enter("nave"); main.nave.od.active = false; Field.paused = true; d.fast = false; await d.service(main.nave.at(0, 0, -14)); await d.service_end(main.nave.at(0, 0, -8)); d.fast = true; main.fight_hold = 0; await main.deep.leave(); d.fast = false
	for i in 7:
		list["six %d" % i] = func():
			var D: Deep = main.deep; main.state = "play"; main.fight_hold = 0; main.auto["end"] = str(i % 2); d.fast = true; D.enter("barrow" if i < 6 else "seventh", i % 6)
			while D.busy: await get_tree().process_frame
			if i < 6: await D.floor_(3)
			d.fast = false; if i < 6: await d.sleeper(i, D.rooms[1].mid + Vector3(0, 0, -1))
			else: await d.seventh(D.rooms[1].mid + Vector3(0, 0, -1))
			d.fast = true; await D.leave(); d.fast = false
	var only: String = main.auto.get("only", "")
	for k in list:
		if only != "" and not k in only.split(",") and not (only in ["six", "stay", "company", "nave", "stacks", "field"] and k.begins_with(only)): continue
		main.state = "test"; p.global_position = main.world.ground(main.where(k.split(" ")[0]) + Vector3(0, 0, 14) if main.places.has(k.split(" ")[0]) else main.where("start")); var t := 0.0; var done := [false]; var f := func(): await list[k].call(); done[0] = true
		f.call(); var says := 0; var lt := ""
		while not done[0] and t < 260:
			await get_tree().process_frame; t += get_process_delta_time()
			if main.hud.sub.text != lt: lt = main.hud.sub.text; says += 1
		await get_tree().process_frame; print("%-14s %s %5.1fs  lines %d  left-over actors %d props %d  control %s  camera %s  bars %.1f" % [k, "ok  " if done[0] else "HUNG", t, says, d.cast.size(), d.props.size(), p.control, p.cam.current, main.hud.letter_to])
	print("films done"); get_tree().quit()
