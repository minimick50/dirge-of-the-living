class_name Raid extends Node
## By night, back to somewhere you have already been. The living rebuild. It is the thing you like least about them.

const NEED := 5; const RELIEF := 170.0; const REACH := 66.0
var main: Node; var on := {}; var homes: Array = []

func reset() -> void: on = {}; homes.clear()
func ready_(i: int) -> bool: return Game.has("fallen%d" % i) if i < 5 else Game.has("titan_done")
func rested(i: int) -> bool: return Game.time > float(Game.flags.get("raid_t%d" % i, -1e9)) + 900.0
func night() -> Dictionary: return Atmos.profile(0, {"top": Color(.02, .03, .075), "hor": Color(.13, .15, .26), "cloud": Color(.16, .18, .27), "st": 1.0, "e": .8, "fd": .0034, "fog": Color(.10, .125, .2), "amb": Color(.25, .31, .5)})
func burnt() -> int: return homes.filter(func(h): return h.lit).size()
func foes() -> Array: return on.get("live", []).filter(func(u): return is_instance_valid(u) and not u.dead and not u.gone and u.team == Data.HUMAN)

func begin(i: int) -> void:
	## they were expecting nobody
	main.menu.close(); if not on.is_empty() or main.dying or main.player.dead or main.director.on: return
	if not main.necro.siege.is_empty() or main.boss_live != "" or main.fight_hold > 0: Game.toast.emit("Not while you are fighting", "warn"); return
	var R: Array = Data.RAIDS[i]; var c: Vector3 = main.where(R[0]); main.player.dismount(); main.player.control = false; await main.hud.fade(1, .8).finished; main.stand_down(); main.life.evt = 1e9; on = {"i": i, "at": c, "t": RELIEF, "live": [], "pay": 0, "relief": false}
	main.world.cleanse(c.x, c.z, REACH + 12.0); var L := clampi(Game.level - 1, int(main.world.info.regions[i].lv[0]) + 3, 40); on["lv"] = L; _homes(c)
	var best := c + Vector3(0, 0, 58); var bd := 1e9
	for rd in main.world.info.roads: for q in rd: var d := Vector2(q[0] - c.x, q[1] - c.z).length(); if absf(d - 58.0) < bd and main.world.region_at(q[0], q[1]) == main.world.region_at(c.x, c.z): bd = absf(d - 58.0); best = Vector3(q[0], 0, q[1])
	best = main.world.ground(best); main.player.global_position = best; main.player.yaw = atan2(best.x - c.x, best.z - c.z); main.player.facing = main.player.yaw + PI; Field.rally(); Field.muster(best); main.region = main.world.region_at(best.x, best.z)
	for n in 13: _folk(c, "civ", randf_range(5, 26))
	for l in R[2]: _folk(c, Data.LETTER[l], randf_range(4, 22))
	main.atmos.override = night(); main.atmos.update(best, 1, true); main.player.control = true; main.hud.fade(0, 1.6); main.hud.banner(R[1], "They have built it all again", "Burn %d roofs, and be gone before anybody comes" % NEED, 4.5); main.director.voice("rd_first" if not Game.has("raids") else "rd_start")
func _homes(c: Vector3) -> void:
	## the biggest things that will burn, and a way up to each of them
	homes.clear(); var all := []
	for n in Data.BURNS:
		for t: Transform3D in main.world.spots.get(n, []): var d := Vector2(t.origin.x - c.x, t.origin.z - c.z).length(); if d < 48.0: all.append([Data.BURNS[n][0] - d * .03, t, n])
	all.sort_custom(func(a, b): return a[0] > b[0])
	for q in all.slice(0, 9):
		var B: Array = Data.BURNS[q[2]]; var t: Transform3D = q[1]; var f: Vector3 = t * Vector3(0, 0, B[1]); var s: Vector2 = main.world.settle(Vector2(f.x, f.z), .7); var h := {"at": main.world.at(s.x, s.y), "mid": t, "r": float(B[2]), "top": float(B[3]), "lit": false, "t": 0.0}; homes.append(h); h["thing"] = main.thing(h.at, 3.6, "Set it alight", func(): light(h), func(): return not on.is_empty() and not h.lit, Color(1, .5, .2))
func _folk(c: Vector3, k: String, r: float) -> Unit:
	var a := randf() * TAU; var s: Vector2 = main.world.settle(Vector2(c.x + sin(a) * r, c.z + cos(a) * r), .7); var u := Field.spawn(k, main.world.at(s.x, s.y), Data.HUMAN, int(on.lv), main.village.guest(c, on.live.size()) if k == "civ" else {}); u.rotation.y = randf() * TAU; u.worth = .4; on.live.append(u); return u
func light(h: Dictionary) -> void:
	if h.lit or on.is_empty(): return
	h.lit = true; main.player.act("cast", 1.2); Sfx.at("fire", h.at, 5); Fx.shake(.25); var T: Transform3D = h.mid; var m := T.origin; var r: float = h.r; var top: float = h.top; var n := Node3D.new(); n.add_to_group("state"); main.add_child(n); h["fire"] = n
	for v in [[0, .93, .75, 1.0], [0, .97, 0, 1.25], [0, .93, -.75, 1.0], [.95, .62, .3, .8], [-.95, .6, -.3, .8], [.35, .3, 1.5, .7]]:  # along the ridge, down both sides, and out through the front
		if top < 3.0 and v[1] < .9: continue
		var fl := Fx.flame(m, (1.1 + r * .42) * v[3], n); fl.global_position = T * Vector3(v[0] * r, v[1] * top, v[2] * r)
	var l := OmniLight3D.new(); l.light_color = Color(1, .48, .18); l.light_energy = 7; l.omni_range = 24; n.add_child(l); l.global_position = T * Vector3(0, top * .8, r + 2.2); var k := burnt(); var pay := 25 + 11 * int(on.lv); on.pay += pay; Game.souls += pay; Game.gain(12 + 6 * Game.level); Game.toast.emit("%d of %d roofs   +%d souls" % [k, NEED, pay], "soul"); Game.changed.emit()
	for q in 2 + k / 3: var u := _folk(h.at, "civ" if q == 0 else Data.LETTER[(Data.RAIDS[on.i][2] as String)[randi() % Data.RAIDS[on.i][2].length()]], 3.0); u.awake = true; if u.def.get("civ", false): u.flee = 30.0
	var near := foes().filter(func(u): return u.def.get("civ", false)); if not near.is_empty() and k <= Data.SHOUTS.size(): main.hud.shout(near.pick_random(), Data.SHOUTS[k - 1])
	Field.alert(h.at, 34.0)
	if k == NEED: main.director.voice("rd_win"); Game.toast.emit("That will do. Get out by any road, or stay and see who comes.", "quest")
func update(dt: float) -> void:
	if on.is_empty(): return
	main.patrol = maxf(main.patrol, 20.0); main.life.evt = 1e9; main.atmos.override = night(); var p: Vector3 = main.player.global_position; var c: Vector3 = on.at; var d := Vector2(p.x - c.x, p.z - c.z).length(); on.t -= dt
	if on.t <= 0 and not on.relief: _relief()
	if on.relief and foes().filter(func(u): return u.has_meta("relief")).is_empty(): on.pay += 200 + 40 * int(on.lv); Game.souls += 200 + 40 * int(on.lv); Game.toast.emit("Nobody else is coming.", "soul"); over(true); return
	if d > REACH + 14.0: over(burnt() >= NEED)
func _relief() -> void:
	on.relief = true; main.director.voice("rd_relief"); Sfx.ui("horn", 2); Game.toast.emit("The relief column is here", "warn"); var p: Vector3 = main.player.global_position; var c: Vector3 = on.at; var g := c; var bd := -1.0
	for t in 40: var a := randf() * TAU; var q := c + Vector3(sin(a), 0, cos(a)) * randf_range(48, 58); if main.world.region_at(q.x, q.z) == main.world.region_at(c.x, c.z) and main.world.grad(q.x, q.z).length() < .5 and main.world.h(q.x, q.z) > 1.0 and q.distance_to(p) > bd: bd = q.distance_to(p); g = q
	var n := 0
	for l in "rrkkgcbs" if on.lv >= 12 else "rggggacb":
		var s: Vector2 = main.world.settle(Vector2(g.x + randf_range(-5, 5), g.z + randf_range(-5, 5)), .8); var u := Field.spawn(Data.LETTER[l], main.world.at(s.x, s.y), Data.HUMAN, int(on.lv) + 1); u.route = [p]; u.march = u.def.spd * .8; u.awake = true; u.set_meta("relief", true); on.live.append(u); if n == 0: u.make_elite(Data.person("knight").name, ["swift", "stone"].pick_random())
		n += 1
func over(won: bool) -> void:
	## back to how you left it
	if on.is_empty(): return
	var i: int = on.i; var k := burnt(); var left := foes(); for u in left: u.route = []; u.flee = 40.0
	get_tree().create_timer(5.0, false).timeout.connect(func(): for u in left: if is_instance_valid(u) and not u.dead: u.remove())
	for h in homes: main.things.erase(h["thing"])
	var fires := homes.filter(func(h): return h.has("fire")).map(func(h): return h.fire); get_tree().create_timer(40.0, false).timeout.connect(func(): for f in fires: if is_instance_valid(f): f.queue_free())
	main.world.restain(); main.atmos.override = {}; main.life.evt = randf_range(75, 150); homes.clear(); on = {}; Game.flags["raid_t%d" % i] = Game.time
	if not won: Game.toast.emit("You leave them standing. They will tell everybody.", "quest"); Game.save_game(); return
	Game.flags["raids"] = int(Game.flags.get("raids", 0)) + 1; Game.flags["roofs"] = int(Game.flags.get("roofs", 0)) + k; Game.gain(60 + 30 * Game.level); Game.toast.emit("%s, again.   %d roofs" % [Data.RAIDS[i][1], k], "quest"); Sfx.ui("quest")
	if not Game.has("raid%d" % i): Game.put("raid%d" % i); Game.toast.emit("You bring back their banner.   +1 command", "soul"); Game.changed.emit(); banners()
	Game.save_game()
func banners() -> void:
	## one from each, round the crypt, where you can see them
	for n in get_tree().get_nodes_in_group("banner"): n.queue_free()
	var c: Vector3 = main.where("crypt"); var f: Vector3 = main.where("start") - c; f.y = 0; f = f.normalized(); var k := 0
	for i in 6: if Game.has("raid%d" % i): var x := (k - 2.5) * 2.6; k += 1; var m := Mats.prop("banner_pole"); m.add_to_group("state"); m.add_to_group("banner"); main.add_child(m); var s: Vector3 = c + f * (8.4 - absf(x) * .22) + Vector3(-f.z, 0, f.x) * x; m.global_position = main.world.ground(s); m.rotation.y = atan2(f.x, f.z) + x * .05
func markers() -> Array: return homes.filter(func(h): return not h.lit).map(func(h): return {"pos": h.at, "col": Color(1, .5, .2), "s": 6.0})
