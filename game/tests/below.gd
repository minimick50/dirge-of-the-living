extends Node
# the bottom of the lake: walk in, meet the sexton, find four people by the sound of their bells and bring them in by the hand, and tell her one thing or the other. end=0|1
var main: Node; var bad := 0; var p: Player; var B: Below; var W: World
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t).timeout
func do(at: Vector3, words: String) -> bool:
	p.global_position = main.deep.near(at); await wait(.2); var t: Dictionary = main.nearest_thing(p.global_position); var s: String = "" if t.is_empty() else (t.text.call() if t.text is Callable else t.text)
	if not s.begins_with(words): ok(false, "found '%s', wanted '%s'" % [s, words]); return false
	t.call.call(); await wait(.4); return true
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); p = Game.player; B = main.below; W = main.world; Game.level = 9; Game.step = 5; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; p.invuln = 1e9; var e := int(main.auto.get("end", "0")); main.auto["end"] = str(e)
	for c in main.camps: Game.put("camp_" + c)
	Game.put("sh_weir"); for i in 5: Game.roster.append({"kind": "skeleton", "src": "guard", "name": "N%d" % i, "epi": "", "lv": 0, "kills": 0, "id": Game.next_id}); Game.next_id += 1
	p.global_position = W.ground(main.shore.spot("weir", -2, 13)); Field.muster(p.global_position); await wait(.4); var t: Dictionary = main.nearest_thing(p.global_position); ok(not t.is_empty() and str(t.text.call()) == "Walk in", "the water's edge"); t.call.call(); await wait(3.0)
	ok(main.deep.on and B.on and B.fish.size() == 22 and B.lost.size() == 4, "down there"); ok(Field.allies().size() == 5, "your dead have come too")
	for l in Below.LOST + [[-2.6, -19.6], [0, 35]]: var q := B.at(l[0], 0, l[1]); ok(main.deep.near(q).distance_to(q) < 2.4 and main.deep.flow[main.deep.cell(main.deep.near(q))] < 9999, "      a way to %s" % [Vector2(l[0], l[1])])
	await do(B.at(-7.6, 0, 12), "Listen"); ok(await do(B.at(-2.6, 0, -19.6), "Speak"), "the sexton"); await wait(.5); ok(Game.has("bl_met") and main.deep.objective().begins_with("Find"), "four of them never came in")
	for i in 4:
		var l: Dictionary = B.lost[i]; if not await do(l.a.global_position, "Take"): continue
		var goal := B.at(0, 0, -17.5); var tt := 0.0
		while not l.in and tt < 60:
			var from := p.global_position; var next: Vector3 = main.deep.near(from); main.deep._flow(main.deep.cell(goal)); next = main.deep.spot(main.deep.cell(from)); var best: int = main.deep.flow[main.deep.cell(from)]; var c0: int = main.deep.cell(from)
			for d in [1, -1, main.deep.NC, -main.deep.NC]: var k: int = c0 + d; if k >= 0 and k < main.deep.flow.size() and main.deep.flow[k] < best: best = main.deep.flow[k]; next = main.deep.spot(k)
			var v := next - from; v.y = 0; if v.length() > .1: p.facing = atan2(v.x, v.z); p.global_position = W.walk(from, Vector2(v.x, v.z).normalized() * .14, .4)
			await get_tree().process_frame; tt += 1.0 / 30
		ok(l.in, "%d is in, after %.0f s" % [i, tt])
	var n := Game.roster.size(); await do(B.at(-2.6, 0, -19.6), "Tell her"); await wait(7.0); ok(int(Game.flags.get("bl_done", 0)) == e + 1 and not B.busy and not get_tree().paused, "she has her answer"); ok(("ch28" in Game.bag) if e == 0 else Game.roster.size() == n + 4 and Game.roster.filter(func(q): return str(q.get("bound", "")).begins_with("low")).size() == 4, "and it was worth it")
	await do(B.at(0, 0, 35), "Walk back"); await wait(3.0); ok(not main.deep.on and not B.on and p.global_position.distance_to(main.shore.spot("weir", -2, 13)) < 8.0, "out again"); t = main.nearest_thing(p.global_position); if not t.is_empty(): t.call.call(); await wait(3.0); ok(B.on and B.over, "and in again, afterwards"); main.deep.leave(true)
	print("RESULT failures: ", bad); get_tree().quit()
