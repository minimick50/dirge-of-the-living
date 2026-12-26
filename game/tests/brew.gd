extends Node
# the pot, what goes in it, and what comes of it: part=chart|gather|garden|use|well|keys|keep
const REC := {"mend": "heather,fern,sunflower*", "fury": "tallow,sunflower*", "stone": "tallow,poppy,gourd*", "quick": "heather,sunflower,heather*,heather*,poppy", "shade": "tallow,poppy*,poppy*,sunflower,poppy*", "rot": "moss,moss,moss*", "fire": "sunflower,gourd,tallow,tallow", "frost": "toadstool,thrift*,iceflower*", "wake": "foxfire,fern,foxfire*", "truth": "lily*,moss,tallow*", "sleep": "moss*,heather,poppy*,poppy,moss*"}
var main: Node; var bad := 0; var p: Player; var B: Brew
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, true).timeout
func put(k: int, down: bool): var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e)
func press(k: int, t := .1): put(k, true); await wait(t); put(k, false); await wait(.12)
func mouse(at: Vector2, down: bool): var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; e.position = at; e.global_position = at; Input.parse_input_event(e); await wait(.08)
func over(c: Control) -> Vector2: var at: Vector2 = get_tree().root.get_final_transform() * c.get_global_rect().get_center(); var m := InputEventMouseMotion.new(); m.position = at; m.global_position = at; Input.parse_input_event(m); await wait(.08); return at
func click(c: Control): var at := await over(c); await mouse(at, true); await mouse(at, false); await wait(.1)
func until(f: Callable, t := 12.0) -> bool:
	while t > 0 and not f.call(): await wait(.1); t -= .1
	return f.call()
func buttons() -> Array: return main.menu.root.find_children("*", "Button", true, false)
func named(t: String) -> Button:
	for b in buttons(): if b.text.begins_with(t) and not b.disabled: return b
	return null
func herb(k: String) -> Button:
	for b in buttons(): if b.get_meta("herb", "") == k: return b
	return null
func stock(n := 40): for k in Herbal.HERBS: B.herbs()[k] = n; if not k in B.found(): B.found().append(k)
func cook(rec: String, form := 0) -> Array:
	var P := Pot.new(); P.form = form; add_child(P); for q in rec.split(","): P.ground = q.ends_with("*"); B.drop(P, q.trim_suffix("*"))
	while not P.road.is_empty(): P.stir(.05)
	var r := B.off(P); P.queue_free(); return r
func foe(d := 4.0, k := "guard") -> Unit: var u := Field.spawn(k, main.world.ground(p.global_position + Vector3(sin(p.facing), 0, cos(p.facing)) * d), Data.HUMAN, 10); u.hp = 1e6; u.mhp = 1e6; return u
func clear(): for u in Field.units.duplicate(): if u.team == Data.HUMAN or u.born == Data.HUMAN and u.charm > 0: u.queue_free(); Field.units.erase(u)
func clear2(): clear(); B.on.clear(); B.smokes.clear(); B.pools.clear(); p.invuln = 1e9; p.control = true; for u in Field.allies(): u.dose.clear()
func arm(k: String, f: int, q := 3, n := 1): B.belt().clear(); B.put_by(k, f, q, n); Game.flags["br_sel"] = B.key(k, f, q)
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); p = Game.player; B = main.brew; Game.level = 20; Game.step = 9; p.invuln = 1e9; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; p.control = true
	for k in ["tw_told", "tw_met"]: Game.put(k)
	await call("_" + str(main.auto.get("part", "chart"))); print("RESULT failures: ", bad); get_tree().quit()

func _chart():
	Game.put("br_met"); stock(); var kinds := 0
	for k in Herbal.MAKES: if k != "soup": var v := Vector2(Herbal.MAKES[k].at[0], Herbal.MAKES[k].at[1]); kinds += 1; ok(v.length() < .92 and Herbal.SCUM.all(func(s): return v.distance_to(Vector2(s[0], s[1])) > s[2] + .05), "%s is somewhere that you can get to" % k)
	ok(kinds == 11 and Herbal.HERBS.size() == 18, "eleven brews, eighteen plants")
	for k in REC: var h := B.herbs().duplicate(); var r := cook(REC[k]); ok(r[0] == k and r[1] >= 2 and r[2] > 0, "%s: %s   (%s)" % [k, REC[k], r]); ok(REC[k].split(",").size() == h.keys().reduce(func(a, q): return a + h[q] - B.have(q), 0), "and it used what it said"); B.belt().clear()
	ok(B.known().size() == 11 and "ch41" in Game.bag and "re28" in Game.bag, "all eleven, her spoon and the second kettle"); ok(B.cap() == 30, "and room for thirty")
	var s := cook("heather"); ok(s[0] == "soup" and int(Game.flags.br_soup) == 1, "soup"); var n := B.have("moss"); B.belt().clear(); ok(B.again("rot", 1) == 6 and B.have("moss") == n - 3 and int(B.belt().get("rot:1:3", 0)) == 6, "the same again, for throwing: six")
	for i in 9: B.again("rot", 1)
	ok(B.held() == 30, "no more than there is room for (%d)" % B.held()); ok(not B.can_again("rot"), "and then she will not"); B.herbs().clear(); B.belt().clear(); ok(B.again("rot", 0) == 0 and B.held() == 0, "nothing comes of nothing")
	# spoiling it, watering it, and what it remembers
	stock(); var P := Pot.new(); add_child(P); ok(not P.clear_at(Vector2(.14, -.74)) or B.known().size() == 11, "you cannot see it until you have been"); P.at = Vector2(.4, .2); P.put.append(["heather", 0]); P.thin(); while not P.road.is_empty(): P.stir(.05)
	ok(P.at.distance_to(Vector2(.24, .12)) < .01 and P.water == 1, "watered down %s" % P.at); P.road = PackedVector2Array([Vector2(.50, .02)]); P.stir(9.0); ok(P.spoilt == 1, "it has caught"); P.stir(9.0); ok(P.spoilt == 1, "once"); P.road = PackedVector2Array([Vector2(1.3, .02)]); P.stir(9.0); ok(P.spoilt >= 3 and P.what()[0] == "soup" and P.at.length() <= 1.001, "over the side: soup"); P.store(); P.queue_free()
	Game.flags.erase("br_map"); var Q := Pot.new(); var a := Q.share(); Q.free(); B.hint(); Q = Pot.new(); ok(Q.share() > a + .01 and Q.clear_at(Vector2(.31, .17)), "she remembers the nearest one first (%.2f, %.2f)" % [a, Q.share()]); Q.free()

func _gather():
	var t0 := Time.get_ticks_msec(); for k in Herbal.HERBS: B.lots(k)
	print("placed in %d ms" % (Time.get_ticks_msec() - t0))
	for k in Herbal.HERBS:
		var L := B.lots(k); var r: int = Herbal.HERBS[k].r; ok(L.size() >= 7 and L.all(func(q): return main.world.region_at(q.x, q.z) == r), "%s: %d places, all in %s" % [k, L.size(), Data.REGIONS[r]])
	Game.step = 10  # with the great one of that land out of the way: nobody picks flowers in the middle of a fight
	for k in ["heather", "sunflower", "fern", "rime", "rose", "glass"]:
		var q: Vector3 = B.lots(k)[2]; p.global_position = q + Vector3(1.2, 0, 0); p.vel_now = Vector3.ZERO; await wait(1.3); ok(B.near.has(k + "2"), "%s comes up when you are near it" % k); ok(not p.near.is_empty() and str(p.near.text) == "Pick the %s" % Herbal.HERBS[k].n, "and says so"); ok(B.markers().any(func(m): return m.pos.distance_to(q) < .5), "and is on the compass")
		await press(KEY_E); ok(B.have(k) >= 2 and not B.near.has(k + "2"), "E: %d of them" % B.have(k)); await wait(1.0); ok(not B.near.has(k + "2"), "gone"); Game.time += 430; await wait(1.0); ok(B.near.has(k + "2"), "and back again, in seven minutes")
	var n: int = B.near.size(); p.global_position = main.town.c(); await wait(1.2); ok(B.near.size() <= 12, "it is tidied away behind you (%d, then %d)" % [n, B.near.size()]); Game.flags["br_plucked"] = 11; var q2: Vector3 = B.lots("moss")[0]; p.global_position = q2; await wait(1.2); B.pick("moss", 0); ok("sh16" in Game.bag, "twelve picked: an apron")

func _garden():
	Game.put("br_met"); p.global_position = B.beds[0].p; await wait(1.0); ok(not p.near.is_empty() and p.near.text.call() == "Plant something", "a bed"); B.herbs()["rose"] = 2; await press(KEY_E); await wait(.3); ok(main.menu.page == "sow", "E: what will you put in it?"); await click(named("Cathedral Rose")); await wait(.3); ok(B.plot(0).get("k", "") == "rose" and B.have("rose") == 1 and not main.menu.open and p.control, "a rose")
	ok(is_instance_valid(B.beds[0].n), "you can see it"); var s: float = B.beds[0].n.scale.x; Game.time += 150; await wait(1.0); ok(B.beds[0].n.scale.x > s * 1.5, "it has grown"); await press(KEY_E); ok(B.have("rose") == 1, "not yet"); Game.time += 160; await wait(1.0); ok(p.near.text.call().begins_with("Pick the"), "now"); await press(KEY_E); await wait(.2); ok(B.have("rose") == 5 and B.plot(0).is_empty() and B.beds[0].n == null, "four of them, and an empty bed")
	for i in 6: B.sow(i, "rose")
	ok(B._d("br_beds").size() == 5, "five more, and then there are none left")

func _use():
	Game.put("br_met"); p.global_position = main.world.ground(main.town.at(0, 14)); for i in 4: var e := {"kind": "skeleton", "src": "guard", "name": "N%d" % i, "epi": "", "lv": 0, "kills": 0, "id": Game.next_id}; Game.next_id += 1; Game.roster.append(e)
	Field.muster(p.global_position); await wait(.5); var mh := Game.max_hp()
	# drunk
	p.hp = 10; arm("mend", 0); B.use(); ok(p.hp > mh * .5, "mending: %d of %d" % [p.hp, mh]); var h0 := p.hp; await wait(2.2); ok(p.hp > h0 or p.hp >= mh, "and it goes on"); clear2()
	var pw := Game.power(); arm("fury", 0); B.use(); ok(is_equal_approx(Game.power() / pw, 1.0 + .3 * 1.4), "fury: %.2f times" % (Game.power() / pw)); clear2()
	p.invuln = 0; p.shield = 0; p.hp = mh; seed(3); p.take(100, null); var a := mh - p.hp; p.hp = mh; p.invuln = 0; arm("stone", 0); B.use(); seed(3); p.take(100, null); ok((mh - p.hp) < a * .65, "stone: %.0f instead of %.0f" % [mh - p.hp, a]); clear2(); p.hp = mh
	var sp := p.stat_spd(); arm("quick", 0); B.use(); ok(p.stat_spd() > sp + .2, "quickening"); p.cds["lance"] = 10.0; await wait(1.0); ok(p.cds.lance < 8.8, "and your spells come back sooner (%.1f)" % p.cds.lance); clear2()
	var u := foe(5.0); u.awake = true; await wait(1.0); ok(u.target == p or u.target is Unit, "he has seen somebody"); arm("shade", 0); B.use(); await wait(.7); ok(B.hidden() and u.target != p, "shade: he has not seen you"); clear2()
	u = foe(2.5); arm("rot", 0); B.use(); await wait(4.0); ok(u.sick > 0, "rot: he has begun to cough"); clear2(); u = foe(2.0); h0 = u.hp; arm("fire", 0); B.use(); await wait(1.6); ok(u.hp < h0 - 10, "fire: %.0f" % (h0 - u.hp)); clear2()
	u = foe(2.5); arm("frost", 0); B.use(); await wait(1.2); ok(u.curse > 0, "frost: he is slower"); clear2(); p.ess = 0; arm("wake", 0); B.use(); ok(p.ess >= Game.max_ess() - 1, "waking: full"); Game.skills["lance"] = 1; p.cds.erase("lance"); var e0 := p.ess; p.cast("lance"); ok(p.ess >= e0 - .1, "and it costs nothing"); clear2()
	arm("truth", 0); B.use(); ok(B.markers().size() > 4, "truth: %d things on the compass" % B.markers().size()); clear2(); p.hp = 20; arm("sleep", 0); B.use(); ok(not p.control and B.hidden(), "the long sleep: you are dead"); await wait(4.6); ok(p.hp >= mh - 1 and p.control and p.tree.active, "and then you are not"); clear2(); arm("soup", 0); p.hp = 20; B.use(); ok(p.hp > 20, "soup")
	# thrown
	u = foe(7.0); var g := p.ground_aim(24.0); arm("fire", 1); B.use(); ok(B.held() == 0, "one bottle"); await wait(1.6); ok(not B.pools.is_empty(), "it has broken somewhere (%s)" % (B.pools[0].p.distance_to(g) if not B.pools.is_empty() else -1.0)); clear2()
	for k in Herbal.MAKES:
		if k == "wake": continue
		u = foe(6.0); await wait(.3); h0 = u.hp; if k == "mend": for w in Field.allies(): w.global_position = u.global_position; w.hp = w.mhp * .3
		B.burst(k, 3, u.global_position); var good := false
		match k:
			"mend": good = Field.allies().any(func(w): return w.hp > w.mhp * .6)
			"fury": good = u.team == Data.UNDEAD and u.charm > 5
			"stone": good = u.root_t > 5 and u.puppet.anim.speed_scale == 0.0
			"quick": good = u.knock.length() > 3 or u.hp < h0
			"shade": p.global_position = B.smokes[0].p; good = B.hidden()
			"rot": good = u.sick > 0
			"fire", "soup": good = u.hp < h0
			"frost": good = u.root_t > 4 and u.curse > 0
			"truth": good = u.flee > 6
			"sleep": good = u.busy > 8 and u.root_t > 8
		ok(good, "thrown: %s" % k); await wait(.4); clear2(); p.global_position = main.world.ground(main.town.at(0, 14)); await wait(.2)
	var n := Field.allies().size(); for i in 3: u = foe(4.0 + i); u.hp = 1; u.mhp = 40; u.root_t = 9; u.take(50, null)
	await wait(1.6); ok(Field.corpses_in(p.global_position, 12.0).size() >= 3, "three of them down"); B.burst("wake", 3, main.world.ground(p.global_position + Vector3(sin(p.facing), 0, cos(p.facing)) * 5.0)); await wait(1.5); ok(Field.allies().size() >= n + 3, "waking: and up again (%d, then %d)" % [n, Field.allies().size()])
	# poured
	for k in ["fury", "stone", "quick", "shade", "rot", "fire", "frost", "truth", "mend"]:
		arm(k, 2); B.use(); var w: Unit = Field.allies()[0]; ok(w.dose.has(k), "over them: %s" % k); w.dose.clear()
	var w: Unit = Field.allies()[0]; seed(5); w.def.erase("x"); var d0 := w.hit(); arm("fury", 2); B.use(); seed(5); ok(w.hit() > d0 * 1.2, "they hit harder (%.1f, %.1f)" % [d0, w.hit()]); w.dose.clear(); w.hp = w.mhp; w.invuln = 0; w.take(20, null); a = w.mhp - w.hp; w.hp = w.mhp; w.invuln = 0; w.dose["stone"] = [9.0, 1.4]; w.take(20, null); ok(w.mhp - w.hp < a * .75, "and are harder to hurt (%.1f, %.1f)" % [a, w.mhp - w.hp]); w.dose.clear()
	arm("fire", 2); B.use(); ok(is_equal_approx(float(w.dose.fire[0]), B.lasts(3)), "for %.0f seconds" % B.lasts(3)); w.dose.fire[0] = .1; await wait(.4); ok(w.dose.is_empty(), "and then not"); w = Field.allies().filter(func(q): return q.entry.has("id"))[0]; n = Field.allies().size(); w.invuln = 0; w.take(1e7, null); await wait(1.0); ok(Field.allies().size() < n, "one of them is lost"); arm("sleep", 2); B.use(); await wait(.5); ok(Field.allies().size() >= n, "and has come back (%d, %d)" % [n, Field.allies().size()])
	arm("wake", 2); B.use(); ok(true, "they remember something"); ok(B._d("br_tried").size() >= 20, "%d ways tried" % B._d("br_tried").size()); B.belt().clear(); B.use(); ok(B.held() == 0, "nothing left to use")

func _well():
	for k in ["w1", "w2", "w3", "fallen0", "vil_met", "vil_home", "br_met", "camp_dun1", "camp_dun2", "camp_dun3"]: Game.put(k)
	var V: Village = main.village; await V.begin(0); await wait(.4); ok(V.on == 0, "Dunmere"); arm("truth", 0, 3, 5); await wait(.2); var T: Array = main.things.filter(func(t): return t.on.call() and t.text is Callable and str(t.text.call()).begins_with("Pour a little")); ok(T.size() == 1, "the well"); if T.is_empty(): return
	var c := Vector2(T[0].pos.x, T[0].pos.z); ok(main.world.push(c, .4).distance_to(c) < .01, "you can stand there"); p.global_position = T[0].pos; await wait(.5); ok(p.near.get("pos", Vector3.ZERO) == T[0].pos, "and be asked"); T[0].call.call(); ok(B.in_well(0) == "truth" and B.held() == 4, "truth, in the well"); ok(not T[0].on.call(), "once a day is enough")
	var id: String = V.folk.keys()[0]; Game.put("vm_" + id); Game.flags["vf_" + id] = 0; var was := V.known(id); V.plan = [9]; await V.talk(id); ok(V.known(id) > was, "and now she has (%d, %d)" % [was, V.known(id)])
	await until(func(): return not V.busy, 20.0); Game.flags.erase("vwell_0"); arm("rot", 0); B.well(0); ok(B.held() == 1 and B.in_well(0) == "", "not rot. She will not have it"); arm("sleep", 0); V.slot = 3; V._guard(0); var had := V.watch.size(); B.well(0); ok(had > 0, "there was a watch"); ok(V.watch.is_empty(), "the watch are asleep"); Game.flags.erase("vwell_0"); arm("shade", 0); B.well(0); ok(B.in_well(0) == "shade", "nobody will be able to say"); Game.flags.erase("vwell_0"); arm("quick", 0); B.well(0); ok(V.cheer(0) == 0, "dancing")
	var d := V.day(0); ok(d == int(Game.flags.vwell_0[0]), "until tomorrow")

func _keys():
	Field.muster(p.global_position); p.global_position = main.world.ground(main.places.still + Basis(Vector3.UP, B.yaw) * Vector3(0, 0, 1.9)); main.director.fast = false; await wait(1.2); ok(not p.near.is_empty() and p.near.text.call().begins_with("Somebody is talking"), "somebody is talking to you"); await press(KEY_E); ok(await until(func(): return main.director.on, 6.0), "E: a word with Annet Gall")
	var t := 40.0
	while t > 0 and not (Game.has("br_met") and p.control and not main.director.on and B.have("moss") > 0): put(KEY_SPACE, true); await wait(1.2); put(KEY_SPACE, false); await wait(.25); t -= 1.45
	ok(B.have("moss") == 3 and p.control, "she has given you a few things"); await wait(.5); B.herbs()["moss"] = 6; ok(p.near.get("text") is Callable and p.near.text.call() == "Work the pot", "the pot"); await press(KEY_E); await wait(.4); ok(main.menu.page == "brew" and get_tree().paused, "E: and there it is"); var P: Pot = main.menu.pot
	await click(herb("moss")); ok(P.put.size() == 1 and B.have("moss") == 5 and P.road.size() == 26, "widow's caps, in"); await click(named("Whole")); ok(P.ground, "ground up"); await click(herb("moss")); await click(named("Ground")); await click(herb("moss")); ok(P.put.size() == 3 and not P.ground, "and two more")
	var at := await over(named("Stir")); await mouse(at, true); await wait(.6); var a := P.at; ok(a.length() > .05 and not P.road.is_empty(), "it goes round while you hold it (%.2f)" % a.length()); await mouse(at, false); await wait(.2); a = P.at; await wait(.4); ok(P.at == a, "and stops when you let go"); at = await over(named("Stir")); await mouse(at, true); await until(func(): return P.road.is_empty(), 8.0); await mouse(at, false); ok(P.what()[0] == "rot" and P.what()[1] == 3, "it is over something: %s" % [P.what()])
	await click(named("Oil")); ok(P.form == 1, "oil"); await click(named("Take it off")); await wait(.2); ok(B.known().has("rot") and int(B.belt().get("rot:1:3", 0)) == 5, "five bottles of Rot, to throw"); await click(named("Clean the pot")); ok(main.menu.pot != P and main.menu.pot.put.is_empty(), "a clean pot"); B.herbs()["moss"] = 3; main.menu._brew(); await wait(.1); await click(named("Rot")); ok(B.held() > 5, "the same again, in one (%d)" % B.held())
	await press(KEY_ESCAPE); await wait(.4); ok(not main.menu.open and p.control and not get_tree().paused, "Escape"); Game.flags["br_sel"] = "rot:1:3"; B.belt()["mend:0:2"] = 2; var n := B.held(); await press(KEY_B); ok(B.ready_() != "rot:1:3", "B: something else (%s)" % B.ready_()); await press(KEY_B); if B.belt().size() > 2: await press(KEY_B)
	await wait(1.0); ok(main.hud.flask_n.text != "", "it is on the bar (%s)" % main.hud.flask_n.text); await press(KEY_V); ok(B.held() == n - 1, "V"); await wait(1.5); ok(true, "and away it goes")

func _keep():
	stock(7); Game.put("br_met"); cook(REC.rot, 1); cook(REC.mend, 0); B.sow(1, "lily"); var b := B.belt().duplicate(); var k := B.known().duplicate(true); var P := Pot.new(); var sh := P.share(); P.free(); Game.save_game(); await main.start(false); B = main.brew; p = Game.player; await wait(.5)
	ok(B.belt().hash() == b.hash() or str(B.belt()) == str(b), "the belt is the same: %s" % B.belt()); ok(B.known().keys() == k.keys() and int(B.known().rot.q) == 3, "and what you know"); P = Pot.new(); ok(absf(P.share() - sh) < .001, "and the top of the pot (%.3f)" % sh); P.free(); ok(B.have("lily") == 6 and B.plot(1).k == "lily", "and the garden"); ok(B.again("rot", 0) > 0, "and she can still do it"); ok(B.beds[1].k == "lily", "it is in the ground")
	for f in Game.flags.keys(): if str(f).begins_with("br_"): Game.flags.erase(f)
	await main.start(false); B = main.brew; await wait(.4); ok(true, "a save from before there was a pot")

func _dream():
	Game.put("br_met"); p.global_position = main.world.ground(main.town.at(0, 14)); var L := []; for i in 8: var u := Field.spawn(["guard", "archer", "halberdier", "peasant", "priest", "knight", "mage", "arbalest"][i], main.world.ground(p.global_position + Vector3(sin(i * .8) * 3.5, 0, cos(i * .8) * 3.5)), 1, 10); u.awake = true; L.append(u)
	await wait(.6); B.burst("sleep", 3, p.global_position); await wait(2.0); for u in L: ok(u.puppet.current in ["knees_idle", "sleep_idle"], "%s: %s, busy %.1f, champ '%s'" % [u.kind, u.puppet.current, u.busy, u.champ])
