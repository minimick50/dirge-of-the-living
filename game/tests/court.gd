extends Node
# two kinds of justice: the inquest at Sawyer's End, with each of the three guilty and the right and the wrong one accused, and every petition answered both ways
var main: Node; var bad := 0; var p: Player; var C: Court; var W: World
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t).timeout
func do(at: Vector3, words: String) -> bool:
	p.global_position = at; await wait(.15); var t: Dictionary = main.nearest_thing(p.global_position); var s: String = "" if t.is_empty() else (t.text.call() if t.text is Callable else t.text)
	if not s.begins_with(words): ok(false, "found '%s', wanted '%s'" % [s, words]); return false
	t.call.call(); await wait(.3); return true
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); p = Game.player; C = main.court; W = main.world; Game.level = 23; Game.step = 9; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; p.invuln = 1e9; Game.souls = 9000
	for k in ["w1", "w2", "w3", "w4", "w6", "wd_told", "hh_told"]: Game.put(k); W.remove(k)
	for c in main.camps: Game.put("camp_" + c)
	for i in 7: Game.put("hang%d" % i)
	Game.roster.append({"kind": "zombie", "src": "woman", "name": "Tilda Marsh", "epi": "", "lv": 0, "kills": 0, "id": 500})
	for liar in 3:
		for right in [true, false]:
			for k in ["case_done", "clue0", "clue1", "clue2", "clue3", "clue4", "sh_sawyer"]: Game.flags.erase(k)
			Game.flags["liar"] = liar; Game.bag.erase("st14"); main.things = main.things.filter(func(t): return not (t.text is String and ((t.text as String).begins_with("Look at") or (t.text as String).begins_with("Ask")))); Game.put("sh_sawyer"); C._yard(); await wait(.3); var S: Shore = main.shore; if liar == 0 and right: ok(C.bits.size() == 9, "three of them round a fire, and five things to look at (%d)" % C.bits.size())
			var said := []
			for q in [[-8, 8], [8, -16], [1, -4], [3, 12], [-11, -12]]:
				if await do(S.spot("sawyer", q[0], q[1]), "Look at"): ok(main.menu.page == "letter", "      read") if main.menu.page != "letter" else null; main.menu.close(); await wait(.1)
			ok(C.clues() == 5, "everything looked at"); for q in [[2.6, 17.6], [5.4, 19.4], [8.4, 17.4]]: await do(S.spot("sawyer", q[0], q[1]), "Ask")
			main.auto["end"] = str(liar if right else (liar + 1) % 3); await do(S.spot("sawyer", 5.4, 14.2), "Say which"); await wait(5.0); ok(int(Game.flags.get("case_done", 0)) == (1 if right else 2) and ("st14" in Game.bag) == right and not C.busy and not get_tree().paused and C.bits.is_empty(), "%s did it, and you said %s" % [Data.WITNESS[liar][0], Data.WITNESS[liar if right else (liar + 1) % 3][0]])
	for e in 2:
		for k in ["pleas", "just", "court_at", "court_done"]: Game.flags.erase(k)
		Game.put("sh_kings"); main.auto["end"] = str(e); var n := 0; var S: Shore = main.shore
		while C.heard() < Data.PLEAS.size() and n < 8:
			Game.flags["court_at"] = -1.0; if not await do(S.spot("kings", -3.4, -8.2), "Hear"): break
			await wait(1.6); n += 1
		ok(C.heard() == 12 and n == 4 and Game.has("court_done") and not get_tree().paused, "twelve petitions, in %d sittings: %d" % [n, C.mercy()]); ok(("ch29" if e == 0 else "ch30") in Game.bag, "and she has given you something")
	print("RESULT failures: ", bad); get_tree().quit()
