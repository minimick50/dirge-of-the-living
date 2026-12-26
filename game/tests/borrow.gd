extends Node
# test=borrow [boss=hale] [kinds=a,b] : being somebody else. In with the real key, all three things that each of them does, and out again
var main: Node; var bad := 0; var p: Player; var at: Vector3
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, true).timeout
func put(k: int, down: bool): var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e)
func press(k: int, t := .1): put(k, true); await wait(t); put(k, false); await wait(.08)
func click(b: int, t := .1):
	for d in [true, false]: var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = d; Input.parse_input_event(e); await wait(t)
func foe(d: float, x := 0.0) -> Unit: var u := Field.spawn("guard", at + Vector3(x, 0, -d), Data.HUMAN, 20); u.def.spd = 0; u.dmg = 0.01; u.mhp = 1e6; u.hp = 1e6; u.def.erase("block"); return u
func clear(): for u in Field.units.duplicate(): u.remove()
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); p = Game.player; Game.level = 24; Game.step = 5; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; Game.roster.clear(); p.control = true
	for c in main.camps: Game.put("camp_" + c)
	at = main.world.ground(main.director.stage(main.where("start") + Vector3(4, 0, 4), 9.0)); p.global_position = at; clear(); await wait(.6); p.yaw = 0; p.pitch = -.12; var B: Borrow = main.borrow
	if main.auto.has("boss"): await great(); return
	var z := Field.conscript({"kind": "zombie", "src": "peasant", "name": "Z", "epi": "", "lv": 0, "kills": 0, "id": 900}, at + Vector3(0, 0, -5)); await wait(.3); await press(KEY_Z); ok(not B.on(), "you do not know how, to begin with")
	Game.put("borrow"); z.global_position = at + Vector3(0, 0, -5); await wait(.1); ok(B.prompt() != "" or p.speed_now > .6, "it says who: %s" % B.prompt().substr(0, 60)); await press(KEY_Z); ok(B.on() and B.u == z and p.away, "Z, and you are somebody else"); ok(main.hud.row.visible == false and B.bar.visible, "   and it says so at the bottom")
	var h := B.home; ok(p.puppet.global_position.distance_to(at) < .5, "your own body is where you left it"); p.yaw = PI * .5; await press(KEY_W, 1.0); ok(z.global_position.distance_to(at + Vector3(0, 0, -5)) > 2.5, "they walk (%.1f m)" % z.global_position.distance_to(at + Vector3(0, 0, -5))); ok(p.global_position.distance_to(z.global_position) < .4, "   and everything else follows them")
	var hp0 := p.hp; p.take(9999.0, null); ok(p.hp == hp0, "nobody can touch you"); Game.save_game(); ok(Game.pos.distance_to(h) < .1, "it is your own feet that are remembered"); await press(KEY_Z); ok(not B.on() and p.global_position.distance_to(h) < .3 and not p.away and p.puppet.visible, "Z, and back"); ok(main.hud.row.visible, "   with your own hands")
	var L := ["bone_hound", "zombie", "skeleton", "skeleton_archer", "wraith", "revenant", "abomination", "palerider", "cinder", "chalk", "marrowbolt", "gravebear", "gravewarden", "knell", "crower", "d_hale", "d_elowen", "d_bram", "d_ysolde", "d_cassian", "d_tobias", "b_aldric", "b_nan"]; var arch := {}
	if main.auto.has("kinds"): L = Array(str(main.auto.kinds).split(","))
	for k in L:
		clear(); await wait(.1); p.yaw = 0; p.pitch = -.12; p.global_position = at; var u := Field.conscript({"kind": k, "src": "guard", "name": k, "epi": "", "lv": 0, "kills": 0, "id": 901}, at + Vector3(0, 0, -1)); u.global_position = at + Vector3(0, 0, -1); await wait(.15); B.take(u); arch[B.arch] = 1; var f := foe(3.2 + u.radius); f.awake = true; await wait(.3); var bow: bool = B.arch in ["archer"]
		f.global_position = main.world.ground(u.global_position + Vector3(0, 0, -(3.2 + u.radius))); u.rotation.y = PI  # a giant put down on top of your own body is pushed off it, this way or that: measure from where it stands
		var a0 := f.hp; await click(MOUSE_BUTTON_LEFT, 1.0 if bow else .15); await wait(1.4 if B.arch != "burner" else 2.4); ok(f.hp < a0 - 1.0, "%-16s %-8s left: %d" % [k, B.arch, int(a0 - f.hp)])
		if f.hp >= a0 - 1.0: print("      MISS away ", snappedf(u.flat(f.global_position), .01), " facing ", snappedf(u.rotation.y, .01), " aim ", (p.aim_point - u.global_position).snappedf(.1), " at ", (f.global_position - u.global_position).snappedf(.1), " combo ", B.combo, " busy ", u.busy, " act ", B.act_t, " unit ", p.aim_unit)
		var b0 := f.hp; f.global_position = at + Vector3(0, 0, -3.4 - u.radius); u.global_position = at + Vector3(0, 0, -1); await wait(.1)
		if B.arch == "soldier": f.dmg = 200.0; var h0 := u.hp; Game.flags.erase("parried"); f.target = u; f.busy = 0; f.cd = 0; var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_RIGHT; e.pressed = true; Input.parse_input_event(e); await wait(1.2); u.take(200.0, f, {}); var d := h0 - u.hp; e = e.duplicate(); e.pressed = false; Input.parse_input_event(e); await wait(.2); ok(d < 40.0, "                          right: a shield (%d of 200 got through)" % int(d)); f.dmg = .01
		else: await click(MOUSE_BUTTON_RIGHT, .15); await wait(1.9); ok(f.hp < b0 - 1.0 or k in ["d_hale", "d_elowen", "d_tobias"], "                          right: %d" % int(b0 - f.hp))
		f.remove(); u.global_position = at; u.busy = 0; await wait(.2); p.yaw = PI * .5; await wait(.05); put(KEY_W, true); await wait(.12); var c0 := u.global_position; await press(KEY_SPACE, .5 if B.arch == "ghoul" else .1); await wait(.6); put(KEY_W, false); await wait(.3); ok(B.on() and u.global_position.distance_to(c0) > 3.0, "                          space: %.1f m" % u.global_position.distance_to(c0)); B.back(); await wait(.1)
	ok(arch.size() == 10 or main.auto.has("kinds"), "ten ways to be somebody else: %s" % [arch.keys()])
	clear(); var w := Field.conscript({"kind": "skeleton", "src": "guard", "name": "S", "epi": "", "lv": 0, "kills": 0, "id": 902}, at + Vector3(0, 0, -2)); await wait(.2); B.take(w); await wait(.2); hp0 = p.hp; w.invuln = 0; w.take(1e9, null, {"nb": true}); await wait(.4); ok(not B.on() and p.hp < hp0 and p.hp > 0 and not p.away, "if they go, you are back, and you feel it (%d of %d)" % [int(p.hp), int(hp0)])
	var x := Field.conscript({"kind": "skeleton", "src": "guard", "name": "A", "epi": "", "lv": 0, "kills": 0, "id": 903}, at + Vector3(0, 0, -4)); var y := Field.conscript({"kind": "bone_hound", "src": "hound", "name": "B", "epi": "", "lv": 0, "kills": 0, "id": 904}, at + Vector3(0, 0, -12)); await wait(.3); B.take(x); p.yaw = 0; x.global_position = at + Vector3(0, 0, -4); y.global_position = at + Vector3(-.5, 0, -12); await wait(.1); p.pitch = -.05; await wait(.1); await press(KEY_Z); ok(B.on() and B.u == y, "straight across, from one to another"); ok(B.home.distance_to(at) < 1.0, "   and home is still home"); await main.director.titan() if false else null; B.back(); print("RESULT failures: ", bad); get_tree().quit()
func great():
	## one of the great ones, fought in somebody else's hands
	Game.put("borrow"); var k: String = main.auto.boss; p.global_position = main.world.ground(main.where(k) + Vector3(0, 0, 14)); await wait(.4); main.start_boss(k); await wait(1.5); var b: Unit = null
	for u in Field.units: if u.kind == k: b = u
	ok(b != null, "%s is up" % k); var u := Field.conscript({"kind": "revenant", "src": "knight", "name": "R", "epi": "", "lv": 8, "kills": 0, "id": 950}, p.global_position + Vector3(1, 0, -2)); await wait(.2); main.borrow.take(u); var h0 := b.hp; var x0 := p.hp; var t := 0.0; var n := 0
	while t < 40.0 and is_instance_valid(b) and not b.dead:
		if not main.borrow.on():
			n += 1; if not is_instance_valid(u) or u.dead: u = Field.conscript({"kind": "revenant", "src": "knight", "name": "R", "epi": "", "lv": 8, "kills": 0, "id": 950 + n}, p.global_position + Vector3(1, 0, -2))
			await wait(.4); if p.dead: break
			main.borrow.take(u)
		var d: Vector3 = b.global_position - u.global_position; p.yaw = atan2(-d.x, -d.z); p.bot["dir"] = Vector2(0, -1) if Vector2(d.x, d.z).length() > 2.6 else Vector2.ZERO; p.bot["attack"] = Vector2(d.x, d.z).length() < 3.6; p.bot["alt"] = randf() < .05; await wait(.1); t += .1
	p.bot.clear(); ok(not is_instance_valid(b) or b.dead or b.hp < h0 * .97, "   hurt: %d%% of them left after %d s" % [int(100.0 * b.hp / b.mhp) if is_instance_valid(b) else 0, int(t)]); ok(n < 12, "   you were put back in your own body %d times, with %d of %d life" % [n, int(p.hp), int(x0)]); main.borrow.back(true); await wait(.3); ok(p.dead or not p.away, "   and out"); print("RESULT failures: ", bad); get_tree().quit()
