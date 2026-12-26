extends Node
# the questions people ask you, answered with the mouse, by somebody who holds Space through everything
var main: Node; var bad := 0
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, true).timeout
func put(k: int, down: bool): var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e)
func click(c: Control) -> void:
	var at: Vector2 = get_tree().root.get_final_transform() * c.get_global_rect().get_center(); var m := InputEventMouseMotion.new(); m.position = at; m.global_position = at; Input.parse_input_event(m); await wait(.1)
	for d in [true, false]: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = d; e.position = at; e.global_position = at; Input.parse_input_event(e); await wait(.1)
	await wait(.15)
func answer(which: int) -> int:
	## holds and lets go of Space until it is over, and clicks the answer when there is a question. Returns how many there were
	var n := 0; var t := 0.0
	while not main.director.on and t < 5: await wait(.1); t += .1
	t = 0.0
	while main.director.on and t < 90:
		put(KEY_SPACE, true); await wait(.8); put(KEY_SPACE, false); await wait(.25); t += 1.05
		if main.menu.page == "choice":
			n += 1; put(KEY_SPACE, true); await wait(.1); put(KEY_SPACE, false); await wait(.1); ok(main.menu.page == "choice", "tapping Space is not an answer"); await wait(.8); var B: Array = main.menu.root.find_children("*", "Button", true, false).filter(func(b): return not b.is_queued_for_deletion()); if B.is_empty(): continue
			await click(B[mini(which, B.size() - 1)])
	return n if not main.director.on else -1
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); main.director.fast = false; main.auto.erase("end"); var p: Player = Game.player; p.invuln = 1e9; Game.level = 24; Game.step = 18; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9
	for k in ["w1", "w2", "w3", "w4", "w6", "gate", "a_dun", "a_har", "a_col", "a_dawn"]: Game.put(k)
	for c in main.camps: Game.put("camp_" + c)
	for u in Field.units.duplicate(): u.remove()
	for w in 2:
		Game.flags.erase("rest%d" % w); p.global_position = main.world.ground(main.where(Data.RESTLESS[w][4]) + Data.RESTLESS[w][5] + Vector3(2, 0, 2)); await wait(.4); main.director.restless(w, main.world.ground(main.where(Data.RESTLESS[w][4]) + Data.RESTLESS[w][5])); var n: int = await answer(w); ok(n == 1 and Game.has("rest%d" % w) and p.control, "%s: answer %d gave %s" % [Data.RESTLESS[w][0], w + 1, Game.flags.get("rest%d" % w)])
	ok(int(Game.flags.rest0) != int(Game.flags.rest1), "two answers, two endings"); await wait(1.0)
	var c0: int = Game.flags.size(); main.director.choice(); var m: int = await answer(1); ok(m >= 1, "the last question of all (%d)" % m); print("RESULT failures: ", bad); get_tree().quit()
