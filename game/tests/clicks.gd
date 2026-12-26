extends Node
# a new game from the title screen with nothing but the mouse and the keys, as a person would do it
var main: Node; var bad := 0
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, true).timeout
func put(k: int, down: bool): var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e)
func press(k: int, t := .1): put(k, true); await wait(t); put(k, false); await wait(.15)
func click(c: Control) -> void:
	var at: Vector2 = get_tree().root.get_final_transform() * c.get_global_rect().get_center(); var m := InputEventMouseMotion.new(); m.position = at; m.global_position = at; Input.parse_input_event(m); await wait(.1)
	for d in [true, false]: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = d; e.position = at; e.global_position = at; Input.parse_input_event(e); await wait(.1)
	await wait(.15)
func all_(size := Vector2.ZERO) -> Array: return main.menu.root.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and not b.is_queued_for_deletion() and (size == Vector2.ZERO or b.custom_minimum_size == size or b.size.is_equal_approx(size)))
func named(t: String) -> Button:
	for b in all_(): if (b.text as String).begins_with(t): return b
	return null
func hit(t: String) -> bool:
	var b := named(t); if b == null: ok(false, "there is no button called %s" % t); return false
	if b.disabled: ok(false, "%s cannot be pressed" % t); return false
	await click(b); return true
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.title(); await wait(.8)
	if Game.has("again"):
		await hit("Continue"); await wait(4.0); ok(main.state == "play" and Game.player.control and not main.director.on and Game.rank("lance") > 0 and Game.level >= 6, "and carried on: level %d" % Game.level); print("RESULT failures: ", int(Game.flags["again"]) - 1 + bad); get_tree().quit(); return
	ok(main.menu.page == "title", "the title"); await hit("Settings"); ok(named("Done") != null, "settings from the title"); await hit("Done"); await hit("Rise"); await hit("As It Happened")
	var t := 0.0
	var calm := 0.0
	while calm < 2.0 and t < 200:
		if main.state == "play" and not main.director.on and Game.player and Game.player.control: calm += .5; await wait(.5)
		else: calm = 0; put(KEY_SPACE, true); await wait(1.2); put(KEY_SPACE, false); await wait(.4); t += 1.6
	var p: Player = Game.player; ok(p != null and p.control and Game.step <= 1, "playing after %.0f s of holding Space" % t); main.life.evt = 1e9; var a := p.global_position; await press(KEY_W, .5); await press(KEY_S, .5); ok(p.global_position.distance_to(a) < 30, "walking")
	# a spell: learn it, put it on the bar, use it
	p.invuln = 1e9; Game.points = 4; Game.level = 6; await press(KEY_TAB); ok(main.menu.page == "skills", "the grimoire (page %s, state %s, scene %s, control %s)" % [main.menu.page, main.state, main.director.on, p.control]); if main.menu.page != "skills": get_tree().quit(); return
	var ids: Array = Data.SKILLS.keys().filter(func(s): return Data.SKILLS[s].t <= 2)
	var was: int = Game.rank("blast"); var nodes: Array = main.menu.body.get_children().filter(func(b): return b is Button); await click(nodes[ids.find("lance")]); nodes = main.menu.body.get_children().filter(func(b): return b is Button); await click(nodes[ids.find("blast")]); ok(Game.rank("lance") > 0 and Game.rank("blast") > was, "learned Bone Lance and Corpse Explosion (%d left)" % Game.points)
	Game.points = 0; main.menu.book("skills"); await wait(.2); nodes = main.menu.body.get_children().filter(func(b): return b is Button); await click(nodes[ids.find("lance")]); ok(main.menu.held == "lance", "picked up"); var slots: Array = main.menu.bar_row.get_children().filter(func(b): return b is Button); await click(slots[3]); ok(Game.bar[3] == "lance", "and put in the fourth place: %s" % [Game.bar])
	Game.practice["lance"] = Data.PR.lance[0]; p.combat = 0; main.menu.sel = "lance"; main.menu.book("skills"); await wait(.2); await hit("Be this"); ok(Game.form("lance") == 1, "told the lance what to be"); Game.put("boss_hale"); await hit("Sky"); var star: Array = all_().filter(func(b): return b.has_meta("star")); await click(star[0]); ok(Game.stars.size() == 1, "lit a star"); Game.roster.append({"kind": "skeleton", "src": "guard", "name": "Hob", "epi": "", "lv": 0, "kills": 9, "id": 900}); await hit("Horde"); await hit("Choose"); ok(main.menu.page == "calling", "asked Hob what he would like to be"); await hit("This"); ok(Game.roster[-1].get("calls", []).size() == 1, "and he has said"); Game.roster.pop_back()
	for q in ["Relics", "Horde", "Journal", "Sky", "Lands", "Deeds", "Map", "Skills"]: await hit(q); ok(main.menu.page == q.to_lower(), "the %s page" % q)
	await press(KEY_ESCAPE); ok(not main.menu.open and p.control, "shut"); p.ess = Game.max_ess(); p.cds.clear(); var e := p.ess; await press(KEY_4, .2); ok(p.ess < e - 1.0, "and 4 throws it")
	# a relic
	Game.give("st1"); await press(KEY_TAB); await hit("Relics"); var it: Array = all_(Vector2(112, 112)); for i in it.size(): if Game.worn.staff != "st1": it = all_(Vector2(112, 112)); await click(it[i])
	ok(Game.worn.staff == "st1", "wearing %s" % Data.ITEMS[Game.worn.staff].n); await press(KEY_TAB); ok(not main.menu.open, "Tab shuts it too")
	# travel, by the map
	Game.put("ws0"); Game.put("ws1"); var w: Vector3 = main.where("ws0") + main._wsoff(0); p.global_position = main.world.ground(w + Vector3(1.2, 0, 1.2)); await wait(.8); await press(KEY_E); await wait(.5); a = p.global_position; await hit("Harrowfield Pass"); await wait(3.0); ok(p.global_position.distance_to(a) > 100, "travelled %d paces" % int(p.global_position.distance_to(a)))
	# the altar
	Game.souls = 5000; Game.step = 5; p.global_position = main.world.ground(main.necro.altar + Vector3(0, 0, 2.0)); await wait(1.0); await press(KEY_E); await wait(.4); ok(main.menu.page == "altar", "the altar"); var s := Game.souls; await hit("Widen the grave"); ok(Game.souls < s and int(Game.flags.get("cmd_bonus", 0)) == 1, "a wider grave"); await hit("Rite of the Edge"); ok(int(Game.flags.get("rite_edge", 0)) == 1, "a rite"); await hit("Contracts"); ok(all_().size() > 1, "contracts"); await hit("Back"); await hit("The Necropolis"); s = Game.souls; await hit("Raise"); await wait(1.0); ok(Game.souls < s and Data.WORKS.keys().any(func(k): return Game.nb(k) > 0), "a building"); if main.menu.open: await press(KEY_ESCAPE)
	t = 0.0
	while main.director.on and t < 20: put(KEY_SPACE, true); await wait(1.0); put(KEY_SPACE, false); await wait(.3); t += 1.3
	# pause, settings, save
	await wait(1.0); await press(KEY_ESCAPE); await wait(.3); ok(main.menu.page == "pause", "pause"); await hit("Settings"); var g: int = Settings.grass; var gr: Array = all_(); await click(gr[1]); ok(Settings.grass != g, "grass %d to %d" % [g, Settings.grass]); await hit("Done"); await hit("Controls"); await hit("Back"); await hit("Save"); ok(Game.has_save(), "saved"); await press(KEY_ESCAPE); await hit("Return to the dark"); ok(not main.menu.open and p.control and not get_tree().paused, "and back to it")
	Game.put("again", bad + 1); await press(KEY_ESCAPE); await hit("Save and quit")
