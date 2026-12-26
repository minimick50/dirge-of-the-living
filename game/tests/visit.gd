extends Node
# a whole visit to Dunmere, with nothing but the keyboard and the mouse
var main: Node; var bad := 0; var p: Player; var V: Village
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, true).timeout
func put(k: int, down: bool): var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e)
func press(k: int, t := .1): put(k, true); await wait(t); put(k, false); await wait(.12)
func click(c: Control):
	var at: Vector2 = get_tree().root.get_final_transform() * c.get_global_rect().get_center(); var m := InputEventMouseMotion.new(); m.position = at; m.global_position = at; Input.parse_input_event(m); await wait(.08)
	for d in [true, false]: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = d; e.position = at; e.global_position = at; Input.parse_input_event(e); await wait(.08)
	await wait(.1)
func until(f: Callable, t := 12.0) -> bool:
	while t > 0 and not f.call(): await wait(.1); t -= .1
	return f.call()
func skip(f: Callable, t := 40.0) -> bool:
	## holding Space, and letting go of it, until something comes of it
	while t > 0 and not f.call(): put(KEY_SPACE, true); await wait(1.2); put(KEY_SPACE, false); await wait(.25); t -= 1.45
	await wait(.6); return f.call()
func buttons() -> Array: return main.menu.root.find_children("*", "Button", true, false)
func choose(t: String) -> bool:
	await until(func(): return buttons().any(func(b): return b.text.begins_with(t) and not b.disabled), 4.0); for b in buttons(): if b.text.begins_with(t) and not b.disabled: await click(b); return true
	ok(false, "no such answer: %s, among %s" % [t, buttons().map(func(b): return b.text)]); return false
func asked() -> bool: return main.menu.page == "choice"
func go(id: String): var a: Puppet = V.folk[id].a; var u := Vector3(sin(a.rotation.y), 0, cos(a.rotation.y)); var s: Vector2 = main.world.push(Vector2(a.global_position.x + u.x * 1.6, a.global_position.z + u.z * 1.6), .45); p.global_position = main.world.at(s.x, s.y); p.vel_now = Vector3.ZERO; await wait(.8)
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); p = Game.player; V = main.village; Game.level = 20; Game.step = 9; p.invuln = 1e9; for k in ["w1", "fallen0", "camp_dun1", "camp_dun2", "camp_dun3"]: Game.put(k)
	for i in 3: Game.roster.append({"kind": "zombie", "src": "guard", "name": "N%d" % i, "epi": "", "lv": 0, "kills": 0, "id": Game.next_id}); Game.next_id += 1
	main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; p.global_position = V.gate(0); Field.muster(p.global_position); p.control = true; await wait(1.0); main.director.fast = false
	ok(not p.near.is_empty() and str(p.near.text).begins_with("Leave the gate"), "the last lamp"); await press(KEY_E); ok(await until(func(): return main.director.on, 8.0), "E, and three weeks go by"); ok(await skip(func(): return V.on == 0 and not V.busy and p.control), "Space, and you are standing in Dunmere"); await wait(1.0)
	var a := p.global_position; p.yaw += PI; await press(KEY_W, .8); ok(p.global_position.distance_to(a) > .8 and p.global_position.distance_to(a) < 2.6, "W, at a walk (%.1f m)" % p.global_position.distance_to(a)); p.yaw -= PI
	Game.bar[0] = "lance"; var ess := p.ess; await press(KEY_1); await press(KEY_Q); ok(V.on == 0 and p.ess >= ess, "nothing up your sleeve"); ok(await until(func(): return V.folk.d3.st == "at", 5.0), "Rosie is at her stall"); await go("d3"); ok(not p.near.is_empty() and (p.near.text.call() as String).contains("the girl with the bread"), "beside her: %s" % (p.near.text.call() if not p.near.is_empty() and p.near.text is Callable else "nothing"))
	await press(KEY_E); ok(await until(func(): return main.director.on, 4.0), "E, and she looks up"); ok(await skip(asked), "she has said good morning"); await choose("Ask about"); ok(await skip(asked), "and something about Agnes"); ok(Game.has("vb_d3") and V.knows("d5", 1), "which you remember"); await choose("Tell Rosie Bell something"); await wait(.8); await choose("I know which one"); ok(await skip(func(): return V.st("d3") == 1 and not main.director.on and p.control), "and she will be by the lamp"); ok(not V.busy, "you can go about your business")
	await press(KEY_TAB); await wait(.3); ok(main.menu.open, "Tab"); await choose("People"); await wait(.2); ok(main.menu.page == "people" and main.menu.root.find_children("*", "Label", true, false).any(func(l): return l.text == "Rosie Bell"), "she is in the book"); await press(KEY_ESCAPE); await wait(.3); ok(not main.menu.open and p.control, "Esc")
	for i in 3:
		var b: Array = V.bits_.filter(func(q): return q.on.call()); if b.is_empty(): ok(false, "nowhere to sit"); break
		var s := V.slot; p.global_position = b[0].pos; p.vel_now = Vector3.ZERO; await wait(.8); var w: String = p.near.text.call() if not p.near.is_empty() and p.near.text is Callable else ""; await press(KEY_E); ok(await until(func(): return V.slot == s + 1 and not V.busy and p.control, 6.0), "E:  %s" % w)
		if V.slot == 2:
			await wait(.8); await go("d4"); await press(KEY_E); await until(func(): return main.director.on, 4.0); await skip(asked); await choose("Play at bones"); ok(await until(func(): return main.menu.page == "bones", 6.0), "sat down with Dickon Rudge"); var n := 0
			while main.menu.page == "bones" and n < 160:
				n += 1; if main.menu.dice.is_empty() or not main.menu.dice.mine: await wait(.3); continue
				await choose("Keep" if main.menu.dice.run >= 16 else "Throw")
			ok(main.menu.page != "bones" and int(Game.flags.get("bones_n", 0)) == 1 and p.control, "and got up again, in %d clicks" % n); await wait(.5)
	ok(await until(func(): return V.folk.d3.st == "at", 60.0), "Rosie, with a lantern"); await go("d3"); await press(KEY_E); await until(func(): return main.director.on, 4.0); ok(await skip(asked), "by the last lamp"); await choose("Rise."); ok(await skip(func(): return V.st("d3") == 2 and not main.director.on and p.control), "and she did"); ok(Game.roster.any(func(e): return e.get("vid", "") == "d3"), "she is in the horde")
	put(KEY_Q, true); await wait(1.3); put(KEY_Q, false); await wait(.4); ok(V.on < 0 and Field.allies().size() == 4 and p.puppet.visible, "Q, held down: your hood is off, and there are %d of you" % Field.allies().size()); print("RESULT failures: ", bad); get_tree().quit()
