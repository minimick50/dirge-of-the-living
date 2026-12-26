extends Node
# echoes, with vows, and all five of them in one night. part=a|b
var main: Node; var bad := 0; var p: Player; var D: Deep
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func up_to(f: Callable, t: float) -> bool:
	var a := 0.0
	while a < t:
		if f.call(): return true
		await wait(.1); a += .1
	return f.call()
func finish(b: Boss): b.active = true; b.phase = 2; b.reel = 0; b.brk = 0.0; b.invuln = 0; b.hp = 5.0; b.take(1e7, p, {"nb": true})
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); p = Game.player; D = main.deep; Game.level = 26; Game.step = 18; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; p.invuln = 1e9; Game.put("nb_hall", 1); for c in main.camps: Game.put("camp_" + c)
	for k in Data.LANDBOSS: Game.put("boss_" + k)
	for i in 6: Game.roster.append({"kind": "skeleton", "src": "guard", "name": "N%d" % i, "epi": "", "lv": 0, "kills": 0, "id": Game.next_id}); Game.next_id += 1
	Field.muster(p.global_position); await wait(.4); await call("_" + str(main.auto.get("part", "a"))); print("RESULT failures: ", bad); get_tree().quit()
func _a():
	main.menu.stair(); await get_tree().create_timer(.3).timeout; var B: Array = main.menu.root.find_children("*", "Button", true, false).map(func(b): return b.text); ok(B.any(func(t): return t.begins_with("Alone")) and B.any(func(t): return t.begins_with("All five")), "the page"); for v in Data.VOWS: main.menu._vow(v[0])
	ok((Game.flags.vows as Array).size() == 4, "four promises"); main.menu.close(); await wait(.2)
	for i in 5:
		main.fight_hold = 0.0; await D.enter("echo", i); await wait(1.2); ok(D.on and Field.allies().is_empty() and D.boss is Boss and D.boss.restless, "%s, by yourself" % D.boss.def.n); D._wake_boss(); await wait(2.6); ok(D.boss.phase == 1 and main.hall.b == D.boss and main.hall.mode != "" and D.boss.hp > D.boss.mhp * .8, "   at the second act (%s)" % main.hall.mode); p.invuln = 0; p.hp = Game.max_hp(); p.take(20.0, null, {"nb": true}); ok(Game.max_hp() - p.hp > 30.0 or p.shield > 0, "   it hurts twice as much"); p.invuln = 1e9
		var s := Game.souls; finish(D.boss); ok(await up_to(func(): return Game.souls > s, 6.0), "   and it pays"); await wait(.6); ok(main.hall.b == null and Deep.kept() == (i + 1) * 4, "   %d kept" % Deep.kept()); await D.leave(); await wait(.6); ok(not D.on and main.atmos.override.is_empty() and Field.allies().size() == 6, "   and home")
	ok("re23" in Game.bag, "Your Word")
func _b():
	main.fight_hold = 0.0; await D.enter("echo", 0, 5); await wait(1.0); ok(D.night == 0 and Field.allies().size() == 6, "a long night begins"); D._wake_boss()
	for i in 5:
		ok(D.boss != null and D.boss.kind == Data.LANDBOSS[i], "%d: %s" % [i + 1, D.boss.def.n]); if D.boss.phase == 0: D.boss.hp = D.boss.mhp * .67; await wait(2.5)
		var id: int = D.boss.get_instance_id(); finish(D.boss)
		if i < 4: ok(await up_to(func(): return is_instance_valid(D.boss) and D.boss.get_instance_id() != id and D.boss.active, 9.0) and not D.gone_down, "   and then the next")
	ok(await up_to(func(): return "ch31" in Game.bag, 6.0) and int(Game.flags.get("night_best", 0)) > 0, "a very long night: %d s" % int(Game.flags.get("night_best", 0))); await wait(.5); await D.leave(); await wait(.6); ok(not D.on and D.night == -1 or not D.on, "and up again")
	# giving up half way, and falling half way
	main.fight_hold = 0.0; await D.enter("echo", 0, 5); await wait(1.0); D._wake_boss(); await wait(.3); finish(D.boss); await wait(.6); await D.leave(true); p.global_position = main.world.ground(D.door); await wait(6.0); ok(not D.on and Field.foes_of(0).filter(func(u): return u is Boss).is_empty(), "nobody follows you out")
