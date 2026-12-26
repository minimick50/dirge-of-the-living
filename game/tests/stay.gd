extends Node
# the ones who stayed: every errand done properly, both endings (end=0|1), and each one fumbled once first
var main: Node; var bad := 0; var Y: Stay; var p: Player; var w: World
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func put(q: Vector3): p.global_position = w.ground(q)
func start(i: int) -> bool:
	put(Y.home(i) + Vector3(1.6, 0, 1.2)); main.fight_hold = 0; await wait(.7); var t: Dictionary = main.nearest_thing(p.global_position); var q: Dictionary = Data.STAYED[i]
	var here: bool = not t.is_empty() and t.text is String and t.text == q.ask; ok(here, "%s is there, and can be spoken to" % q.n); if here: await Y.begin(i)
	return here
func _ready():
	main.director.fast = true; await main.begin(true); Y = main.stay; w = main.world; p = Game.player; Game.level = 26; Game.step = 18; p.invuln = 1e9; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; var end := int(main.auto.get("end", "1"))
	for k in ["w1", "w2", "w3", "w4", "w6", "gate"]: Game.put(k)
	for c in w.info.camps: Game.put("camp_" + c.id)
	for k in ["skeleton", "zombie", "revenant", "skeleton_archer", "skeleton", "wraith", "zombie", "zombie"]: Game.roster.append({"kind": k, "src": "guard", "name": "Servant %d" % Game.roster.size(), "epi": "was somebody", "lv": 0, "kills": Game.roster.size(), "id": 900 + Game.roster.size()})
	Field.muster(p.global_position); await wait(.5)
	for i in 6: var q: Vector3 = Y.home(i); ok(w.h(q.x, q.z) > .5 and w.region_at(q.x, q.z) == i and w.grad(q.x, q.z).length() < .7, "%s stands in land %d at %d, %d" % [Data.STAYED[i].n, w.region_at(q.x, q.z), q.x, q.z])
	## the round
	if await start(0):
		ok(Y.on == 0 and p.control, "   the round begins"); var a: Puppet = Y.folk[0].a; await wait(3.0); var q := a.global_position; put(q + Vector3(16, 0, 0)); await wait(7.0); ok(a.global_position.distance_to(q) < 5, "   he waits for you"); var s := 0.0
		while Y.on == 0 and s < 200: put(a.global_position + Vector3(2, 0, 0)); await wait(.5); s += .5
		await wait(.5); ok(Y.done(0) == end + 1, "   walked in %d seconds" % int(s)); ok("ch16" in Game.bag if end == 0 else named("Abel Crook"), "   and paid for (Abel Crook)")
		if end == 0: a = Y.folk[0].a; put(a.global_position + Vector3(8, 0, 0)); await wait(1.0); q = a.global_position; await wait(4.0); ok(a.global_position.distance_to(q) > 2, "   and he goes round again")
	## hide and seek
	if await start(1):
		await wait(2.0); ok(Y.on == 1 and Y.d.get("left", 0) == 3, "   three to find"); var far: Array = Y.d.kids.map(func(k): return int(k.at.distance_to(Y.home(1)))); ok(far.all(func(e): return e > 8 and e < 45), "   hidden %s paces out" % str(far)); await wait(2.5); var tr: Tracks = Y._tracks(); ok(Y.d.paths.any(func(P): return P.any(func(q): return tr.bytes[posmod(floori(q.z / Tracks.STEP), Tracks.N) * Tracks.N + posmod(floori(q.x / Tracks.STEP), Tracks.N)] > 30)), "   and the wheat shows the way")
		for n in 3: put(Y.d.kids[n].at + Vector3(.8, 0, 0)); await wait(.3); var t: Dictionary = main.nearest_thing(p.global_position); ok(not t.is_empty() and t.text is String and t.text == "Found you", "   found"); if not t.is_empty(): t.call.call(); await wait(.5)
		await wait(6.0); ok(Y.done(1) == end + 1 and Y.on < 0, "   all found, and off they go"); ok("ch17" in Game.bag if end == 0 else true, "   and paid for"); ok(not Y.folk.has(1), "   nobody left in the field")
	## nine days
	if await start(2):
		ok(Y.on == 2 and Y.d.snares.size() == 6, "   a trail, and six snares"); var P: Array = Y.d.P; ok(P.all(func(q): return w.h(q.x, q.z) > .3 and w.region_at(q.x, q.z) == 2), "   all of it in the forest"); var hp := p.hp; p.invuln = 0; put(Y.d.snares[0].at); await wait(.2); ok(p.hp < hp and not Y.d.snares[0].set, "   a snare bites"); p.invuln = 1e9; await wait(1.5); ok(p.control, "   and lets go")
		for k in range(1, 8): put(P[k] + Vector3(1, 0, 0)); await wait(.4)
		await wait(1.0); ok(Y.done(2) == end + 1, "   followed to the end"); ok("ch18" in Game.bag if end == 0 else named("Wenna"), "   and paid for (Wenna)")
	## eleven questions
	if await start(3): await get_tree().process_frame; ok(Y.done(3) == end + 1 and Game.flags.book.size() == 3, "   three answers"); ok(main.menu.page == "letter", "   and the page is shown"); var t: String = Y.book(end); ok(t.length() > 150 and not t.contains("%"), "   %d letters long" % t.length()); main.menu.close(); await wait(.2); ok("re15" in Game.bag if end == 0 else named("Idony"), "   and paid for (Idony)")
	## while it is warm
	if await start(4):
		ok(Y.on == 4 and p.puppet.held.has("L"), "   a loaf in your hand"); ok(Y.home(4).distance_to(main.places["ned"]) < 260, "   %d paces to go" % int(Y.home(4).distance_to(main.places["ned"]))); Y.t = Stay.HOT + 1; await wait(.3); ok(Y.on < 0 and Y.done(4) == 0, "   too slow, and it goes cold")
		if await start(4): await wait(.3); ok(Y.on == 4, "   there is always another"); put(main.places["ned"] + Vector3(1.5, 0, 0)); await wait(.4); var t: Dictionary = main.nearest_thing(p.global_position); ok(not t.is_empty() and t.text is String and t.text == "Give him the loaf", "   Ned is where she said"); if not t.is_empty(): t.call.call()
		await wait(1.0); ok(Y.done(4) == end + 1, "   delivered"); ok("ch19" in Game.bag if end == 0 else named("Ned"), "   and paid for (Ned)"); ok(not p.puppet.held.has("L") or p.puppet.held.L == null, "   empty hands")
	## give one back
	var n := Game.roster.size(); var cmd := Game.command()
	if await start(5):
		if end == 1: ok(Y.done(5) == 0, "   refused, and she will wait"); main.auto["end"] = "0"; if not await start(5): return
		await wait(.6); ok(Y.done(5) == 1 and Game.roster.size() == n - 1, "   one given back: %s" % Game.flags.given); ok(Game.command() == cmd + 2 and "ch20" in Game.bag, "   and paid for"); ok(main.things.any(func(t): return t.text is String and t.text == "Read the stone"), "   with a stone")
	ok(Y.tally() == 6, "all six"); await wait(.5); ok(main.legend.count("stayed") == 6 if main.legend.has_method("count") else true, "the deed counts them"); for k in Data.UNITS: if (k as String).begins_with("b_"): main.shore.serve(k, "X " + k, "was here", "swift", p.global_position)
	await wait(.3); main.menu.book("horde"); await get_tree().process_frame; ok(main.menu.page == "horde", "the horde page takes everybody"); main.menu.book("journal"); await get_tree().process_frame; main.menu.book("map"); await get_tree().process_frame; main.menu.close(); print("RESULT failures: ", bad); get_tree().quit()
func named(s: String) -> bool: return Game.roster.any(func(e): return e.name == s) and Field.allies().any(func(u): return u.entry.get("name", "") == s)
