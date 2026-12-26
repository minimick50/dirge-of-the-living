extends Node
# the Paupers' Field, as somewhere to live: part=beds|errands|guests|grounds|hall
var main: Node; var bad := 0; var p: Player; var T: Town
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t).timeout
func folk(n: int, k := "skeleton"): for i in n: Game.roster.append({"kind": k, "src": "guard", "name": "%s %d" % [k, i], "epi": "", "lv": 0, "kills": i, "id": Game.next_id}); Game.next_id += 1
func near(at: Vector3) -> String: p.global_position = main.world.ground(at); await wait(.2); var t: Dictionary = main.nearest_thing(p.global_position); return "" if t.is_empty() else (t.text.call() if t.text is Callable else t.text)
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); p = Game.player; T = main.town; Game.level = 24; Game.step = 16; Game.souls = 60000; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; p.invuln = 1e9; Game.roster.clear(); for c in main.camps: Game.put("camp_" + c)
	for k in ["w1", "w2", "w3", "w4", "w6"]: Game.put(k); main.world.remove(k)
	p.global_position = T.at(-40, -12); await wait(.3); await call("_" + str(main.auto.get("part", "beds"))); print("RESULT failures: ", bad); get_tree().quit()
func _beds():
	folk(10); Field.muster(p.global_position); await wait(.2); var c0 := T.cap(); ok(c0 == 8 and T.beds().is_empty(), "eight beds"); var e: Dictionary = Game.roster[9]; ok(T.tuck(e) and T.beds().size() == 1 and Game.roster.size() == 9 and not Field.allies().any(func(u): return u.entry == e), "one to bed"); ok(Game.used() == 9, "and off your hands")
	for i in 7: T.tuck(Game.roster[0])
	ok(T.beds().size() == 8 and not T.tuck(Game.roster[0]) and Game.roster.size() == 2, "and no more than there is room for"); await wait(.2); ok(T.beds_.size() >= 9, "names on them"); var k := int(T.beds()[0].get("seen", 0)); Game.time = T.dream + 1; await wait(.3); ok(int(T.beds()[0].seen) == k + 1, "they learn a little, lying still")
	Game.save_game(); Game.load_game(); await wait(.2); ok(T.beds().size() == 8 and T.beds()[0].name != "", "in the save"); var q: Dictionary = T.beds()[3]; ok(T.wake(q) and Game.roster.has(q) and Field.allies().any(func(u): return u.entry == q) and typeof(q.kills) == TYPE_INT, "up again"); Game.put("nb_pit", 2); Game.put("tw_rank", 1); ok(T.cap() == 22, "room for %d, in time" % T.cap())
	folk(40); while Game.used() <= Game.command(): folk(4)
	ok(not T.wake(T.beds()[0]), "not if you have too many already"); var b := {"kind": "drowned", "src": "peasant", "name": "B", "epi": "", "lv": 0, "kills": 0, "id": 9999, "bound": "x"}; Game.roster.append(b); ok(not T.tuck(b), "the ones who are yours by name do not sleep")
	main.menu.home_("beds"); await get_tree().process_frame; ok(main.menu.page == "home" and main.menu.root.find_children("*", "Button", true, false).size() > 20, "the page"); main.menu.close()
func _errands():
	folk(3, "zombie"); folk(2, "wraith"); folk(2, "bone_hound"); folk(4, "skeleton_archer"); folk(2, "revenant"); Game.put("nb_pit", 3); for e in Game.roster.duplicate(): T.tuck(e)
	ok(T.beds().size() == 13 and T.slots() == 1, "thirteen in bed, and one party at a time")
	for id in Parish.ERRANDS: var E: Dictionary = Parish.ERRANDS[id]; var w := T.pick(id); ok(T.can_go(id) and (w.size() > 0 or E.w == "fire") and w.size() <= T.most(id) and "%s" in E.good, "      %s: %d of them, %d%%" % [E.h, w.size(), int(T.odds(id, w) * 100)])
	ok(T.odds("hay", []) == 0.0 and T.odds("seed", [T.beds()[0]]) <= .1, "nobody, or the wrong one, is no good"); var who := T.pick("bells"); ok(T.send("bells", who) and T.beds().size() == 13 - who.size() and T.out().size() == 1, "off they go"); ok(not T.send("hay", T.pick("hay")), "one at a time"); ok(not T.can_go("bells"), "and not twice at once"); Game.save_game(); Game.load_game(); await wait(.1); ok(T.out().size() == 1, "in the save")
	var q: Dictionary = T.parties()[0]; q["ok"] = true; Game.time = float(q.end) + 1.0; await wait(1.3); ok(T.back().size() == 1 and q.has("told"), "they are back"); var s := Game.souls; var t := T.hear(q); ok(Game.souls > s and T.parties().is_empty() and T.beds().size() == 13 and Game.has("tw_e_bells") and T.has_("chimes") and not "%s" in t and "\n\n+" in t, "and they tell you about it"); ok(int(T.beds().back().get("seen", 0)) >= 9, "it was good for them")
	for id in Parish.ERRANDS:
		if Game.has("tw_e_" + id): continue
		var w := T.pick(id); if w.is_empty(): w = [T.beds()[0]]
		T.send(id, w); var z: Dictionary = T.parties()[0]; z["ok"] = false; Game.time = float(z.end) + 1; var poor := T.hear(z); T.send(id, T.pick(id) if not T.pick(id).is_empty() else [T.beds()[0]]); z = T.parties()[0]; z["ok"] = true; Game.time = float(z.end) + 1; var good := T.hear(z); ok(not "%s" in poor and not "%s" in good and poor != good and Game.has("tw_e_" + id), "      %s, badly and then well" % id)
	ok(T.done() == 18 and "re24" in Game.bag and int(Game.flags.get("tw_more", 0)) == 4 and T.has_("tooth") and T.beds().any(func(e): return e.name == "Aldous Pike"), "all eighteen, and what comes of them"); T.send("hay", T.pick("hay")); var z2: Dictionary = T.parties()[0]; z2["ok"] = true; Game.time = float(z2.end) + 1; ok(not "%s" in T.hear(z2), "and again"); Game.put("tw_rank", 4); ok(T.slots() == 3, "three at once, later")
	main.menu.home_("errands"); await get_tree().process_frame; ok(main.menu.page == "home", "the page"); main.menu.trip = "hay"; main.menu.party = T.pick("hay"); main.menu.home_("errands"); await get_tree().process_frame; main.menu._off(); ok(T.out().size() == 1 and main.menu.trip == "", "sent from the page"); main.menu.close()
func _guests():
	folk(4); Field.muster(p.global_position); Game.flags["tw_next"] = 0.0
	for r in 2:
		for k in Parish.VISIT: Game.flags.erase("tw_v_" + k)
		Game.flags["tw_pride"] = 0; main.auto["end"] = str(r); var seen := []
		for k in Parish.VISIT:
			Game.flags["tw_pride"] = 200; T.pr_t = 0.0; Game.flags["tw_next"] = 0.0; var t := 0.0; Game.roster = Game.roster.slice(0, 4)
			while T.guest.is_empty() and t < 8: await wait(.2); t += .2
			if T.guest.is_empty(): ok(false, "nobody came"); break
			var id: String = T.guest.id; seen.append(id); var said: String = await near(T.at(-41.5, -14.5)); var it: Dictionary = main.nearest_thing(p.global_position); if it.is_empty(): ok(false, "nobody to talk to"); break
			it.call.call(); t = 0.0; while T.busy and t < 9: await wait(.2); t += .2
			ok(Game.has("tw_v_" + id) and T.guest.is_empty() and not get_tree().paused and said.begins_with("Speak to"), "%s: %s" % [Parish.VISIT[id].n, Parish.VISIT[id].a[r][0]])
		ok(seen.size() == 16, "sixteen of them (%s)" % ("one way" if r == 0 else "the other"))
	await wait(1.5); ok(T.folk.size() >= 5, "%d people about" % T.folk.size()); ok(int(Game.flags.get("tw_soup", 0)) == 3 and T.boon("hp") >= 40, "and soup"); ok(Game.has("tw_cat") and is_instance_valid(T.cat) and is_instance_valid(T.bird), "a cat, and an Admiral"); var cs: String = await near(T.cat.global_position); ok(cs == "Stroke the cat", "it allows it"); T._purr()
	for q in T.folk: ok(main.world.h(q.p.global_position.x, q.p.global_position.z) > 1.0, "      %s stands somewhere dry" % q.p.kind) if main.world.h(q.p.global_position.x, q.p.global_position.z) <= 1.0 else null
	p.global_position = main.world.ground(main.where("dunmere")); await wait(1.6); ok(T.folk.is_empty() and T.cat == null, "nobody keeps it up when you have gone")
func _stuck() -> int:
	var n := 0; for q in [[-33.5, -7.6], [-41, -31.5], [-41.5, -14.5], [-30, -7.6], [-36, -7.6], [-33, -22], [-45, -8.5]]: var v := Vector2(T.at(q[0], q[1]).x, T.at(q[0], q[1]).z); n += int(main.world.push(v, .45).distance_to(v) > .3)
	return n
func _grounds():
	var free0 := _stuck()
	for k in Parish.GROUNDS: if int(Parish.GROUNDS[k].c) > 0: ok(T.buy(k) and not T.buy(k), "      %s" % Parish.GROUNDS[k].n)
	await wait(.3); ok(T.bits.size() > 40 and T.boon("minion") > .04 and main.world.marks.has("tw"), "%d things up" % T.bits.size()); 
	ok(_stuck() <= free0, "nothing in the way of the gate, the beds or the visitors"); for k in Data.WORKS: Game.put("nb_" + k, 3)
	for k in Data.LANDBOSS: Game.put("boss_" + k)
	for k in Data.CHAMPIONS: Game.put(k)
	Game.flags["tw_pride"] = 40; var pts := Game.points; T.pr_t = 0.0; await wait(1.5); ok(T.rank() == T.rank_of(T.pride()) and T.rank() >= 4 and Game.points > pts, "%s, with a pride of %d" % [Parish.RANKS[T.rank()][0], T.pride()]); ok(T.boon("cmd") == 3.0, "and it is worth something"); main.menu.home_("grounds"); await get_tree().process_frame; ok(main.menu.page == "home", "the page"); main.menu.close(); T.place(); ok(T.bits.size() > 40, "and there again when you load")
func _hall():
	var H: Trophies = main.trophies; Game.put("nb_hall", 1); main.town.place(); H.place(); folk(5); Field.muster(p.global_position); main.fight_hold = 0
	for full in [false, true]:
		if full:
			for k in Data.CHAMPIONS: Game.put(k)
			for k in Shore.ALL: Game.put("sh_" + k)
			for q in Data.CATCH: Game.put("ct_" + q[0])
			for i in 6: Game.put("six%d" % i); Game.put("raid%d" % i)
			for k in Data.LANDBOSS: Game.put("boss_" + k)
			for k in Parish.ERRANDS: Game.put("tw_e_" + k)
			Game.put("hart_done"); Game.put("tw_portrait"); Game.lts = ["d_hale", "d_elowen", "d_bram", "d_ysolde", "d_cassian", "d_tobias"]; Game.lt_on = []
		main.fight_hold = 0.0; await main.deep.enter("hall"); await wait(.8); ok(main.deep.on and H.on and Field.allies().size() == 5, "in  (%s)" % ("full" if full else "empty")); var n := 0
		for t in main.things.duplicate():
			if not (t.text is String and (t.text as String).begins_with("Look") and t.has("deep")): continue
			n += 1; var q: Vector3 = main.deep.near(t.pos); ok(q.distance_to(t.pos) < 2.4, "      a way to %s" % t.text) if q.distance_to(t.pos) >= 2.4 else null; t.call.call(); await get_tree().process_frame; ok(main.menu.page == "letter", "      %s" % t.text) if main.menu.page != "letter" else null; main.menu.close()
		ok(n == 12 if full else n <= 3, "%d things to look at" % n); p.global_position = main.deep.near(H.at(0, 0, -11.4)); await wait(.3); var s: Dictionary = main.nearest_thing(p.global_position); ok(not s.is_empty() and s.text == "Sit down", "a seat"); s.call.call(); await wait(2.0); ok(H.sat and H.cam != null and Game.flags.has("tw_rest"), "sat"); p.bot = {"up": true}; await wait(1.6); p.bot = {}; ok(not H.sat and p.visible and p.at_game == null, "up"); main.fight_hold = 0.0; await main.deep.leave(); await wait(.6); ok(not main.deep.on and not H.on and main.atmos.override.is_empty(), "and out")

func put(k: int, down: bool): var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e)
func hit(t: String) -> bool:
	await get_tree().create_timer(.3, true).timeout
	for b in main.menu.root.find_children("*", "Button", true, false):
		if not (b.is_visible_in_tree() and not b.disabled and (b.text as String).begins_with(t)): continue
		var at: Vector2 = get_tree().root.get_final_transform() * b.get_global_rect().get_center(); var m := InputEventMouseMotion.new(); m.position = at; m.global_position = at; Input.parse_input_event(m); await get_tree().create_timer(.1, true).timeout
		for d in [true, false]: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = d; e.position = at; e.global_position = at; Input.parse_input_event(e); await get_tree().create_timer(.1, true).timeout
		return true
	ok(false, "no button called %s" % t); return false
func _clicks():
	## the whole of it with nothing but the keys and the mouse
	folk(6, "zombie"); Field.muster(p.global_position); main.fight_hold = 0; await wait(.3); put(KEY_TAB, true); await wait(.1); put(KEY_TAB, false); await get_tree().create_timer(.3, true).timeout; ok(main.menu.page == "skills", "Tab opens the book"); await hit("Home"); ok(main.menu.page == "home", "Home"); await hit("Beds"); ok(main.menu.home == "beds", "Beds")
	for i in 4: await hit("To bed")
	ok(T.beds().size() == 4 and Game.roster.size() == 2, "four to bed"); await hit("Get up"); ok(T.beds().size() == 3, "one up again"); await hit("Errands"); await hit("Send somebody"); ok(main.menu.trip != "", "somebody is wanted: %s" % main.menu.trip); await hit("Off you go"); ok(T.out().size() == 1, "and gone"); await hit("The grounds"); await hit("Put it up"); ok(T.has_("arch"), "a gate"); await hit("The buildings"); await hit("Back"); ok(main.menu.page == "home", "back to where you were"); put(KEY_TAB, true); await get_tree().create_timer(.1, true).timeout; put(KEY_TAB, false); await get_tree().create_timer(.3, true).timeout; ok(main.menu.page == "" and not get_tree().paused, "Tab shuts it")
	Game.time = float(T.parties()[0].end) + 1; await wait(1.4); p.global_position = main.world.ground(T.at(-41, -31.5)); await wait(.4); put(KEY_E, true); await wait(.1); put(KEY_E, false); await get_tree().create_timer(.3, true).timeout; ok(main.menu.page == "home" and main.menu.home == "errands", "E, by the beds"); await hit("Hear about it"); ok(main.menu.page == "letter" and T.parties().is_empty(), "they tell you about it")
