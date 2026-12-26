class_name Fair extends Node
## It was going to close. Then you won it

const HOUNDS := [["Nobody's Fault", 2, .30], ["Third Time", 3, .24], ["Bess", 4, .19], ["The Late Edition", 6, .15], ["Mister Fenn's Goose", 9, .12]]
const COMERS := [["Big Tam Arkle", "peasant", "has never once been knocked over"], ["The Quieter Ferrier Twin", "guard", "drew the short straw"], ["Sister Agatha Pruce", "templar", "is here for the prize money"], ["Corporal Dunnock", "halberdier", "read the notice twice"], ["Somebody in a Mask", "knight", "has been here before"]]
const PRIZES := [["balloon", 3, "A balloon", "It has a face. It will come with you."], ["ch24", 8, "", ""], ["sh14", 14, "", ""], ["st13", 20, "", ""], ["point", 10, "A lesson from Nan", "One skill point. She will do it three times, and then she will be bored."]]
var main: Node; var again := -1.0; var on := ""; var t := 0.0; var score := 0; var shots: Array = []; var heads: Array = []; var bits: Array = []; var puck: Node3D; var swings := 0; var got := 0; var dogs: Array = []; var pick := -1; var stake := 0; var blown := -1.0; var man: Unit; var foe: Unit; var crowd: Array = []; var free_ := false; var balloon: Node3D; var entry := {}; var was: Array = []

func S() -> Shore: return main.shore
func at(x: float, z: float) -> Vector3: return S().spot("fair", x, z)
func yaw(d := 0.0) -> float: return S().yaw("fair") + deg_to_rad(d)
func open_() -> bool: return S().done("fair")
func idle_() -> bool: return open_() and on == "" and Game.time > again  # whoever is still tapping E has not asked for another go
func tickets() -> int: return int(Game.flags.get("tickets", 0))
func pay(n: int) -> void: Game.flags["tickets"] = tickets() + n; Game.flags["tickets_all"] = int(Game.flags.get("tickets_all", 0)) + n; Game.toast.emit("+%d ticket%s   (%d)" % [n, "" if n == 1 else "s", tickets()], "quest"); Sfx.ui("bell", -10, 1.6); Game.changed.emit()
func _put(n: String, p: Vector3, y := 0.0, s := 1.0) -> MeshInstance3D: var m := Mats.prop(n); m.add_to_group("state"); main.add_child(m); m.global_transform = Transform3D(Basis(Vector3.UP, y).scaled(Vector3.ONE * s), p); bits.append(m); return m
func _body(k: String, p: Vector3, y: float, clip: String, dead := true) -> Puppet:
	var a := Puppet.new(); a.add_to_group("state"); main.add_child(a); a.setup(k); a.global_position = p; a.rotation.y = y; a.play(clip, randf_range(.8, 1.1), 0); if dead: a.param("undeath", 1.0); a.param("rim", Fx.rim(.15))
	else: a.param("livery", Data.LIVERY[1])
	bits.append(a); return a
func place() -> void:
	on = ""; heads = []; dogs = []; man = null; foe = null; crowd = []; balloon = null; for m in bits: if is_instance_valid(m): m.queue_free()
	bits = []; main.world.remove("fair2"); main.world.open.erase("fair2"); if not open_(): return
	var W: World = main.world; var g := at(-24, 19); _put("gallery", g, yaw(90), 1.0); W.add_box(g.x, g.z, 3.4, 1.8, yaw(90), g.y + 4.0, "fair2"); _body("woman", at(-22.6, 15.2), yaw(90), "idle"); _body("peasant", at(-22.4, 22.6), yaw(100), "talk1")
	var s := at(10, 18); _put("striker", s, yaw(180)); W.add_circle(s.x, s.z, .8, s.y + 6, "fair2"); var pk := lathe_puck(); main.add_child(pk); puck = pk; bits.append(pk); _set_puck(0.0)
	var st := at(17, 19); _put("stall", st, yaw(-90), 1.05); W.add_box(st.x, st.z, 1.6, .8, yaw(-90), st.y + 2, "fair2"); _body("peasant3", at(18.4, 19), yaw(-90), "idle"); for i in 3: var b := _put("ghostballoon", st + Vector3(.5 * i - .5, 3.6 + .3 * (i % 2), .3 * i), i * 1.0, .9); b.set_meta("bob", i * 1.7)
	for x in [-20, 21]: for z in [24.6, 32.6]: var q := at(x, z); _put("racepost", q, yaw(90)); W.add_circle(q.x, q.z, .2, q.y + 3, "fair2")
	for i in 7: _put("bunting", at(-15 + i * 5.5, 22.8), yaw(0))
	for q in [[-20, 17], [-12, 23], [-1, 23], [10, 21], [18, 23], [0, 32], [-14, 33], [14, 33]]: var l := OmniLight3D.new(); l.light_color = Color(1, .72, .4); l.light_energy = 2.2; l.omni_range = 11; l.distance_fade_enabled = true; l.distance_fade_begin = 70; l.add_to_group("state"); main.add_child(l); l.global_position = at(q[0], q[1]) + Vector3(0, 3.4, 0); bits.append(l)
	for i in 9: var q := at([-9, -5, 2, 5, 12, -12, 7, -2, 15][i], [17, 20.6, 20.8, 15.6, 21, 14.4, 21.2, 16, 14.6][i]); _body(["peasant", "woman2", "peasant2", "woman3", "guard_b", "woman", "peasant3", "peasant", "woman2"][i], q, randf() * TAU, ["idle", "talk1", "cheer", "idle", "talk2", "cheer", "idle", "talk1", "idle"][i], i % 3 != 2)
	main.thing(at(-15.5, 19), 3.4, "Knock their heads off   (35 seconds)", func(): shoot(), func(): return idle_(), Color(1, .8, .4)); main.thing(at(10, 16), 3.0, "Ring the bell   (three swings)", func(): strike(), func(): return idle_(), Color(1, .8, .4))
	main.thing(at(-20, 23.4), 3.4, "Back a hound", func(): race(), func(): return idle_(), Color(1, .8, .4)); main.thing(at(0, 11.4), 3.2, func(): return "Put somebody in the ring   (%d of 5 beaten)" % rung() if rung() < 5 else "Put somebody in the ring   (nobody is left who will)", func(): ring(), func(): return idle_() and rung() < 5, Color(1, .8, .4)); main.thing(at(15.2, 19), 2.8, func(): return "Prizes   (you have %d ticket%s)" % [tickets(), "" if tickets() == 1 else "s"], func(): prizes(), func(): return idle_(), Color(1, .8, .4))
func lathe_puck() -> MeshInstance3D: var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(.26, .14, .1); m.mesh = b; var mt := StandardMaterial3D.new(); mt.albedo_color = Color(.9, .2, .1); mt.emission_enabled = true; mt.emission = Color(.8, .15, .05); m.material_override = mt; m.add_to_group("state"); return m
func _set_puck(k: float) -> void: if is_instance_valid(puck): puck.global_transform = Transform3D(Basis(Vector3.UP, yaw(180)), at(10, 18) + Basis(Vector3.UP, yaw(180)) * Vector3(0, .75 + k * 5.9, -.12))
func _meet(k: String) -> void: if not Game.has("fg_" + k): Game.put("fg_" + k); main.director.voice({"open": "fg1", "shoot": "fg2", "strike": "fg3", "race": "fg4", "ring": "fg5"}[k])
func _start(k: String) -> bool:
	if on != "" or main.fight_hold > 0 or main.player.combat > 0: Game.toast.emit("Not while somebody is trying to kill you", "warn"); return false
	on = k; score = 0; t = 0.0; free_ = false; _meet(k); main.player.dismount(); main.player.at_game = self; main.life.evt = maxf(main.life.evt, 60.0); main.patrol = maxf(main.patrol, 60.0); return true
func stop() -> void:
	on = ""; again = Game.time + .9; main.hud.meter.visible = false; main.player.at_game = null; main.player.combat = 0.0; main.fight_hold = 0.0
	for h in heads: if is_instance_valid(h.n): h.n.queue_free()
	if Field.allies().size() < Game.roster.size() and not main.player.dead and is_inside_tree(): Field.muster(main.player.global_position)
	heads = []; shots = []; for d in dogs: if is_instance_valid(d.n): d.n.queue_free()
	dogs = []
func _judge(good: bool) -> void: if not main.director.on: main.director.voice("fg7" if good else "fg6")
func press() -> bool: return Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("use") or main.player.bot.get("hit", false)

# ------------------------------------------------------------------ heads
func shoot() -> void:
	if not _start("shoot"): return
	for u in Field.allies(): u.remove()  # they are waiting by the tent
	var p: Player = main.player; p.global_position = at(-15, 19); p.yaw = atan2(p.global_position.x - at(-24, 19).x, p.global_position.z - at(-24, 19).z); p.pitch = -.04; p.facing = p.yaw + PI; t = 35.0; shots = []; main.hud.meter.show_("Heads", ""); for i in 9: _head(i % 3)
func _head(r: int) -> void:
	var gold := randf() < .16; var n := Mats.prop("fx_skull"); n.add_to_group("state"); main.add_child(n); var k := .5 if not gold else .36; n.scale = Vector3.ONE * k; var l := OmniLight3D.new() if gold else null; if gold: l.light_color = Color(1, .8, .3); l.light_energy = 1.2; l.omni_range = 2.5; n.add_child(l)
	heads.append({"n": n, "r": r, "x": randf_range(-2.8, 2.8), "v": (1.0 if r % 2 else -1.0) * randf_range(.8, 1.5) * (1.7 if gold else 1.0), "gold": gold, "up": 0.0, "k": k})
func _spot(h: Dictionary) -> Vector3: return at(-24, 19) + Basis(Vector3.UP, yaw(90)) * Vector3(h.x, [1.62, 2.57, 3.52][h.r] - (1.0 - h.up) * .7, -1.7 - .35 * h.r)
func _shoot(dt: float) -> void:
	t -= dt
	for h in heads:
		if not is_instance_valid(h.n): continue
		h.x += h.v * dt; if absf(h.x) > 2.95: h.v = -h.v; h.x = clampf(h.x, -2.95, 2.95)
		h.up = minf(h.up + dt * 3.0, 1.0); h.n.global_position = _spot(h); h.n.rotation = Vector3(0, yaw(90) + sin(t * 3.0 + h.x) * .3, 0)
	for q in shots:
		q.t -= dt; if q.t > 0: continue
		var b := {}; var bd := .5
		for h in heads: var v: Vector3 = h.n.global_position - q.o; var d: float = (v - q.f * v.dot(q.f)).length() - h.k * .3; if d < bd and h.up > .5: bd = d; b = h
		if not b.is_empty() and bd < .3:
			heads.erase(b); score += 3 if b.gold else 1; Fx.bone(b.n.global_position, 12); Sfx.at("hit_metal" if b.gold else "crumble", b.n.global_position, 2, 1.3); if b.gold: Fx.burst(b.n.global_position, {"n": 20, "col": Color(1, .8, .3), "speed": 4.0, "size": .16, "grav": -4.0, "life": .8})
			b.n.queue_free(); _head(b.r)
	shots = shots.filter(func(q): return q.t > 0); main.hud.meter.head = "%d head%s" % [score, "" if score == 1 else "s"]; main.hud.meter.foot = "%d seconds      gold ones are worth three      Space to leave" % int(ceil(t))
	if t <= 0:
		var n := range(5).filter(func(i): return score >= [5, 10, 16, 22, 30][i]).size(); var best := int(Game.flags.get("best_heads", 0)); Game.flags["best_heads"] = maxi(best, score); Game.toast.emit("%d heads%s" % [score, ".   Your best yet" if score > best and best > 0 else ""], "quest"); if n > 0: pay(n)
		_judge(n >= 4); stop()

# ------------------------------------------------------------------ the hammer
func strike() -> void:
	if not _start("strike"): return
	swings = 3; got = 0; man = null; var best := 0
	for u in Field.allies(): var w: int = main.toil.worth(u, "strong"); if w > best: best = w; man = u
	for u in Field.allies(): if u != man: u.remove()
	var p: Player = main.player; p.global_position = at(7.4, 15.4); p.yaw = atan2(p.global_position.x - at(10, 18).x, p.global_position.z - at(10, 18).z); p.pitch = .16; if man: man.global_position = at(10.9, 16.7); man.rotation.y = atan2(at(10, 18).x - man.global_position.x, at(10, 18).z - man.global_position.z); man.busy = 999.0; man.puppet.play("idle_heavy", 1.0, .2)
	main.hud.meter.show_("%s has the hammer" % man.entry.name if man else "You will have to do it yourself", "Strike when the needle is in the green      Space to leave"); main.hud.meter.lo = .84; main.hud.meter.hi = .97; t = 0.0; blown = -1.0; score = clampi(best, 0, 5)
func _strike(dt: float) -> void:
	var M: Meter = main.hud.meter
	if blown >= 0:
		blown -= dt; if blown >= 0: return
		if swings > 0: return
		if got > 0: pay(got)
		if man and is_instance_valid(man): man.busy = 0.0
		_judge(got >= 5); stop(); return
	t += dt * (1.5 + .45 * (3 - swings)); M.v = .5 - .5 * cos(t * 2.2); if not press(): return
	var a := clampf(1.0 - maxf(M.lo - M.v, M.v - M.hi) * 2.2, 0, 1) if M.v < M.lo or M.v > M.hi else 1.0; var h := clampf(a * (.86 + .06 * score) * randf_range(.97, 1.03), .05, 1.0) if a < 1.0 else 1.0 if score > 0 else .97 + .05 * randf(); swings -= 1; blown = 2.0
	if man: man.puppet.play("heavy", 1.3, .1, true)
	else: main.player.act("slash1", 1.2)
	await get_tree().create_timer(.42, false).timeout; if on != "strike": return
	Sfx.at("slam", at(10, 18), 3, 1.2); Fx.shake(.25); Fx.dust(at(10, 17.4), .8, 8); var tw := create_tween(); tw.tween_method(_set_puck, 0.0, minf(h, 1.0), .5 * h + .12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD); tw.tween_callback(func():
		if h >= 1.0: got += 2; Sfx.at("bell", at(10, 18), 6, 1.5); Fx.burst(at(10, 18) + Vector3.UP * 7.0, {"n": 40, "col": Color(1, .8, .3), "speed": 6.0, "size": .2, "grav": -5.0, "life": 1.2}); Game.toast.emit("It rings", "quest")
		elif h > .72: got += 1; Game.toast.emit("Very nearly", "quest")
		else: Game.toast.emit("Oh dear", "warn")); tw.tween_method(_set_puck, minf(h, 1.0), 0.0, .7).set_ease(Tween.EASE_IN)

# ------------------------------------------------------------------ the hounds
func race() -> void:
	if not _start("race"): return
	get_tree().paused = true; pick = await main.menu.choose("Who do you fancy?", HOUNDS.map(func(h): return "%s      %d to 1" % [h[0], h[1]]) + ["None of them"]); if pick >= 5: get_tree().paused = false; stop(); return
	var L := [50, 200, 600].filter(func(n): return Game.souls >= n); if L.is_empty(): get_tree().paused = false; Game.toast.emit("You have nothing to put on it", "warn"); stop(); return
	var c: int = await main.menu.choose("How much?", L.map(func(n): return "%d souls" % n) + ["I have thought better of it"]); get_tree().paused = false; if c >= L.size(): stop(); return
	stake = L[c]; Game.souls -= stake; Game.changed.emit(); free_ = true; blown = -1.0; t = -2.4; dogs = []; var r := randf(); var win := 4; for i in 5: r -= HOUNDS[i][2]; if r <= 0: win = i; break
	for i in 5: var a := _body("bone_hound", at(-20, 25.4 + i * 1.55), yaw(90), "idle"); a.param("dye", [Color(1, 1, 1), Color(.7, 1.2, .8), Color(1.3, .8, .6), Color(.8, .9, 1.4), Color(1.4, 1.2, .5)][i]); dogs.append({"n": a, "x": -20.0, "v": 0.0, "g": randf_range(.2, .6), "k": 7.3 + (.55 if i == win else randf_range(-.5, .15)), "i": i})
	main.hud.meter.show_(HOUNDS[pick][0], "Press E to whistle, once. Not too early"); Sfx.at("horn", at(-20, 28), 0, 1.3)
func _race(dt: float) -> void:
	t += dt; blown -= dt if blown > 0 else 0.0
	if t < 0: main.hud.meter.head = "%s   %d" % [HOUNDS[pick][0], int(ceil(-t))]; return
	var done_ := {}
	for d in dogs:
		d.g -= dt; if d.g <= 0: d.g = randf_range(.3, .9); d["sp"] = d.k * randf_range(.82, 1.2)
		var sp: float = d.get("sp", d.k); if d.i == pick and Game.time < float(d.get("up", -1.0)): sp *= 1.32
		elif d.i == pick and Game.time < float(d.get("low", -1.0)): sp *= .86
		d.v = lerpf(d.v, sp, 1.0 - exp(-dt * 2.4)); d.x += d.v * dt; d.n.global_position = at(d.x, 25.4 + d.i * 1.55); d.n.play("run", d.v / 6.2, .2); if d.x >= 21.0 and done_.is_empty() or not done_.is_empty() and d.x > done_.x: done_ = d
	var O := dogs.duplicate(); O.sort_custom(func(a, b): return a.x > b.x); main.hud.meter.head = "%s is %s" % [HOUNDS[pick][0], ["first", "second", "third", "fourth", "last"][O.find(O.filter(func(d): return d.i == pick)[0])]]; main.hud.meter.far = (O[0].x + 20.0) / 41.0
	if done_.is_empty() or done_.x < 21.0: return
	var w: int = done_.i; Sfx.at("bell", at(21, 28), 3, 1.4)
	if w == pick: var n: int = stake * (int(HOUNDS[w][1]) + 1); Game.souls += n; Game.toast.emit("%s wins.   +%d souls" % [HOUNDS[w][0], n], "soul"); pay(2); Game.flags["races"] = int(Game.flags.get("races", 0)) + 1; _judge(true)
	else: Game.toast.emit("%s wins. You had %s" % [HOUNDS[w][0], HOUNDS[pick][0]], "warn")
	Game.changed.emit(); stop()
func _whistle() -> void:
	for d in dogs:
		if d.i == pick and not d.has("up") and t > 0: d["up"] = Game.time + 1.5; d["low"] = Game.time + 3.6; Sfx.at("whine", main.player.global_position, 2, 2.2); Fx.soul(d.n.global_position + Vector3.UP * .6, 14); main.hud.meter.foot = "Good dog"

# ------------------------------------------------------------------ the ring
func rung() -> int: return int(Game.flags.get("ring_n", 0))
func ring() -> void:
	var L := Game.roster.filter(func(e): return e.kind != "bone_hound"); L.sort_custom(func(a, b): return Data.done(a) > Data.done(b)); L = L.slice(0, 6); if L.is_empty(): Game.toast.emit("You have nobody to put in it", "warn"); return
	if not _start("ring"): return
	var C: Array = COMERS[rung()]; get_tree().paused = true; var c: int = await main.menu.choose("%s, who %s.   Who will you send?" % [C[0], C[2]], L.map(func(e): return "%s, %s   (%d killed)" % [e.name, Data.rank_name(e).to_lower(), int(e.kills)]) + ["Nobody"]); get_tree().paused = false; if c >= L.size(): stop(); return
	entry = L[c]; free_ = true; for u in Field.allies(): u.remove()
	var o := at(0, 3)
	for i in 16:
		var g := i * TAU / 16 + .2; var s: Vector2 = main.world.settle(Vector2(o.x + sin(g) * 9.2, o.z + cos(g) * 9.2), .5); var q := _body(["peasant", "woman", "peasant2", "skeleton", "woman3", "guard_c"][i % 6], main.world.at(s.x, s.y), atan2(o.x - s.x, o.z - s.y), "cheer" if i % 2 else "idle", i % 4 != 1); crowd.append(q)
	man = Field.conscript(entry, at(-3.4, 3)); foe = Field.spawn(C[1], at(3.4, 3), Data.HUMAN, maxi(8, Game.level - 2 + rung() / 2), {"name": C[0], "epi": C[2], "kills": 8}); foe.mhp *= [1.6, 1.3, .55, .7, .9][rung()]; foe.hp = foe.mhp; if rung() == 4: foe.make_elite(C[0], "swift")
	for u in [man, foe]: u.root_t = 1.8; u.awake = true
	man.target = foe; foe.target = man; man.sport = true; foe.hunter = false; t = 0.0; main.hud.meter.show_("%s  and  %s" % [entry.name, C[0]], "You may only watch"); Sfx.at("horn", o, 0, 1.2); main.fight_hold = 0.0
func _ring(dt: float) -> void:
	t += dt; var o := at(0, 3); var a: bool = is_instance_valid(man) and not man.dead and man.hp > 1.0; var b: bool = is_instance_valid(foe) and not foe.dead
	if a and b and t < 80.0:
		for u in [man, foe]: var v := Vector2(u.global_position.x - o.x, u.global_position.z - o.z); if v.length() > 6.6: v = v.normalized() * 6.6; u.global_position = main.world.at(o.x + v.x, o.z + v.y)
		man.target = foe; foe.target = man; man.awake = true; main.hud.meter.lo = 0.0; main.hud.meter.hi = clampf(man.hp / man.mhp, 0, 1); main.hud.meter.v = clampf(foe.hp / foe.mhp, 0, 1); main.hud.meter.foot = "green: how much is left of %s      needle: how much is left of the other" % entry.name; return
	on = "over"; for q in crowd: if is_instance_valid(q): q.play("cheer", randf_range(.9, 1.2), .2)
	if a and not b:
		Game.flags["ring_n"] = rung() + 1; entry["seen"] = int(entry.get("seen", 0)) + 4; Game.toast.emit("%s wins" % entry.name, "soul"); pay(2 + rung()); Game.souls += 120 * rung(); Game.toast.emit("+%d souls" % (120 * rung()), "soul"); _judge(true)
		if rung() >= 5: main.shore.after("fair")
	else: Game.toast.emit("%s will be all right. Somebody is looking for the arm" % entry.name if not a else "They have both had enough", "warn"); if b: foe.flee = 30.0; foe.puppet.play("cheer", 1.0, .2)
	await get_tree().create_timer(3.0, false).timeout; for q in crowd: if is_instance_valid(q): q.queue_free()
	crowd = []; if is_instance_valid(foe) and not foe.dead: foe.remove()
	stop()

# ------------------------------------------------------------------ the prizes
func prizes() -> void:
	get_tree().paused = true; var L := PRIZES.filter(func(q): return not (q[0] == "balloon" and Game.has("balloon")) and not q[0] in Game.bag and not (q[0] == "point" and int(Game.flags.get("nan_points", 0)) >= 3)); var c: int = await main.menu.choose("You have %d ticket%s" % [tickets(), "" if tickets() == 1 else "s"], L.map(func(q): return "%s   %d tickets.   %s" % [q[2] if q[2] != "" else Data.ITEMS[q[0]].n, q[1], q[3] if q[3] != "" else Data.ITEMS[q[0]].d]) + ["Only looking"]); get_tree().paused = false; if c >= L.size(): return
	var q: Array = L[c]; if tickets() < int(q[1]): Game.toast.emit("That is %d tickets, and you have %d" % [q[1], tickets()], "warn"); Sfx.ui("deny", -8); return
	Game.flags["tickets"] = tickets() - int(q[1]); Sfx.ui("chest", -4)
	match q[0]:
		"balloon": Game.put("balloon"); Game.toast.emit("It is yours. It seems pleased", "soul")
		"point": Game.points += 1; Game.flags["nan_points"] = int(Game.flags.get("nan_points", 0)) + 1; Game.toast.emit("+1 skill point", "soul")
		_: Game.give(q[0])
	Game.changed.emit(); Game.save_game()

# ------------------------------------------------------------------ each frame
func hands(_dt: float) -> void:
	## what the player's hands are doing while this is on
	var p: Player = main.player
	if on == "shoot" and (p.key("attack") or p.bot.get("hit", false)) and p.act_t < .3: var L := 9.5; p.bolt(); shots.append({"o": p.cam.global_position if not p.bot.has("ray") else p.bot.ray[0], "f": -p.cam.global_basis.z if not p.bot.has("ray") else p.bot.ray[1], "t": .2 + L / 27.0})
	elif on == "race" and press(): _whistle()
	if on in ["shoot", "strike"] and p.tap("dodge"):
		if man and is_instance_valid(man): man.busy = 0.0
		stop()
func update(dt: float) -> void:
	var now := Time.get_ticks_msec() * .001; for b in bits: if is_instance_valid(b) and b.has_meta("bob"): b.position.y += sin(now * 1.3 + float(b.get_meta("bob"))) * dt * .12
	_float(dt, now)
	match on:
		"": if S().here == "fair" and open_() and not Game.has("fg_open") and not main.director.on and main.fight_hold <= 0: _meet("open"); main.hud.hint("The fair is yours, and it is still going. Shoot at the rail, ring the bell, back a hound, or put one of your dead in the ring. Tickets buy things at the stall.", 11)
		"shoot": _shoot(dt)
		"strike": _strike(dt)
		"race": _race(dt)
		"ring": _ring(dt)
	if on != "" and on != "ring" and on != "over" and main.player.dead: stop()
func _float(dt: float, now: float) -> void:
	## the balloon you won
	if not Game.has("balloon") or main.deep.on and main.deep.kind == "stacks":
		if is_instance_valid(balloon): balloon.queue_free()
		balloon = null; return
	var p: Player = main.player; if not is_instance_valid(balloon): balloon = Mats.prop("ghostballoon"); balloon.add_to_group("state"); main.add_child(balloon); balloon.global_position = p.global_position + Vector3.UP * 3.0
	var to := p.global_position + Vector3(sin(p.facing + 2.6) * .8, 3.3 + sin(now * 1.1) * .1, cos(p.facing + 2.6) * .8); balloon.global_position = balloon.global_position.lerp(to, 1.0 - exp(-dt * 2.2)) if balloon.global_position.distance_to(to) < 30 else to; var v := to - balloon.global_position; balloon.rotation = Vector3(clampf(v.z * .25, -.5, .5), lerp_angle(balloon.rotation.y, atan2(p.cam.global_position.x - balloon.global_position.x, p.cam.global_position.z - balloon.global_position.z), 1.0 - exp(-dt * 2.0)), clampf(-v.x * .25, -.5, .5))
