extends Node
# every key and button, pressed as a person would press it, and whether anything happens
var main: Node; var bad := 0; var p: Player; var at: Vector3
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, true).timeout
func put(k: int, down: bool):
	var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e)
func press(k: int, t := .1): put(k, true); await wait(t); put(k, false); await wait(.08)
func click(b: int, t := .1):
	for d in [true, false]: var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = d; Input.parse_input_event(e); await wait(t)
func ready_(): p.act_t = 0; p.lock_t = 0; p.cds.clear(); p.ess = Game.max_ess(); p.dodge_cd = 0; p.recall_cd = 0; p.raise_cd = 0; p.invuln = 1e9; main.hud.hint("", 0) if false else null
func foe(d: float) -> Unit: var u := Field.spawn("guard", at + Vector3(0, 0, -d).rotated(Vector3.UP, p.yaw), Data.HUMAN, 20); u.def.spd = 0; u.dmg = 0; u.mhp = 1e6; u.hp = 1e6; return u
func clear(): for u in Field.units.duplicate(): u.remove()
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); p = Game.player; Game.level = 24; Game.step = 5; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; Game.roster.clear(); p.bot = {}; p.control = true
	for c in main.camps: Game.put("camp_" + c)
	at = main.world.ground(main.where("start") + Vector3(4, 0, 4)); p.global_position = at; clear(); await wait(.8); p.yaw = 0
	for k in [[KEY_W, "forward"], [KEY_S, "back"], [KEY_A, "left"], [KEY_D, "right"]]: p.global_position = at; await wait(.2); var a := p.global_position; await press(k[0], .5); ok(p.global_position.distance_to(a) > .8, "%s (%.1f m)" % [k[1], p.global_position.distance_to(a)])
	p.global_position = at; put(KEY_SHIFT, true); await press(KEY_W, .8); put(KEY_SHIFT, false); ok(p.global_position.distance_to(at) > 3.0, "sprint (%.1f m)" % p.global_position.distance_to(at)); p.global_position = at; await wait(.4)
	ready_(); await press(KEY_SPACE); ok(p.dodge_cd > 0, "dodge"); await wait(.8)
	ready_(); var c0 := p.combo; await click(MOUSE_BUTTON_LEFT, .2); ok(p.combo > c0, "left button: staff"); await wait(.5)
	# every spell, from the bar
	var acts: Array = Data.SKILLS.keys().filter(func(s): return Data.SKILLS[s].get("act", false)); Game.skills = {}; for s in acts: Game.skills[s] = 1
	var n := 0
	for s: String in acts:
		p.global_position = at; clear(); Field.corpses.clear(); await wait(.1); var f := foe(6.0); f.awake = true; p.yaw = 0; p.pitch = -.12
		if s in ["blast", "stitch"]: for i in 4: var c := foe(3.0 + i * .5); c.def.erase("boss"); c.die(null)
		await wait(.4); ready_(); var i := n % 5; Game.bar = ["", "", "", "", ""]; Game.bar[i] = s; await wait(.15); if s in ["drain", "puppet"] and p.aim_unit != f: print("      (aiming at ", p.aim_unit, ")")
		ready_(); p.lich_t = 0.0; if s == "rising": for q in 3: var c := Field.spawn("guard", p.global_position + Vector3(q * 1.5 - 1.5, 0, -4), Data.HUMAN, 3); c.die(null)
		await wait(.1); if s == "lancet": f.ail(4)
		var e := p.ess; await press(KEY_1 + i, .25 if s != "drain" else .9); ok(p.ess < e - 1.0 or s == "drain" and f.hp < 1e6 - 5.0, "%s, on key %d (%.0f essence)" % [Data.SKILLS[s].n, i + 1, e - p.ess]); n += 1; await wait(.7)
	clear(); Game.bar = ["lance", "", "", "", ""]; ready_(); p.lich_t = 0.0; await wait(.1); var e1 := p.ess; await click(MOUSE_BUTTON_RIGHT, .2); ok(p.ess < e1 - 1.0, "right button: the first spell"); await wait(8.0)
	# the dead
	clear(); Field.corpses.clear(); Game.roster.clear(); p.global_position = at; var b := foe(1.6); b.die(null); await wait(1.6); ready_(); p.near = {}; await press(KEY_E, .3); await wait(2.0); ok(Field.allies().size() == 1, "raise"); var b2 := foe(1.6); b2.die(null); await wait(1.4); ready_(); p.invuln = 0; p.hp = 40; await press(KEY_X); ok(p.hp > 60, "devour (%d)" % int(p.hp)); await wait(.6)
	Field.rally(); await press(KEY_F); ok(Field.orders[0].o == "hold", "hold"); await press(KEY_R); ok(Field.orders[0].o == "follow", "follow"); await press(KEY_Q); ok(Field.orders[0].o == "attack", "attack"); ready_(); await press(KEY_T); ok(p.recall_cd > 0 and Field.orders[0].o == "follow", "recall"); var fm := Field.form; await press(KEY_G); ok(Field.form != fm, "formation: %s" % Field.form)
	var mix := ["skeleton_archer", "bone_hound"]; for k in mix: Game.roster.append({"kind": k, "src": "guard", "name": "N", "epi": "", "lv": 0, "kills": 0, "id": 900 + mix.find(k)})
	Field.muster(p.global_position); await wait(.3); var w := Field.who; await press(KEY_C); ok(Field.who != w, "choose a rank: %d" % Field.who); Field.rally()
	Game.put("steed"); clear(); p.horse_cd = 0; ready_(); await press(KEY_H); await wait(.8); ok(p.horse != null, "Clover comes"); await press(KEY_H); await wait(.6); ok(p.horse == null, "   and goes")
	# something to use
	var ws: Vector3 = main.where("ws0") + main._wsoff(0); p.global_position = main.world.ground(ws + Vector3(1.2, 0, 1.2)); Game.put("ws0"); await wait(.5); ready_(); p.use_cd = 0; await press(KEY_E); await wait(.4); ok(main.menu.open, "a waystone opens the map"); await press(KEY_ESCAPE); await wait(.4); ok(not main.menu.open, "   and Escape shuts it")
	# pages
	for k in [[KEY_TAB, "grimoire"], [KEY_J, "journal"], [KEY_M, "map"], [KEY_ESCAPE, "pause"]]: await press(k[0]); await wait(.4); ok(main.menu.open, "%s opens" % k[1]); await press(KEY_ESCAPE); await wait(.5); ok(not main.menu.open, "   and shuts")
	await press(KEY_P); await wait(.4); ok(main.photo.on, "photo"); await press(KEY_P); await wait(.4); ok(not main.photo.on, "   and back"); print("RESULT failures: ", bad); get_tree().quit()
