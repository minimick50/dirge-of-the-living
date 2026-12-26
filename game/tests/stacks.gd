extends Node
# the library after hours. end=0|1 : hearing, seeing, the shelves, the clock, being put out, and both ways of leaving with it
var main: Node; var bad := 0; var K: Stacks; var p: Player
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func still(): for f in K.folk: f.path.clear(); f.st = ""; f.t = 1e9; f.aw = 0.0
func far(): for i in K.folk.size(): K.folk[i].a.global_position = K.at(-10 + i * 6, 0, 20.5); K.folk[i].a.rotation.y = 0.0
func _ready():
	main.director.fast = true; await main.begin(true); K = main.stacks; p = Game.player; var end := int(main.auto.get("end", "0")); Game.level = 18; Game.step = 9; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; Game.points = 0
	for c in main.camps: Game.put("camp_" + c)
	for i in 6: Game.roster.append({"kind": "skeleton", "src": "guard", "name": "N%d" % i, "epi": "", "lv": 0, "kills": 0, "id": 500 + i})
	var d: Vector3 = main.places["stacks"]; p.global_position = main.world.ground(d + Vector3(.8, 0, .8)); Field.muster(p.global_position); await wait(.4); ok(main.nearest_thing(p.global_position).is_empty() or not "library" in str(main.nearest_thing(p.global_position).text), "shut until Frostspire is open"); for k in ["w1", "w2", "w3"]: Game.put(k)
	Game.step = 12; await wait(.4); var n: Dictionary = main.nearest_thing(p.global_position); ok(not n.is_empty() and n.text is Callable and "library" in n.text.call(), "and then the steps down: %s" % (n.text.call() if not n.is_empty() and n.text is Callable else "?")); main.fight_hold = 0; await main.deep.enter("stacks"); await wait(.6)
	ok(main.deep.on and K.on and K.folk.size() == 4 and K.vols.size() == 3, "inside: %d of them" % K.folk.size()); ok(Field.allies().is_empty(), "your dead are outside"); ok(K.rows.map(func(r): return r.gap) == [3, -1, 1, -1, 2], "two rows shut")
	for v in K.vols: ok(main.world.push(Vector2(v.p.x, v.p.z), .2).distance_to(Vector2(v.p.x, v.p.z)) < .3, "a volume you can get at, aisle %d" % K.aisle(v.p.z))
	# walls are walls
	still(); far(); K.tick = 5.0; p.global_position = K.at(0, 0, 10); p.bot = {"dir": Vector2(0, -1)}; p.yaw = 0; await wait(2.5); p.bot = {}; ok(K.aisle(p.global_position.z) == 1, "shelves are solid (%.1f)" % p.global_position.z)
	# hearing
	still(); K.said = 0; p.global_position = K.at(-9, 0, 10); K.folk[0].a.global_position = K.at(-3, 0, 10); K.folk[0].a.rotation.y = PI / 2; p.bot = {"dir": Vector2(-.1, 0)}; await wait(.3); p.bot = {}; p.global_position = K.at(-9, 0, 10); K.noise(p.global_position, 1.7); ok(K.folk[0].st == "", "a footstep carries less than two paces"); K.noise(p.global_position, 10.0); ok(K.folk[0].st == "hark", "running carries ten")
	still(); far(); p.global_position = K.at(9, 0, 9.4); K.ringing = 5.0; K.noise(p.global_position, 17.0); ok(K.folk.all(func(f): return f.st == ""), "the clock covers it"); K.ringing = 0.0
	# the shelves
	var r: Dictionary = K.rows[1]; still(); far(); await K.turn(r); ok(r.gap == 0 and not r.busy, "the wheel opens the second row at the end (%d)" % r.gap); p.global_position = K.at(K.gapx(1), 0, 9.6); p.bot = {"dir": Vector2(0, -1)}; still(); await wait(2.6); p.bot = {}; ok(K.aisle(p.global_position.z) == 2, "and you can walk through (%.1f)" % p.global_position.z)
	still(); far(); var g0: int = K.rows[2].gap; await K.turn(K.rows[2]); ok(K.rows[2].gap != g0, "and moves the third along, %d to %d" % [g0, K.rows[2].gap]); K.folk[0].a.global_position = K.at(K.gapx(2), 0, 1.0); g0 = K.rows[2].gap; await K.turn(K.rows[2]); ok(K.rows[2].gap == g0, "not with somebody in it")
	# seeing
	still(); far(); p.global_position = K.at(4, 0, 4); K.folk[1].a.global_position = K.at(0, 0, 4); K.folk[1].a.rotation.y = -PI / 2; await wait(1.6); ok(not K.busy and K.folk[1].aw < .1, "he does not see behind him"); K.folk[1].a.rotation.y = PI / 2; await wait(.35); ok(K.folk[1].aw > .1, "he does see in front"); p.global_position = K.at(4, 0, 6.0 - .02); K.folk[1].a.global_position = K.at(0, 0, 4); K.folk[1].aw = 0.0; await wait(1.5); ok(K.folk[1].aw < .1 and K.dark, "   but not somebody standing still against the shelves"); p.global_position = K.at(4, 0, 4); await wait(.4); K.folk[1].a.rotation.y = -PI / 2; await wait(2.0); ok(K.folk[1].aw < .05, "   and forgets")
	far(); K.folk[1].a.global_position = K.at(4, 0, -2.0); K.folk[1].a.rotation.y = 0.0; p.global_position = K.at(5.2 * (1 if K.rows[2].gap != 3 else -1), 0, 4); await wait(1.4); ok(K.folk[1].aw < .1, "nobody sees through a shelf")
	# put out
	still(); far(); K.take(K.vols[0]); await wait(.2); still(); ok(K.found() == 1, "one volume"); K.folk[2].a.global_position = p.global_position + Vector3(2.5, 0, 0); K.folk[2].a.rotation.y = -PI / 2; await wait(1.5); ok(K.busy, "seen"); await wait(4.5); ok(not K.busy and p.control and p.global_position.distance_to(main.deep.start_at) < 1.5 and K.found() == 1 and p.hp > 0, "put out by the door, and nobody hurt"); ok(int(Game.flags.get("tries_stacks", 0)) == 1, "   counted once")
	Game.difficulty = 2; still(); K.folk[2].a.global_position = p.global_position + Vector3(2.5, 0, -1.5); K.folk[2].a.rotation.y = -PI / 2; p.global_position = K.at(2, 0, 10); K.folk[2].a.global_position = K.at(4.5, 0, 10); await wait(7.0); ok(K.found() == 0, "   and on the hardest setting, the volume goes back"); Game.difficulty = 1
	# her
	still(); far(); p.global_position = K.at(-4, 0, 4); K.quill.a.global_position = K.at(-2.6, 0, 4); await wait(1.5); ok(not K.busy, "stand still and she goes by"); still(); p.bot = {"dir": Vector2(.4, 0)}; await wait(.8); p.bot = {}; ok(K.busy, "move, and she has you"); await wait(7.0); ok(not K.busy and p.control, "   and out")
	# nothing thrown
	still(); far(); var e := p.ess; p.global_position = K.at(4, 0, 10); p.control = true; for q in [KEY_1, KEY_Q, KEY_T]: for dn in [true, false]: var ev := InputEventKey.new(); ev.physical_keycode = q; ev.keycode = q; ev.pressed = dn; Input.parse_input_event(ev); await wait(.12)
	ok(p.ess >= e and p.recall_cd <= 0, "nobody casts anything in here"); still(); far(); p.global_position = K.vols[1].p + Vector3(0, 0, .4); p.use_cd = 0; await wait(.3); for dn in [true, false]: var ev := InputEventKey.new(); ev.physical_keycode = KEY_E; ev.keycode = KEY_E; ev.pressed = dn; Input.parse_input_event(ev); await wait(.12)
	ok(K.vols[1].got, "E takes a volume down")
	# the end
	for v in K.vols: still(); far(); K.take(v)
	still(); far(); ok(K.found() == 3 and "Read" in main.deep.objective(), "all three: %s" % main.deep.objective()); p.global_position = K.at(0, 0, -15.6); await wait(.4); n = main.nearest_thing(p.global_position); ok(not n.is_empty() and str(n.text) == "Read it", "read it"); main.auto["end"] = str(end); var pts := Game.points; await K.read(); await wait(2.5); ok(int(Game.flags.get("stacks_done", 0)) == end + 1 and Game.points == pts + 2, "read")
	if end == 0:
		ok("re17" in Game.bag and not main.deep.on, "a ticket, and up into the snow"); await wait(1.0); ok(Field.allies().size() == 6, "your dead were waiting (%d)" % Field.allies().size()); var u: Unit = Field.allies()[0]; u.entry["kills"] = 40; var nm: String = u.entry.name; u.die(null); await wait(1.5); ok(Game.roster.size() == 5, "%s is lost" % nm)
		p.global_position = main.world.ground(d); await main.deep.enter("stacks"); await wait(.6); ok(K.on and K.over and K.folk.is_empty(), "nobody walks about when you have been let in"); K.read_name(); ok(Game.roster.size() == 6 and Game.roster[-1].name == nm, "she reads out %s, and there they are" % nm); var s := Game.souls; await main.deep.leave(); ok(Game.souls >= s, "out")
	else: ok(Game.roster.any(func(q): return q.get("bound", "") == "b_quill"), "Perpetua Quill is yours"); await main.deep.leave(); await wait(1.0); ok(Field.allies().any(func(q): return q.kind == "b_quill"), "and comes up with you")
	ok(main.world.under == -1 and not K.on, "the world is where it was"); print("RESULT failures: ", bad); get_tree().quit()
