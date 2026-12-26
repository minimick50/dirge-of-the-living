extends Node
# test=stood : the market on the day that you came. Everybody has something to do, it is all knocked over once the place has fallen, and it is gone when they come back
var main: Node; var bad := 0
func ok(c: bool, t: String) -> void: print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float) -> void: await get_tree().create_timer(t, false).timeout
func _ready():
	main.director.fast = true; await main.begin(true); var V: Village = main.village; var w: World = main.world; var p: Player = Game.player; p.invuln = 1e9; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; Game.level = 20; Game.step = 6
	for k in ["w1", "w2", "w3", "w4", "w6", "gate", "a_har", "a_dawn", "a_pine", "a_frost"]: Game.put(k)
	for v: int in Census.STOOD:
		var t: String = V.P(v).at; ok(V.was.has(v) and not V.was[v].over, "%s has its tables out" % t); var c: Vector3 = V.mid(v); p.global_position = w.ground(c + Vector3(0, 0, 62)); p.control = false; await wait(2.5)
		var L: Array = main.life.towns.get(t, {"live": []}).live; ok(L.size() >= Census.ABOUT[v].size(), "   %d people about" % L.size()); var at := 0; var held := 0; var far := 0
		for i in L.size(): var s: Dictionary = V.seat(t, i); if not s.is_empty(): at += 1; far += int(Vector2(L[i].global_position.x - s.p.x, L[i].global_position.z - s.p.z).length() > .6); held += int(L[i].puppet.current == s.clip)
		ok(at == Census.ABOUT[v].size() and far == 0, "   %d of them where they belong, %d not" % [at, far]); ok(held >= at - 1, "   and %d busy with it" % held)
		var off := 0.0; for i in L.size(): var s: Dictionary = V.seat(t, i); if not s.is_empty(): off = maxf(off, Vector2(L[i].global_position.x - s.p.x, L[i].global_position.z - s.p.z).length())
		ok(off < .06, "   nobody has slid off the bench (%.2f)" % off); var P0: Array = L.map(func(u): return u.global_position); for u in L: u.awake = true; u.flee = 4.0
		await wait(2.5); var stuck := 0; for i in L.size(): stuck += int(is_instance_valid(L[i]) and L[i].global_position.distance_to(P0[i]) < 1.5)
		ok(stuck == 0, "   and when it starts they get up and run (%d did not)" % stuck)
		for q in V.was[v].S: var T: Transform3D = V.was[v].S[q][0]; if absf(T.origin.y - w.h(T.origin.x, T.origin.z)) > .06: ok(false, "   %s stands on the ground" % q)
		for k in Life.TOWNS[t][1]: Game.put("camp_" + k)
		p.global_position = w.ground(c + Vector3(0, 0, 40)) + Vector3(230, 0, 0); p.global_position = w.ground(p.global_position); await wait(2.5); ok(V.was[v].over, "   it has fallen, and lies as they left it"); ok(V.seat(t, 0).is_empty(), "   nobody sits down at that")
		Game.put("fallen%d" % V.P(v).land); Game.flags["vl_%d" % v] = 1; V.place(); ok(not V.was.has(v) and V.set_.has(v), "   they have come back, and put it straight")
	await wait(.3); var left := main.get_children().filter(func(m): return m is MeshInstance3D and m.has_meta("vil") and int(m.get_meta("vil")) == -2).size(); ok(left == 0, "nothing left lying about (%d)" % left)
	print("RESULT failures: %d" % bad); get_tree().quit()
