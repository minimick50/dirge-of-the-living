extends Node
# the long avenue: it goes up when the gate is down, the gaps can be walked, the bridges carry people until somebody cuts one, every door has something behind it, and it ends either way. cut=0|1
var main: Node; var bad := 0; var p: Player; var T: Streets
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func press(at: Vector3, starts: String) -> bool:
	p.global_position = at; await wait(.3); var th: Dictionary = main.nearest_thing(p.global_position); var t: String = "" if th.is_empty() else (th.text.call() if th.text is Callable else str(th.text)); if not t.begins_with(starts): print("      there it says: ", t); return false
	th.call.call(); return true
func _ready():
	main.director.fast = true; await main.begin(true); p = Game.player; T = main.streets; Game.level = 24; Game.step = 15; p.invuln = 1e9; main.notice.due = 1e9; main.patrol = 1e9; main.life.evt = 1e9; var cutting := int(main.auto.get("cut", "0")) == 1; var W: World = main.world
	for k in ["w1", "w2", "w3", "w4", "w6", "a_dawn", "gate", "camp_gate1", "camp_dh0"]: Game.put(k)
	W.remove("gate"); ok(main.quest.step().id == "city", "it is the step it is for"); p.global_position = T.at(-60, 0); await wait(1.2); ok(not T.on, "nothing from a long way off"); p.global_position = T.at(4, 0); await wait(1.2); ok(T.on, "and there it is")
	var F := T.foes(); ok(F.size() == 8, "%d at the barricades" % F.size()); var wall := 0; for u in F: var q := Vector2(u.global_position.x, u.global_position.z); wall += int(W.push(q, .3).distance_to(q) > .05)
	ok(wall == 0, "nobody standing in anything (%d)" % wall); var c := T.at(26, 0)
	for i in 900: var q := W.walk(c, Vector2(T.f.x, T.f.z) * .1, .5); c = q; if T.out_(c).x > 78: break
	ok(T.out_(c).x > 78, "you can walk through every gap (to %d)" % int(T.out_(c).x)); ok(W.push(Vector2(T.at(31, 5).x, T.at(31, 5).z), .4).distance_to(Vector2(T.at(31, 5).x, T.at(31, 5).z)) > .1, "and not through the furniture")
	p.global_position = T.at(25, 0); var a0 := T.away; await wait(16.0); ok(T.away > a0, "people get away (%d)" % T.away_()); ok(p.control, "you can move"); var hurt := 0
	for i in T.DOORS.size():
		for u in T.foes(): u.take(1e9, p)
		main.fight_hold = 0; var kind: String = T.doors[i].kind; var s0 := Game.souls; ok(await press(T.at(T.DOORS[i][0], 7.4), "Break the door in"), "door %d: %s" % [i, kind]); p.hp = 50.0; await wait(2.2 if kind != "supper" else 11.0)
		match kind:
			"bows": ok(T.doors[i].crew.is_empty() and T.foes().size() >= 3, "   the crossbows come down")
			"wait", "lamp": ok(T.foes().size() >= 3, "   %s: they come out" % kind)
			"stairs": ok(Field.units.filter(func(u): return u.def.get("civ", false) and u.flee > 0).size() >= 4, "   they were under the stairs")
			"late": ok(Field.corpses.size() >= 3, "   somebody got here first")
			"cellar": ok(Game.souls > s0 + 200, "   the cellar")
			"supper": ok(p.hp > Game.max_hp() * .9, "   soup")
	for u in T.foes(): u.take(1e9, p)
	p.global_position = T.at(40, 0); await wait(2.0); ok([0, 1, 2].all(func(i): return Game.has("st_wall%d" % i)) and W.push(Vector2(T.at(31, 5).x, T.at(31, 5).z), .4).distance_to(Vector2(T.at(31, 5).x, T.at(31, 5).z)) < .05, "the barricades come down behind them")
	if cutting:
		ok(await press(T.at(39.0, -7.6), "Cut the ropes"), "the ropes"); await wait(2.5); ok(not T.uncut(), "cut"); var low: float = (T.spans[1].m as Node3D).to_global(Vector3(0, 0, 9.4)).y - T.g.y; ok(absf(low) < .9, "it hangs to the ground (%.1f)" % low); var a1 := T.away; await wait(14.0); ok(is_equal_approx(a1, T.away), "and nobody else crosses")
	Game.put("camp_street1"); Game.put("camp_street2"); p.global_position = T.at(76, 0); await wait(5.0); ok(int(Game.flags.get("streets_done", 0)) == 1 + int(cutting), "it ends: %s, %d away" % [Game.flags.get("streets_done", "-"), T.away_()]); ok(("ch21" in Game.bag) != cutting, "what you get for it")
	p.global_position = T.at(260, 0); await wait(1.0); p.global_position = T.at(20, 0); await wait(1.2); ok(not T.on, "and it is not there a second time"); Game.flags.erase("streets_done"); Game.flags.erase("camp_street1"); Game.flags["cut1"] = 1; await wait(1.2); ok(T.on and not T.uncut(), "an unfinished one comes back the way you left it"); p.global_position = T.at(-150, 0); await wait(1.0); ok(not T.on and T.bits.is_empty(), "and packs up behind you")
	print("RESULT failures: ", bad); get_tree().quit()
