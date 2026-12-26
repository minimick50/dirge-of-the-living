class_name Lake extends Node
## What is in it, what goes across it, and which way the light falls

const FITS := [["sails", "Black Sails", 700, "She is there before you have finished asking. No more watching the crossing, unless something happens on it."], ["lamps", "Dead Men's Lanterns", 900, "At every shore you land on you will be shown what is hidden nearby."], ["guns", "Four Swivels", 1400, "While you fight within sight of her, she fires on them. They are loaded with teeth."], ["head", "A Figurehead", 1000, "She has seen worse. +50 life, +20 essence, and +5% speed, for as long as she is on the front."], ["crew", "A Proper Crew", 1200, "Eight of them, below. Whoever tries to board you meets them first, and two of them will always come ashore with you."]]
var main: Node; var on := ""; var t := 0.0; var free_ := false; var bank := -1; var float_: Node3D; var line: MeshInstance3D; var fish: Array = []; var pull := 0.0; var run_t := 0.0; var gap := 0.0; var full := 10.0; var far_from := Vector3.ZERO; var bits: Array = []; var gun_t := 6.0; var shown := -1; var hold_t := 0.0; var view: Camera3D; var view_t := 0.0

func S() -> Shore: return main.shore
func fit(k: String) -> bool: return Game.has("fit_" + k)
func boon(k: String) -> float: return float({"hp": 50.0, "ess": 20.0, "spd": .05}.get(k, 0.0)) if fit("head") else 0.0
func caught(i := -1) -> int: return Data.CATCH.filter(func(c): return Game.has("ct_" + c[0]) and (i < 0 or c[1] == i)).size()
func place() -> void:
	on = ""; view = null; shown = -1; for m in bits: if is_instance_valid(m): m.queue_free()
	bits = []; float_ = null; line = null
	for i in 7:
		var j: Dictionary = main.world.info.jetties[i]; var q: Vector3 = main.world.at(j.x + j.ux * (j.L - 9.0), j.z + j.uz * (j.L - 9.0)); main.thing(q, 3.4, func(): return "Put a line in" if caught(i) < 3 else "Put a line in   (you have had everything there is here)", func(): cast(i), func(): return on == "" and S().open(i) and Game.step > 1, Color(.5, .8, 1))
	var w: Vector3 = S().spot("harbour", -14, 12); var m := Mats.prop("net_rack"); m.add_to_group("state"); main.add_child(m); m.global_position = w + Vector3(0, 0, 0); m.rotation.y = S().yaw("harbour") + .5; bits.append(m)
	main.thing(w, 3.6, "See to the Halcyon", func(): fitting(), func(): return S().done("harbour") and on == "", Color(.5, .8, 1)); main.thing(S().spot("isle", 0, 4.6), 3.4, "Go up to the light", func(): climb(), func(): return S().done("isle") and on == "", Color(1, .85, .5)); _light()

# ------------------------------------------------------------------ a line in the water
func cast(i: int) -> void:
	if main.fight_hold > 0 or main.player.combat > 0: Game.toast.emit("Not while somebody is trying to kill you", "warn"); return
	bank = i; on = "wait"; main.player.dismount(); main.player.at_game = self; var j: Dictionary = main.world.info.jetties[i]; var u := Vector3(j.ux, 0, j.uz); var p: Player = main.player; p.global_position = main.world.at(j.x + j.ux * (j.L - 7.5), j.z + j.uz * (j.L - 7.5)); p.yaw = atan2(-u.x, -u.z); p.pitch = -.2; p.facing = p.yaw + PI; p.act("bolt", 1.0); Sfx.at("swing", p.global_position, -6)
	var g := randf_range(-.6, .6); full = randf_range(10.0, 13.0); far_from = p.global_position + u * 5.0; float_ = Mats.prop("fx_skull"); float_.scale = Vector3.ONE * .2; main.add_child(float_); bits.append(float_); float_.global_position = Vector3(p.global_position.x, .02, p.global_position.z) + u.rotated(Vector3.UP, g) * (full + 7.0); fish = _which(i); t = randf_range(2.0, 6.0) if not main.auto.has("test") else 1.0; main.hud.meter.show_("...", "Wait for it to go under, and then press E      Space to leave"); if not Game.has("fs_met"): Game.put("fs_met"); main.director.voice("fs1")
func _which(i: int) -> Array:
	## the rare ones are rare, and whatever you have not had yet is a little likelier. Nobody comes when you have had a dozen others
	if i == 6 and not Game.has("ct_nobody") and caught() >= 12: return Data.CATCH.filter(func(c): return c[0] == "nobody")[0]
	var L: Array = Data.CATCH.filter(func(c): return c[1] == i and c[0] != "nobody"); var tot := 0.0; for c in L: tot += _odds(c)
	var r := randf() * tot; for c in L: r -= _odds(c); if r <= 0: return c
	return L[0]
func _odds(c: Array) -> float: return [6.0, 3.0, 1.4][int(c[2])] * (1.0 if Game.has("ct_" + c[0]) else 2.2)
func stop() -> void:
	on = ""; main.hud.meter.visible = false; main.player.at_game = null; for m in [float_, line]: if is_instance_valid(m): m.queue_free()
	float_ = null; line = null
func press() -> bool: return Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("use") or main.player.bot.get("hit", false)
func hauling() -> bool: return Input.is_action_pressed("attack") or Input.is_action_pressed("use") or main.player.bot.get("haul", false)
func hands(_dt: float) -> void: if on in ["wait", "bite", "haul"] and main.player.tap("dodge"): stop()
func _fishing(dt: float) -> void:
	var p: Player = main.player; if p.dead or not is_instance_valid(float_): stop(); return
	var M: Meter = main.hud.meter; var now := Time.get_ticks_msec() * .001; var tip := p.hand() + Vector3(0, .8, 0); if not is_instance_valid(line): line = Fx.beam(tip, float_.global_position, Color(.75, .85, .8), .012, 0)
	Fx.aim_beam(line, tip, float_.global_position); t -= dt
	match on:
		"wait":
			float_.global_position.y = .02 + sin(now * 1.7) * .03; if press(): Game.toast.emit("You have frightened it", "warn"); t = maxf(t, 0.0) + 1.5
			if t <= 0: on = "bite"; t = 1.3; Sfx.at("dash", float_.global_position, 2, .7); Fx.ring(Vector3(float_.global_position.x, .06, float_.global_position.z), 1.6, Color(.7, .85, .9), .7); M.head = "Now"
		"bite":
			float_.global_position.y = -.18; if press(): on = "haul"; pull = .35; gap = full; run_t = randf_range(1.2, 2.4); t = 60.0; hold_t = 0.0; M.show_(["Something small", "Something with opinions", "Something large"][int(fish[2])], "Hold E to haul. Let go when it runs"); M.lo = 0.0; M.hi = .82
			elif t <= 0: Game.toast.emit("It has gone", "warn"); stop()
		"haul":
			var k: float = [.8, 1.05, 1.3][int(fish[2])] * (1.1 if fish[0] == "nobody" else 1.0); run_t -= dt; var runs := run_t < 0; if run_t < -randf_range(.9, 1.3) * k: run_t = randf_range(1.3, 2.9) / k
			if hauling(): pull += dt * (.95 * k if runs else .24 * k); gap -= dt * (1.0 if runs else 2.3)
			else: pull -= dt * .75; gap += dt * (1.2 * k if runs else .12)
			pull = clampf(pull, 0, 1.1); M.v = pull; M.bad = runs; M.far = 1.0 - gap / full; M.foot = "It is running. Let go" if runs else "Hold E to haul"; var d: Vector3 = float_.global_position - p.global_position; d.y = 0; d = d.normalized().rotated(Vector3.UP, sin(now * (3.0 if runs else 1.0)) * dt * .8); var at := p.global_position + d * (gap + 6.5); float_.global_position = Vector3(at.x, -.05, at.z); if runs and randf() < dt * 7.0: Fx.ring(Vector3(at.x, .06, at.z), 1.0, Color(.7, .85, .9), .5)
			hold_t = hold_t + dt if pull > .98 else maxf(0.0, hold_t - dt * 2.0); if hold_t > .4: Game.toast.emit("The line has gone. So has whatever it was", "warn"); Sfx.at("swing", p.global_position, 2, 2.0); stop(); return
			if gap > full * 1.6: Game.toast.emit("It has taken all your line, and is not coming back with it", "warn"); stop(); return
			if gap <= 0: _land()
func _land() -> void:
	var c := fish; var p: Player = main.player; var new_ := not Game.has("ct_" + c[0]); Game.put("ct_" + c[0]); var at := float_.global_position; stop(); Fx.burst(Vector3(at.x, .1, at.z), {"n": 30, "col": Color(.7, .85, .95), "speed": 5.0, "size": .16, "grav": -9.0, "life": .9, "add": false}); Sfx.at("chest" if int(c[2]) > 0 else "devour", p.global_position, -2)
	if int(c[5]) == 1: var n := Mats.prop("bonefish"); main.add_child(n); n.scale = Vector3.ONE * float(c[6]); var a := Vector3(at.x, 0, at.z); var b := p.hand(); var tw := n.create_tween(); tw.tween_method(func(k: float): n.global_position = a.lerp(b, k) + Vector3(0, sin(k * PI) * 2.6, 0); n.rotation = Vector3(k * 9.0, k * 2.0, 0), 0.0, 1.0, .9); tw.tween_callback(func(): Fx.bone(b, 10); n.queue_free())
	var pay := int((14 + 5 * Game.level) * [1.0, 2.2, 5.0][int(c[2])] * (1.0 if new_ else .5)); Game.souls += pay; Game.gain(int(pay * .5)); Game.toast.emit("%s   +%d souls" % [c[3], pay], "quest" if new_ else "soul"); if new_: main.hud.hint("%s\n%s" % [(c[3] as String).to_upper(), c[4]], 9)
	if new_ and c[7] != "": Game.give(c[7])
	if new_ and c[0] == "nobody": main.director.voice("fs3"); Game.points += 1; Game.toast.emit("+1 skill point", "soul")
	elif new_ and caught() == 6: main.director.voice("fs2")
	Game.changed.emit(); Game.save_game()

# ------------------------------------------------------------------ the ship
func fitting() -> void:
	var L := FITS.filter(func(q): return not fit(q[0])); if L.is_empty(): Game.toast.emit("There is nothing left to do to her", "quest"); return
	get_tree().paused = true; var c: int = await main.menu.choose("The Halcyon.   You have %d souls" % Game.souls, L.map(func(q): return "%s   %d souls.   %s" % [q[1], q[2], q[3]]) + ["Leave her as she is"]); get_tree().paused = false; if c >= L.size(): return
	var q: Array = L[c]; if Game.souls < int(q[2]): Game.toast.emit("That is %d souls, and you have %d" % [q[2], Game.souls], "warn"); Sfx.ui("deny", -8); return
	Game.souls -= int(q[2]); Game.put("fit_" + q[0]); Sfx.ui("evolve", -3); Game.toast.emit("%s.   She looks better for it" % q[1], "soul"); if not Game.has("ft_met"): Game.put("ft_met"); main.director.voice("ft1")
	if FITS.all(func(k): return fit(k[0])): S().after("harbour")
	dress(S().ship); Game.changed.emit(); Game.save_game()
func dress(n: Node3D) -> void:
	## everything you have had done to her, on her
	if n == null or not is_instance_valid(n): return
	for c in n.get_children(): if c.has_meta("fit"): c.queue_free()
	var add := func(m: Node3D, p: Vector3, y := 0.0, s := 1.0) -> void: m.set_meta("fit", 1); n.add_child(m); m.position = p; m.rotation.y = y; m.scale = Vector3.ONE * s
	if fit("lamps"): for q in [Vector3(1.9, 3.6, 8.4), Vector3(-1.9, 3.6, 8.4), Vector3(2.2, 4.6, -8.6), Vector3(-2.2, 4.6, -8.6)]: add.call(Mats.prop("fx_lantern"), q, 0.0, 1.7); var l := OmniLight3D.new(); l.light_color = Fx.SOUL; l.light_energy = 1.4; l.omni_range = 7; add.call(l, q)
	if fit("guns"): for q in [Vector3(2.35, 2.6, 3.6), Vector3(2.35, 2.6, -2.4), Vector3(-2.35, 2.6, 3.6), Vector3(-2.35, 2.6, -2.4)]: add.call(Mats.prop("swivel"), q, PI / 2 * signf(q.x), 1.1)
	if fit("head"): add.call(Mats.prop("figurehead"), Vector3(0, 3.2, 12.2), 0.0, 1.7)
	if fit("crew"): for q in [[Vector3(-1.4, 1.62, 5.4), 1.2], [Vector3(1.5, 1.62, .6), -1.4], [Vector3(-1.6, 1.62, -1.0), 2.0]]: var a := Puppet.new(); a.set_meta("fit", 1); n.add_child(a); a.setup("skeleton"); a.position = q[0]; a.rotation.y = q[1]; a.play("idle_guard", randf_range(.8, 1.1), 0)
func _guns(dt: float) -> void:
	## she does not like to be left out
	if not fit("guns") or S().ship == null or not S().ship.visible or main.fight_hold <= 0: return
	gun_t -= dt; if gun_t > 0: return
	gun_t = 3.4; var p: Vector3 = main.player.global_position; var o: Vector3 = S().ship.global_position; if o.distance_to(p) > 95.0: return
	var F := Field.within(p, Data.UNDEAD, 30.0); if F.is_empty(): return
	var u: Node3D = F.pick_random(); var a := o + Vector3(0, 3.4, 0); Sfx.at("explode", o, 0, 1.6); Fx.light(a, Fx.SOUL, 5, .3, 12); var q := u.global_position; Fx.beam(a, q + Vector3.UP, Fx.SOUL, .1, .25); Fx.telegraph(q, 2.6, .45, Fx.SOUL); await get_tree().create_timer(.45, false).timeout; Field.harm(q, Data.UNDEAD, 2.8, 24.0 * Game.power(), Game.player, {"nb": true, "knock": 6.0}); Fx.bone(q + Vector3.UP * .4, 26); Fx.dust(q, 1.4, 10); Sfx.at("slam", q, -2, 1.3)
func ashore(i: int) -> void:
	## what happens when you land
	if fit("crew"): for k in 2: var u := Field.spawn("shade", main.player.global_position + Field.spot(3 + k, main.player.facing), Data.UNDEAD, Game.level); u.life = 90.0; u.def["n"] = "Able Seaman"; u.appear()
	if fit("lamps"):
		shown = main.world.region_at(main.where(Shore.ALL[i]).x, main.where(Shore.ALL[i]).z); for q in main.toil.sites: if q.at.distance_to(main.player.global_position) < 170.0: Game.put("s" + q.id)

# ------------------------------------------------------------------ half way across
func meets(from: int, to: int) -> Array:
	## something, about one time in two, and never the same thing twice running
	if main.auto.has("event"): return [int(main.auto.event), Data.CROSSINGS[int(main.auto.event)]]
	if int(Game.flags.get("sails", 0)) < 2 or randf() > .55: return []
	var L := range(Data.CROSSINGS.size()).filter(func(k): return k != int(Game.flags.get("cross_was", -1)) and not (k == 1 and Game.has("cross_man"))); var k: int = L.pick_random(); Game.flags["cross_was"] = k; return [k, Data.CROSSINGS[k]]
func met(k: int, c: int, to: int) -> int:
	## [which, what you said]. answers where you come ashore
	var lv := Game.level; var p: Player = main.player
	match [k, c]:
		[0, 0]: Game.flags["boarders"] = 1
		[0, 1]: Game.gain(20 + 8 * lv); Game.toast.emit("They go by, close enough to hear. They are arguing about soup", "quest")
		[1, 0]: Game.put("cross_man"); S().serve("skeleton_archer", "Eben, from the boat", "had been out there some time", "", p.global_position + Vector3(2, 0, 0))
		[1, 1]: Game.souls += 40 + 10 * lv; Game.toast.emit("He waves until you cannot see him.   +%d souls" % (40 + 10 * lv), "soul")
		[2, 0]:
			if Game.used() < Game.command(): var q := Data.person("peasant"); var e := {"kind": "drowned", "src": "peasant", "name": q.name, "epi": "answered the bell", "lv": 0, "kills": 8, "id": Game.next_id}; Game.next_id += 1; Game.roster.append(e); Game.raised += 1; Game.toast.emit("%s climbs over the side" % q.name, "soul")
			else: Game.souls += 120 + 14 * lv; Game.toast.emit("+%d souls" % (120 + 14 * lv), "soul")
		[2, 1]: Game.gain(30 + 10 * lv); Game.toast.emit("It rings for a long time after you have gone", "quest")
		[3, 0]: var L := range(6).filter(func(i): return S().open(i) and i != to); if not L.is_empty(): to = L.pick_random(); Game.souls += 160 + 20 * lv; Game.toast.emit("This is not where you were going. There was something floating, though.   +%d souls" % (160 + 20 * lv), "soul")
		[3, 1]: Game.gain(40 + 10 * lv); Game.toast.emit("You come out of it exactly where you meant to", "quest")
		[4, 0]: Game.flags["towed"] = 1; Game.souls += 200 + 26 * lv; Game.toast.emit("It tows you for a mile, and then it lets you have the rope back. There is a chest tied to it.   +%d souls" % (200 + 26 * lv), "soul"); if randf() < .4: var P: Array = Data.ITEMS.keys().filter(func(q): return not q in Game.bag and not q in Data.TOLD and Data.ITEMS[q].q <= 2); if not P.is_empty(): Game.give(P.pick_random())
		[4, 1]: Game.gain(40 + 12 * lv); Game.toast.emit("It goes underneath. It takes a very long time to finish going underneath", "quest")
		[5, 0]: Game.flags["sung"] = Game.time + 240.0; Field.frenzy = 0.0; Game.toast.emit("They know all the verses. Your dead will be the better for it, for a while", "soul")
		[5, 1]: Game.gain(20 + 6 * lv); Game.toast.emit("You can hear them not singing", "quest")
	Game.changed.emit(); return to
func boarders() -> void:
	## they followed you in
	if int(Game.flags.get("boarders", 0)) == 0: return
	Game.flags.erase("boarders"); var p: Vector3 = main.player.global_position; var u := p.normalized(); u.y = 0; var n := 5 if fit("crew") else 8; Game.toast.emit("They have followed you in", "warn"); Sfx.ui("horn", -4)
	for i in n: var s: Vector2 = main.world.settle(Vector2(p.x + u.x * 13.0 + (i - n / 2.0) * 1.7 * u.z, p.z + u.z * 13.0 - (i - n / 2.0) * 1.7 * u.x), .6); var f := Field.spawn(["harpooner", "guard", "archer", "harpooner", "guard", "bearer", "archer", "harpooner"][i], main.world.at(s.x, s.y), Data.HUMAN, maxi(1, Game.level - 1)); f.awake = true; f.target = main.player; f.worth = 1.4
func singing() -> float: return .12 if Game.time < float(Game.flags.get("sung", -1.0)) else 0.0

# ------------------------------------------------------------------ which way the light falls
func lit() -> int: return int(Game.flags.get("beam", -1)) if S().done("isle") else -1
func climb() -> void:
	## you can see everything you have done from up here
	if main.fight_hold > 0: Game.toast.emit("Not while somebody is trying to kill you", "warn"); return
	on = "climb"; var p: Player = main.player; p.dismount(); p.control = false; await main.hud.fade(1, .5).finished; if not Game.has("lt_up"): Game.put("lt_up"); main.director.voice("lt1")
	view = Camera3D.new(); view.fov = 62; view.far = 1500; main.add_child(view); bits.append(view); view.current = true; view_t = randf() * TAU if lit() < 0 else _bearing(lit()); _look(0.0); p.visible = false; main.hud.fade(0, .8); await get_tree().create_timer(1.0, false).timeout
	var L := range(6).filter(func(r): return main.realm.open_(r)); get_tree().paused = false; var c: int = await main.menu.choose("Which way shall it shine?", L.map(func(r): return "%s%s" % [Data.REGIONS[r], "   (it does already)" if r == lit() else ""]) + ["Out over the water, at nobody", "Leave it"])
	if c < L.size(): Game.flags["beam"] = L[c]; S().after("isle"); _light(); Sfx.ui("ward_break", -8); var a := view_t; var b := _bearing(L[c]); var tw := create_tween(); tw.tween_method(func(k: float): view_t = lerp_angle(a, b, k); _look(0.0), 0.0, 1.0, 2.2).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE); await tw.finished; Game.toast.emit("%s is under your light.   The living there are an eighth weaker, and nothing in it is hidden from you" % Data.REGIONS[L[c]], "soul"); await get_tree().create_timer(2.4, false).timeout
	elif c == L.size(): Game.flags["beam"] = -1; _light()
	await main.hud.fade(1, .5).finished; if is_instance_valid(view): view.queue_free()
	view = null; p.cam.current = true; p.visible = true; p.control = true; on = ""; main.capture(true); main.hud.fade(0, .8); Game.changed.emit(); Game.save_game()
func _bearing(r: int) -> float: var a := deg_to_rad(main.world.info.regions[r].ang); return atan2(cos(a), sin(a))
func _look(dt: float) -> void:
	view_t += dt * .06; var o: Vector3 = main.where("isle") + Vector3(0, 41.0, 0); var f := Vector3(sin(view_t), 0, cos(view_t)); view.look_at_from_position(o - f * 9.0 + Vector3(0, 7.0, 0), o + f * 120.0 + Vector3(0, -34.0, 0))
func _light() -> void: S().aim = _bearing(lit()) if lit() >= 0 else INF; S().tint()
func dim(p: Vector3) -> float: return .875 if lit() >= 0 and main.world.region_at(p.x, p.z) == lit() and main.world.under < 0 else 1.0
func markers() -> Array:
	var r := lit(); var p: Vector3 = main.player.global_position; var here: int = main.world.region_at(p.x, p.z); if r != here and shown != here: return []
	return main.world.info.chests.filter(func(c): return not Game.has(c.id) and Vector2(c.x - p.x, c.z - p.z).length() < 150.0).map(func(c): return {"pos": main.world.at(c.x, c.z), "col": Color(1, .92, .6), "s": 4.5})

# ------------------------------------------------------------------ each frame
func update(dt: float) -> void:
	if on in ["wait", "bite", "haul"]: _fishing(dt)
	elif on == "climb" and is_instance_valid(view) and main.menu.page == "choice": _look(dt)
	_guns(dt)
