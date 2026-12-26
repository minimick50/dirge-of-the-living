extends Node
# the newer things that happen on roads: the star, the pedlar, the early graves, the practice, and the one who gives up. And the weather: every land gets all four, never the same twice running
var main: Node; var bad := 0; var p: Player; var L: Life
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func meet(k: String) -> bool:
	for u in Field.units.duplicate(): u.remove()
	for c in Field.corpses.duplicate(): c.remove()
	L.ev = {}; main.fight_hold = 0; p.global_position = main.world.ground(main.where("harrow") + Vector3(20, 0, 70)); await wait(.2)
	for i in 8: if L.ev.is_empty(): L._event_new(k)
	return L.ev.get("k", "") == k
func press(starts: String) -> bool:
	await wait(.2)
	for t in L.ev.get("asks", []): if (str(t.text) as String).begins_with(starts): p.global_position = main.world.ground(t.pos); await wait(.3); var ok_: bool = t.on.call(); t.call.call(); return ok_
	return false
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); p = Game.player; L = main.life; L.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; p.invuln = 1e9; Game.level = 14; Game.step = 6; for k in ["w1", "a_har", "realm0_0", "realm1_0", "realm0_1", "realm1_1"]: Game.put(k)
	for c in main.camps: Game.put("camp_" + c)
	ok(await meet("star"), "a star falls"); var s := Game.souls; ok(await press("Take what fell"), "   take it"); await wait(.3); ok(Game.souls > s and L.ev.is_empty(), "   and that is that")
	ok(await meet("pedlar"), "a pedlar"); Game.souls = 5000; var n := Game.bag.size(); main.auto["end"] = "0"; ok(await press("See what he has"), "   see what he has"); await wait(1.0); ok(Game.souls < 5000 and Game.bag.size() == n + 1 and not get_tree().paused, "   bought something (%d souls)" % (5000 - Game.souls)); main.auto["end"] = str(L.ev.stock.size()); s = Game.souls; await press("See what he has"); await wait(1.0); ok(Field.corpses.size() >= 6 and Game.souls < s, "   and %d bodies" % Field.corpses.size()); Game.souls = 1; await press("See what he has"); await wait(.5); ok(Game.souls == 1, "   he does not give credit")
	ok(await meet("digging"), "early graves"); await wait(1.0); ok(Field.corpses.size() == 3 and L._alive() == 2, "   %d in them, %d digging" % [Field.corpses.size(), L._alive()]); for u in L.ev.live.duplicate(): u.take(1e9, p)
	await wait(.5); ok(L.ev.is_empty(), "   over")
	ok(await meet("bout"), "practice"); p.global_position = L.ev.at + Vector3(24, 0, 0); await wait(5.0); ok(L.ev.live.all(func(u): return u.hp >= u.mhp), "   nobody gets hurt practising"); for u in L.ev.live.duplicate(): u.take(1e9, p)
	await wait(.5); ok(L.ev.is_empty(), "   until you join in")
	ok(await meet("deserter"), "one who has had enough"); ok(await press("Let him go"), "   let him go"); await wait(11.0); ok(L.ev.is_empty() and int(Game.flags.get("deserters", 0)) == 1, "   he goes"); Game.roster.clear(); ok(await meet("deserter"), "another"); ok(await press("Take him"), "   take him"); await wait(.5); ok(Game.roster.size() == 1 and L.ev.is_empty(), "   he comes with you")
	var A: Atmos = main.atmos
	for r in 6:
		Game.flags["sky%d" % r] = 0.0; var seen := {}; var twice := 0; var was := -1
		for k in 40: Game.time = k * Atmos.SPELL + 100.0; var m := A.mood(r); seen[m[1]] = 1; twice += int(m[1] == was and k > 1); was = m[1]
		ok(seen.size() == 4 and twice <= 3, "land %d: %d kinds of weather, the same twice running %d times in 40" % [r, seen.size(), twice])
	for r in 6: Game.flags.erase("sky%d" % r)
	Game.time = 5000; ok(range(6).all(func(r): return A.mood(r)[1] == 0), "the first thing you see is its own face"); A.force = 2; p.global_position = main.world.ground(main.where("dunmere")); main.atmos.update(p.global_position, .1, true); main.atmos.update(p.global_position, .1, true); await wait(1.0); ok(A.wet > .5 and main.wild.sets["rain"].emitting, "rain, and wet ground (%.1f)" % A.wet); A.force = 1; for i in 60: main.atmos.update(p.global_position, 1.0)
	ok(A.wet < .1, "and it dries (%.2f)" % A.wet); print("RESULT failures: ", bad); get_tree().quit()
