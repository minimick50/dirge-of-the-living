extends Node
# the lake: a line in the water at every landing by somebody who knows how and somebody who does not, the ship's fittings, every crossing both ways, the lamp, and a save. part=a|b
var main: Node; var bad := 0; var p: Player; var L: Lake; var W: World; var S: Shore
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t).timeout
func near(words: String, at: Vector3) -> Dictionary:
	p.global_position = at; await wait(.15); var t: Dictionary = main.nearest_thing(p.global_position); var s: String = "" if t.is_empty() else (t.text.call() if t.text is Callable else t.text)
	if not s.begins_with(words): ok(false, "found '%s', wanted '%s' (on '%s', %.1f off, step %d)" % [s, words, L.on, p.global_position.distance_to(at), Game.step]); return {}
	return t
func landing(i: int) -> Vector3: var j: Dictionary = W.info.jetties[i]; return W.at(j.x + j.ux * (j.L - 9.0), j.z + j.uz * (j.L - 9.0))
func play(good: bool) -> float:
	var t := 0.0
	while L.on != "" and t < 80:
		match L.on:
			"bite": p.bot = {"hit": true}
			"haul": p.bot = {"haul": (not main.hud.meter.bad and L.pull < .7) if good else true}
			_: p.bot = {}
		await get_tree().process_frame; t += get_process_delta_time()
	p.bot = {}; return t
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); p = Game.player; L = main.lake; W = main.world; S = main.shore; Game.level = 26; Game.step = 9; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; p.invuln = 1e9; Game.souls = 20000
	for k in ["w1", "w2", "w3", "w4", "w6", "wd_told", "hh_told"]: Game.put(k); W.remove(k)
	for c in main.camps: Game.put("camp_" + c)
	for c in Data.CHAMPIONS: Game.put(c)
	if str(main.auto.get("part", "a")) == "a": await _a()
	else: await _b()
	print("RESULT failures: ", bad); get_tree().quit()
func _a():
	ok(Data.CATCH.size() == 21 and range(7).all(func(i): return Data.CATCH.filter(func(c): return c[1] == i).size() == 3), "three things at each of seven"); var tot := 0.0; var n := 0; var got := 0
	for i in 7:
		for k in 3:
			var th := await near("Put a line in", landing(i)); if th.is_empty(): break
			th.call.call(); if k == 0 and i == 0: ok(p.at_game == L and L.on == "wait" and is_instance_valid(L.float_), "a line in the water")
			var s0 := Game.souls; tot += await play(true); n += 1; got += int(Game.souls > s0); await wait(.1)
	ok(got >= 17, "%d landed of %d, %.0f seconds each, %d different" % [got, n, tot / n, L.caught()]); var lost := 0
	for k in 4:
		var th := await near("Put a line in", landing(2)); if th.is_empty(): break
		th.call.call(); var s0 := Game.souls; await play(false); lost += int(Game.souls == s0); await wait(.1)
	ok(lost >= 3, "hauling all the time loses it, %d of 4" % lost); var h := L.caught(); for c in Data.CATCH: if c[0] != "nobody": Game.put("ct_" + c[0])
	Game.flags.erase("ct_nobody"); ok(L._which(6)[0] == "nobody", "and then somebody comes to see who you are"); var tries := 0
	while not Game.has("ct_nobody") and tries < 6:
		var th := await near("Put a line in", landing(6)); tries += 1; if th.is_empty(): continue
		th.call.call(); await play(true); await wait(.1)
	ok(Game.has("ct_nobody") and "ch27" in Game.bag, "Old Nobody, at try %d" % tries); var th2 := await near("Put a line in   (you", landing(3)); ok(not th2.is_empty(), "nothing new here"); th2.call.call(); await wait(.2); L.stop(); ok(L.on == "" and p.at_game == null, "you can stop")
func _b():
	Game.put("sh_harbour"); S.place(); L.place(); await wait(.2)
	for k in 5:
		var th := await near("See to", S.spot("harbour", -14, 12)); if th.is_empty(): break
		main.auto["end"] = "0"; await th.call.call(); await wait(.1)
	ok(Lake.FITS.all(func(q): return L.fit(q[0])) and Game.stat("hp") >= 50, "everything done to her"); S.place_ship(); p.global_position = S.quay(3); S.berth = -1; S._moor(p.global_position); await wait(.2); ok(is_instance_valid(S.ship) and S.ship.get_children().filter(func(c): return c.has_meta("fit")).size() > 10, "and it shows")
	main.fight_hold = 5.0; var u := Field.spawn("guard", p.global_position + p.global_position.normalized() * 12.0, Data.HUMAN, 26); u.mhp *= 40; u.hp = u.mhp; L.gun_t = 0.0; for i in 30: main.fight_hold = 5.0; await wait(.1)
	ok(u.hp < u.mhp, "she fires: %d" % (u.mhp - u.hp)); u.remove(); main.fight_hold = 0
	for k in Data.CROSSINGS.size():
		for c in 2:
			main.auto["event"] = str(k); main.auto["end"] = str(c); var s0 := Game.souls; var x0 := Game.xp + Game.level * 100000 + Game.yp * 10000; var r0 := Game.roster.size(); main.fight_hold = 0; p.combat = 0; await S.sail(3, 0); await wait(.3); var foes: int = Field.foes_of(0).size(); var at := range(7).filter(func(i): return S.quay(i).distance_to(p.global_position) < 6.0)
			ok(p.control and not main.director.on and not at.is_empty() and (foes > 0) == (k == 0 and c == 0) and (Game.souls != s0 or Game.xp + Game.level * 100000 + Game.yp * 10000 != x0 or Game.roster.size() > r0 or foes > 0 or k == 5), "%s: %s, came in at %s" % [Data.CROSSINGS[k][2], (Data.CROSSINGS[k][1][c] as String).left(22), Shore.ALL[at[0]] if not at.is_empty() else "?"])
			for f in Field.foes_of(0).duplicate(): f.remove()
	main.auto.erase("event"); Game.flags["sails"] = 0; await S.sail(0, 3); await wait(.2); ok(S.quay(3).distance_to(p.global_position) < 6.0 and p.control, "and with black sails she is simply there")
	# the lamp
	Game.put("sh_isle"); Game.put("sh_dark"); S.place(); L.place(); ok(not S.light.visible, "the lamp is out"); var th := await near("Go up", S.spot("isle", 0, 4.6)); main.auto["end"] = "2"
	var tt := 0.0
	if not th.is_empty(): th.call.call(); await wait(1.0)
	while L.on != "" and tt < 20: await wait(.2); tt += .2
	ok(L.lit() == 2 and S.light.visible and S.aim != INF and p.control and p.visible, "Blackpine is under it")
	var q: Vector3 = main.where("lodge"); var a := Field.spawn("guard", q + Vector3(9, 0, 9), Data.HUMAN, 20); var b := Field.spawn("guard", main.where("harrow") + Vector3(9, 0, 9), Data.HUMAN, 20); ok(a.mhp < b.mhp * .9 and a.dmg < b.dmg * .9, "a soldier there has %d, and one in Harrowfield %d" % [a.mhp, b.mhp]); a.remove(); b.remove(); p.global_position = W.ground(q + Vector3(5, 0, 9)); ok(L.markers().size() > 0 or W.info.chests.all(func(c): return Vector2(c.x - q.x, c.z - q.z).length() > 150), "and the chests show")
	Game.save_game(); Game.flags.erase("beam"); Game.load_game(); ok(L.lit() == 2 and L.fit("guns"), "the save remembers")
