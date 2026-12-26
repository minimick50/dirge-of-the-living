extends Node
# test=pages : every page of every menu, near the end of the game, at each size of letters: nothing outside its frame, nothing on top of anything; and turning them with a gamepad
var main: Node; var bad := 0; var M: Menu
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(n: int): for i in n: await get_tree().process_frame
func pad(b: int): for d in [true, false]: var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = d; e.pressure = float(d); Input.parse_input_event(e); await wait(2)
func inside(c: Control) -> bool:
	## in a list that scrolls, being further down is not being outside
	var n: Node = c.get_parent()
	while n != null and n != M.root:
		if n is ScrollContainer: return true
		n = n.get_parent()
	return false
func look(nm: String) -> void:
	var fr: Control = null; var all: Array = M.root.find_children("*", "PanelContainer", true, false); var big := 0.0
	for p in all: if p.size.x * p.size.y > big: big = p.size.x * p.size.y; fr = p
	var W := Rect2(Vector2.ZERO, M.root.size); var F := fr.get_global_rect(); var out := []; var B := []
	if not W.grow(1).encloses(F): out.append("the page itself, %s" % F)
	for c in M.root.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or not (c is Label or c is BaseButton) or c.size.x < 1.0: continue
		if c is Label and c.text.strip_edges() == "": continue
		if inside(c):
			var s: Node = c.get_parent()
			while not s is ScrollContainer: s = s.get_parent()
			var g: Rect2 = s.get_global_rect(); var r0: Rect2 = c.get_global_rect(); if r0.position.x < g.position.x - 2 or r0.end.x > g.end.x + 2: out.append("%s sticks out sideways" % (c.text if "text" in c else c.name))
			if not F.grow(1).encloses(g): out.append("a list, %s" % g)
			continue
		var r: Rect2 = c.get_global_rect(); if not F.grow(2).encloses(r): out.append("\"%s\" at %s" % [(c.text as String).left(30) if "text" in c else c.name, r])
		if c is BaseButton: B.append([r, c])
	for i in B.size(): for j in range(i + 1, B.size()):
		if not B[i][1].is_ancestor_of(B[j][1]) and not B[j][1].is_ancestor_of(B[i][1]) and B[i][0].grow(-2).intersects(B[j][0].grow(-2)): out.append("two buttons on top of each other, %s and %s" % [B[i][0], B[j][0]])
	ok(out.is_empty(), "%s%s" % [nm, "" if out.is_empty() else ":  " + "; ".join(out.slice(0, 4))])
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; get_window().size = Vector2i(1920, 1080); main.director.fast = true; await main.begin(true); M = main.menu; ok(M.root.size == Vector2(1920, 1080), "the page is the shape of a screen, %s" % M.root.size); main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; Game.player.invuln = 1e9
	Game.level = 26; Game.souls = 9000; Game.points = 6; Game.step = 18; for k in ["w1", "w2", "w3", "w4", "w6", "gate", "tobias_whole", "wy_met", "br_met", "tc_saw", "boss_hale", "boss_elowen", "boss_bram", "nb_hall", "steed"]: Game.put(k)
	for i in Data.LORE.size(): Game.put("lore%d" % i)
	for i in 6: Game.put("ws%d" % i); Game.put("wy_b%d" % i); Game.put("rest%d" % i, 1 + i % 2); Game.put("six%d" % i, 1); Game.put("fallen%d" % i)
	for k in Data.CHAMPIONS.keys().slice(0, 5): Game.put(k)
	for k in Data.UNITS: if Data.UNITS[k].get("side", "") != "x": Game.flags["rz_" + k] = 12
	for i in 20: Game.roster.append({"kind": ["skeleton", "zombie", "wraith", "revenant", "gravewarden"][i % 5], "src": ["guard", "peasant", "priest", "knight"][i % 4], "name": ["Edric Marsh", "Bartholomew Underhill", "Agnes Reed", "Will Tanner", "Joan Pike", "Osric of the Long Ditch"][i % 6], "epi": "whistled while he worked, and will not say why", "lv": 0, "kills": i * 13, "id": 900 + i})
	Game.lts = ["d_hale", "d_elowen", "d_bram", "d_ysolde", "d_cassian"].filter(func(k): return Data.UNITS.has(k)); Game.lt_on = [Game.lts[0]]; for q in Data.ITEMS.keys(): Game.give(q)
	for q in ["st6", "sh6", "ch3", "re5"]: Game.equip(q)
	Game.flags["grudges"] = [{"name": "Tom Ash", "k": "guard", "n": 2, "gift": "swift", "at": [30.0, 420.0], "lv": 20}]; await wait(4)
	for t in 3:
		Settings.text = t; UI.retext(get_tree().root); var z: String = ["normal", "large", "largest"][t]
		for q in Menu.PAGES: M.book(q[0]); await wait(4); look("%s, %s letters" % [q[1], z])
		for s in Data.SKILLS: if Data.SKILLS[s].t <= 3: M.sel = s; M.book("skills"); await wait(2); look("Skills, %s letters" % z)
		for k in ["pause", "controls", "altar", "necropolis", "contracts", "paths", "raids", "stair"]: M.call(k); await wait(4); look("%s, %s letters" % [k.capitalize(), z])
		M.settings(func(): M.pause()); await wait(4); look("Settings, %s letters" % z); M.calling(Game.roster[12]); await wait(4); look("What would they like to be, %s letters" % z)
		for i in Data.LORE.size(): M.letter(i, true); await wait(2); look("Letters, %s letters" % z)
		for k in ["errands", "beds", "grounds"]: M.home_(k); await wait(4); look("Home, %s, %s letters" % [k, z])
		M.close(); await wait(2)
	Settings.text = 0; UI.retext(get_tree().root); M.book("skills"); await wait(3)
	await pad(JOY_BUTTON_RIGHT_SHOULDER); ok(M.page == "horde", "the right shoulder turns the page"); await pad(JOY_BUTTON_LEFT_SHOULDER); await pad(JOY_BUTTON_LEFT_SHOULDER); ok(M.page == "map", "   and the left one turns it back, all the way round")
	var ch: Chart = M.body.find_children("*", "Control", true, false).filter(func(c): return c is Chart)[0]; var said := ["", 0]; ch.told.connect(func(x: String, _p: Vector2): said[0] = x; said[1] += 1)
	for i in ch.marks.size(): var e := InputEventMouseMotion.new(); e.position = ch.marks[i].at; ch._gui_input(e); if (said[0] as String).length() < 4: ok(false, "a mark with nothing to say: %s" % ch.marks[i].k)
	ok(int(said[1]) > 20 and (said[0] as String) != "", "%d marks on the map, and each says what it is" % ch.marks.size()); for k in ch.marks: if not Chart.KEY.any(func(q): return q[0] == k.k): ok(false, "a mark that is not in the legend: " + k.k)
	M.book("map", true); await wait(3); ch = M.body.find_children("*", "Control", true, false).filter(func(c): return c is Chart)[0]; var w: Dictionary = ch.marks.filter(func(m): return m.i == 3)[0]; var c := InputEventMouseButton.new(); c.button_index = MOUSE_BUTTON_LEFT; c.pressed = true; c.position = w.at; ch._gui_input(c); await get_tree().create_timer(1.5, true).timeout
	ok(Game.player.global_position.distance_to(main.where("ws3")) < 14.0, "a waystone on the map, pressed, takes you there"); M.close(); print("RESULT failures: ", bad); get_tree().quit()
