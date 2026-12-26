extends Node
# test=pads : the same two buttons on a gamepad, tapped and held; and everything that takes you out of somebody else's shoes
var main: Node; var bad := 0; var p: Player
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, true).timeout
func pad(b: int, t: float): for d in [true, false]: var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = d; e.pressure = float(d); Input.parse_input_event(e); await wait(t if d else .15)
func give(k: String) -> Unit: var u := Field.conscript({"kind": k, "src": "guard", "name": k, "epi": "", "lv": 0, "kills": 0, "id": Game.next_id}, p.global_position + Vector3(0, 0, -3)); Game.next_id += 1; Game.roster.append(u.entry); return u
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); p = Game.player; Game.level = 24; Game.step = 5; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; Game.roster.clear(); p.control = true; for c in main.camps: Game.put("camp_" + c)
	for u in Field.units.duplicate(): u.remove()
	p.global_position = main.world.ground(main.director.stage(main.where("start") + Vector3(4, 0, 4), 9.0)); p.yaw = 0; await wait(.5); var M: Menu = main.menu; var B: Borrow = main.borrow; var W: Wyrm = main.wyrm; Game.put("borrow")
	await pad(JOY_BUTTON_DPAD_RIGHT, .1); await wait(.1); ok(M.open and M.page == "map", "right, tapped: the map"); await pad(JOY_BUTTON_DPAD_RIGHT, .1); await wait(.2); ok(not M.open, "   and again, and it is shut"); await wait(.2); ok(not M.open, "   and stays shut")
	await pad(JOY_BUTTON_BACK, .1); await wait(.1); ok(M.open and M.page == "skills", "back, tapped: the grimoire"); await pad(JOY_BUTTON_BACK, .1); await wait(.3); ok(not M.open, "   and again, and it is shut")
	var u := give("skeleton"); await wait(.2); await pad(JOY_BUTTON_DPAD_RIGHT, .7); ok(B.on() and not M.open, "right, held: somebody else"); await pad(JOY_BUTTON_DPAD_RIGHT, .7); ok(not B.on(), "   and back")
	Game.put("steed"); await pad(JOY_BUTTON_BACK, .7); await wait(.3); ok(p.horse != null and not M.open, "back, held: the horse"); p.dismount(); Game.put("wyrm", 1); for i in 6: Game.put("wy_b%d" % i)
	main.build_state(); await wait(.4); p.horse_cd = 0.0; await pad(JOY_BUTTON_BACK, .7); await wait(2.6); ok(W.on, "   or the dragon"); await pad(JOY_BUTTON_BACK, .7); await wait(4.0); ok(not W.on and not p.away, "   and down again")
	u = give("skeleton"); await wait(.1); B.take(u, false); await wait(.2); await main.director.call("letter") if false else main.director.open(); ok(not B.on() and not p.away, "a scene starts, and you are yourself for it"); await main.director.close(); await wait(.3)
	u = give("skeleton"); await wait(.1); B.take(u, false); Game.put("ws0"); Game.put("ws1"); await main.travel(1); await wait(.6); ok(not B.on() and p.global_position.distance_to(main.where("ws1")) < 12.0, "a waystone takes you, not them"); u = give("wraith"); await wait(.2)
	u = give("wraith"); await wait(.1); B.take(u, false); await main.deep.enter("barrow", 1); await wait(.5); ok(not B.on() and main.deep.on and not p.away, "under the ground as yourself"); var L := Field.allies(); if not L.is_empty(): L[0].global_position = p.global_position + Vector3(1, 0, 0); B.take(L[0], false); await wait(.3); ok(B.on(), "   but you may change your mind down there"); B.back(); await wait(.2)
	await main.deep.leave(); await wait(.5); ok(p.control and not B.on(), "   and up again")
	W.call_(); await wait(2.6); if W.on: await main.travel(0); await wait(.5); ok(not W.on and p.global_position.distance_to(main.where("ws0")) < 12.0 and p.puppet.visible, "off her back, by waystone")
	W.tired = 0; W.call_(); await wait(2.6); p.hp = 1; Game.save_game(); Game.flags.erase("junk"); ok(W.on, "up once more"); await main.begin(false) if false else null; W.off(true); ok(not p.away, "and off")
	var s := Game.flags.duplicate(); ok(s.has("wyrm") and s.has("wy_b5"), "she is in the save"); print("RESULT failures: ", bad); get_tree().quit()
