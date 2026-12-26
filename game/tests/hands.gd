extends Node
# everything there is to play at the seven shores, with the keys and the mouse, as a person would
var main: Node; var bad := 0; var p: Player
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, true).timeout
func put(k: int, down: bool): var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e)
func press(k: int, t := .1): put(k, true); await wait(t); put(k, false); await wait(.12)
func mouse(t := .1):
	for d in [true, false]: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = d; Input.parse_input_event(e); await wait(t)
func click(c: Control) -> void:
	var at: Vector2 = get_tree().root.get_final_transform() * c.get_global_rect().get_center(); var m := InputEventMouseMotion.new(); m.position = at; m.global_position = at; Input.parse_input_event(m); await wait(.1)
	for d in [true, false]: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = d; e.position = at; e.global_position = at; Input.parse_input_event(e); await wait(.1)
	await wait(.2)
func hit(t: String) -> bool:
	await wait(.7)
	for b in main.menu.root.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and (b.text as String).begins_with(t): await click(b); return true
	ok(false, "there is no button called %s (page %s, %s)" % [t, main.menu.page, main.menu.root.find_children("*", "Button", true, false).map(func(b): return [b.text, b.disabled])]); return false
func go(at: Vector3, words: String) -> bool:
	p.global_position = main.world.ground(at); p.combat = 0; main.fight_hold = 0; await wait(.5); var t: Dictionary = p.near; var s: String = "" if t.is_empty() else (t.text.call() if t.text is Callable else t.text); ok(s.begins_with(words), "standing at \"%s\"%s" % [s, "" if s.begins_with(words) else "   not \"%s\" (%s, %s)" % [words, p.at_game, p.global_position.distance_to(at)]])
	await press(KEY_E, .15); await wait(.3); return s.begins_with(words)
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); p = Game.player; Game.level = 24; Game.step = 9; Game.souls = 9000; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; p.invuln = 1e9; p.bot = {}
	for k in ["w1", "w2", "w3", "w4", "w6", "wd_told", "hh_told"] + Shore.ALL.map(func(s): return "sh_" + s): Game.put(k); main.world.remove(k)
	for c in main.camps: Game.put("camp_" + c)
	for i in 7: Game.put("hang%d" % i)
	for i in 3: Game.roster.append({"kind": "skeleton", "src": "guard", "name": "N%d" % i, "epi": "", "lv": 0, "kills": 0, "id": Game.next_id}); Game.next_id += 1
	var S: Shore = main.shore; S.place(); main.fair.place(); main.court._yard(); await wait(.3); main.director.fast = false; main.director.skipping = false
	# a fish
	var t := 0.0; var spot := S.quay(0)
	var J: Dictionary = main.world.info.jetties[0]; spot = main.world.at(J.x + J.ux * (J.L - 9.0), J.z + J.uz * (J.L - 9.0)); if await go(spot, "Put a line in"):
		ok(main.lake.on == "wait", "the line is in the water"); while main.lake.on == "wait" and t < 20: await wait(.05); t += .05
		await press(KEY_E, .05); ok(main.lake.on == "haul", "it bites after %.0f s, and E strikes" % t); t = 0.0; var down := false
		while main.lake.on == "haul" and t < 60:
			var want: bool = not main.hud.meter.bad and main.lake.pull < .8; if want != down: put(KEY_E, want); down = want
			await get_tree().process_frame; t += get_process_delta_time()
		put(KEY_E, false); await wait(.3); ok(main.lake.caught() == 1, "landed by holding E, in %.0f s" % t)
	# the fair
	await go(main.fair.at(-15.5, 19), "Knock their"); await wait(1.0); var n: int = main.fair.shots.size(); await mouse(.15); await mouse(.15); ok(main.fair.on == "shoot" and main.fair.shots.size() > n or main.fair.on == "shoot" and p.act_t > 0, "a click throws a bolt at the heads"); await press(KEY_SPACE); await wait(.4); ok(main.fair.on == "" and p.at_game == null, "Space leaves")
	await wait(.5); await go(main.fair.at(10, 16), "Ring the bell"); await wait(.8); ok(main.fair.on == "strike", "hammer in hand"); t = 0.0
	while main.fair.on != "" and t < 20: await wait(.6); t += .9; if main.fair.on == "strike" and main.fair.blown < 0: await press(KEY_E)
	ok(main.fair.on == "" and p.at_game == null, "and the hammer is over (%.0f s)" % t)
	# petitions, with the mouse
	Game.flags["court_at"] = -1.0; await go(S.spot("kings", -3.4, -8.4), "Hear the petitions"); await wait(3.0)
	for i in 3:
		t = 0.0
		while main.menu.page != "choice" and t < 14: await wait(.2); t += .2
		var h: int = main.court.heard(); await hit(Data.PLEAS[h][2 + i % 2][0]); await wait(.4); ok(main.court.heard() == h + 1 and not get_tree().paused, "answered: %s" % Data.PLEAS[h][2 + i % 2][0])
	t = 0.0; while main.court.busy and t < 12: await wait(.2); t += .2
	ok(not main.court.busy and p.control, "and you can walk away")
	# the lamp
	for th in main.things: if (th.text is String and (th.text as String).begins_with("Go up")): spot = th.pos
	await go(spot, "Go up"); await wait(2.0); var L: Array = main.menu.root.find_children("*", "Button", true, false); ok(L.size() > 3, "a list of lands (%d)" % L.size())
	if L.size() > 1: await wait(.6); await click(L[1])
	await wait(8.0); ok(main.lake.lit() >= 0 and p.control and p.visible and main.lake.on == "", "the lamp is on land %d" % main.lake.lit())
	# Old Mercy
	await go(S.spot("engine", -5, 9), "Work her"); await wait(2.4); var G: Gunner = main.gunner; ok(G.on, "behind her"); var y := G.yaw; var r := G.range_; await press(KEY_D, .4); await press(KEY_W, .4); ok(G.yaw < y - .05 and G.range_ > r + 4.0, "the keys aim her (%.2f, %.0f)" % [G.yaw - y, G.range_ - r])
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: y = G.yaw; var m := InputEventMouseMotion.new(); m.relative = Vector2(-80, 0); Input.parse_input_event(m); await wait(.15); ok(G.yaw > y + .02, "and so does the mouse")
	await press(KEY_2); ok(G.kind == 1, "2 is pitch"); t = 0.0
	while G.wave == 0 and t < 12: await wait(.2); t += .2
	var had: int = G.left[1]; await mouse(.15); ok(G.left[1] == had - 1, "a click throws it"); await wait(1.0); await press(KEY_SPACE); await wait(2.6); ok(not G.on and p.visible and p.at_game == null and p.control, "Space leaves")
	# somebody to accuse
	await go(S.spot("sawyer", 5.4, 14.2), "Say which"); await hit("I am still"); ok(not main.court.busy and not Game.has("case_done"), "still thinking"); print("RESULT failures: ", bad); get_tree().quit()
