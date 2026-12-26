extends Node
# the dead at work: nobody there until the land is yours, everybody standing on the ground and out of the walls, the savings, raids clear them away, and they go when you do
var main: Node; var bad := 0; var Q: Quiet
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func _ready():
	main.director.fast = true; await main.begin(true); Q = main.quiet; var w: World = main.world; var p: Player = Game.player; Game.level = 20; Game.step = 18; p.invuln = 1e9; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9
	for k in ["w1", "w2", "w3", "w4", "w6", "gate"]: Game.put(k)
	for c in main.camps: Game.put("camp_" + c)
	for t: String in Data.QUIET:
		var c: Vector3 = main.where(t); p.global_position = w.ground(c + Vector3(3, 0, 14)); await wait(1.6); ok(not Q.out.has(t), "%s is not yours, and nobody is sweeping it" % t)
		var r := int(Data.QUIET[t].land); Game.put("fallen%d" % r); main.taint(c, 70, 1000); await wait(1.6); ok(Q.out.has(t) and Q.out[t].who.size() == Data.QUIET[t].who.size(), "   now it is: %d at work" % (Q.out[t].who.size() if Q.out.has(t) else 0)); if not Q.out.has(t): continue
		await wait(3.0); var wall := 0; var deep_ := 0
		for a in Q.out[t].who: var g: Vector3 = a.p.global_position; wall += int(w.push(Vector2(g.x, g.z), .3).distance_to(Vector2(g.x, g.z)) > .05); deep_ += int(absf(g.y - w.h(g.x, g.z)) > .1 or g.y < .3)
		ok(wall == 0 and deep_ == 0, "   nobody in a wall (%d) or the ground (%d)" % [wall, deep_]); var before: Array = Q.out[t].who.filter(func(a): return a.r > 1.0).map(func(a): return a.p.global_position); await wait(2.0); var after_: Array = Q.out[t].who.filter(func(a): return a.r > 1.0).map(func(a): return a.p.global_position); var moved := 0; for i in before.size(): moved += int((before[i] as Vector3).distance_to(after_[i]) > .4)
		ok(moved == before.size(), "   %d of %d walking about" % [moved, before.size()]); var P: Vector3 = main.places["pot_" + t]; p.global_position = w.ground(P + Vector3(.8, 0, 0)); await wait(.3); var n: Dictionary = main.nearest_thing(p.global_position); ok(not n.is_empty() and n.text is Callable and (n.text.call() as String).begins_with("Take what"), "   something saved for you: %d" % Q.saved(t)); var s := Game.souls; if not n.is_empty(): n.call.call()
		ok(Game.souls > s + 50 and Q.saved(t) < 5 and not Q.out[t].pot.visible, "   taken"); Game.flags["qt_" + t] = Game.time - 200.0; await wait(1.2); ok(Q.saved(t) > 50 and Q.out[t].pot.visible, "   and they start again")
	p.global_position = w.ground(main.where("harrow") + Vector3(0, 0, 10)); main.fight_hold = 0; await wait(1.5); ok(Q.out.has("harrow"), "harrow is at it"); await main.raid.begin(1); await wait(1.5); ok(not Q.out.has("harrow"), "a raid: the living are back, and the dead are not"); main.raid.over(false); main.fight_hold = 0; await wait(1.0)
	p.global_position = w.ground(main.where("start")); await wait(1.6); ok(not Q.out.has("harrow") and not Q.out.has("plaza"), "gone when you are gone"); print("RESULT failures: ", bad); get_tree().quit()
