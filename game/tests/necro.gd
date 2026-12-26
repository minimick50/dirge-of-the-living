extends Node
# buildings, sieges, contracts, paths, new units, formations, photo mode and the second playthrough
var main: Node; var bad := 0
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func clear():
	for u in Field.units.duplicate(): u.remove()
	for c in Field.corpses.duplicate(): c.remove()
func _ready():
	main.director.fast = true; await main.begin(true); var N: Necro = main.necro; var w: World = main.world; var p: Player = Game.player; Game.level = 12; Game.step = 8; Game.put("boss_hale"); Game.put("w1"); Game.put("w2")
	for k in ["w1", "w2"]: w.remove(k)
	p.invuln = 1e9; main.life.evt = 1e9; main.patrol = 1e9; Game.souls = 60000; var part: String = main.auto.get("part", "ab")
	if part.contains("a"): await works(N, w, p)
	if part.contains("b"): await fights(N, w, p)
	print("RESULT failures: ", bad); get_tree().quit()

func works(N: Necro, w: World, p: Player):
	var e0 := Game.ess_regen(); var bld := 0; var wrong := []
	for k in Data.WORKS:
		var q := N.plot(k); p.global_position = w.at(q.x, q.z); var s := w.push(Vector2(q.x, q.z), .45); if w.grad(q.x, q.z).length() > .6 or w.region_at(q.x, q.z) != 0: wrong.append(k)
		for t in 3: var c := N.cost(k); var before := Game.souls; N.raise_work(k); bld += int(Game.nb(k) == t + 1 and Game.souls == before - c)
	ok(bld == 18 and wrong.is_empty(), "six buildings, three tiers each: %d of 18 raised %s" % [bld, wrong]); await wait(2.5); ok(is_equal_approx(Game.ess_regen(), e0 * 1.36), "the Soul Well quickens essence")
	for k in Data.WORKS:
		var q := N.plot(k); var free := 0
		for i in 16: var a := i * TAU / 16; var v := Vector2(q.x + sin(a) * 6.4, q.z + cos(a) * 6.4); free += int(w.push(v, .45).distance_to(v) < .05)
		if free < 8: ok(false, "%s is walled in" % k)
	var x := Game.xp; Game.level = 12; Game.xp = 0; Game.gain(100); ok(Game.xp == 124, "the Scriptorium teaches: 100 becomes %d" % Game.xp); ok(Game.lt_max() == 3 and N.room() == 4, "a third lieutenant, a fourth contract")
	Game.roster.clear(); var n := N.fill(); ok(n > 0 and Game.used() <= Game.command(), "the Charnel Pit fills %d places, %d of %d" % [n, Game.used(), Game.command()]); Game.roster.clear()
	var d0 := Game.max_hp(); Game.give("sh3"); Game.equip("sh3"); var h1 := Game.max_hp(); Game.put("tm_sh3", 3); ok(Game.max_hp() > h1 + 50, "tempered three times: health %d > %d" % [h1, Game.max_hp()])
	Game.lts = ["d_hale", "d_elowen", "d_bram", "d_ysolde"]; Game.lt_on = []; for l in ["d_hale", "d_elowen", "d_bram", "d_ysolde"]: main.lieutenant(l)
	ok(Game.lt_on.size() == 3, "three lieutenants walk: %s" % [Game.lt_on])
	for pg in ["altar", "necropolis", "contracts", "paths"]:
		main.menu.call(pg); for i in 3: await get_tree().process_frame
		var big := Vector2.ZERO
		for c in main.menu.root.find_children("*", "PanelContainer", true, false): big = big.max(c.size)
		ok(big.y < 1060 and big.x < 1900, "page %s fits: %d x %d" % [pg, big.x, big.y])
	main.menu.close()
	# contracts, every kind
	var seen := {}; Game.level = 20; for k in ["w3", "w4", "w6"]: Game.put(k)
	for i in 80:
		var o := N._offer(i % 3); if seen.has(o.t): continue
		seen[o.t] = 1; Game.flags["jobs"] = [o]; var s := Game.souls; clear()
		match o.t:
			"slay": for q in o.n: Field.spawn(o.k, p.global_position + Vector3(4, 0, 0), 1, 5).die(p)
			"land": var c: Vector3 = main.where(["start", "harrow", "stones", "college", "plaza", "titan"][int(o.r)]); for q in o.n: Field.spawn("guard", c, 1, 5).die(p)
			"raise": var src: String = Data.UNITS.keys().filter(func(z): return Data.UNITS[z].get("raise", "") == o.k and not Data.UNITS[z].has("civ"))[0]; for q in o.n: var u := Field.spawn(src, p.global_position + Vector3(4, 0, 0), 1, 5); u.die(p); Field.raise(u, true)
			"hunt": p.global_position = w.at(o.at[0] + 12, o.at[1]); N.think = 0; N.update(.01); var u: Variant = N.elites.get(o.name); ok(u != null and u.elite and u.mhp > Data.hp(o.k, u.lv) * 3 and N.markers().size() == 1, "%s waits in %s with %d health" % [o.name, Data.REGIONS[int(o.r)], u.mhp if u else 0]); if u: u.die(p)
			"siege":
				for q in range(1, int(o.n) + 1): N.siege = {"wave": q, "hp": 50.0, "live": [], "rest": 0.0, "look": 4.0}; N._cleared()
				N.siege = {}
		await wait(.1); ok(N.jobs().is_empty() and Game.souls >= s + int(o.pay), "contract: %s, paid" % o.x); Game.roster.clear()
	ok(seen.size() == 5, "all five kinds of contract turn up"); Game.flags["jobs_done"] = 4; var b := Game.bag.size(); var pt := Game.points; Game.flags["jobs"] = [{"t": "land", "r": 0, "n": 1, "h": 0, "pay": 1, "xp": 1, "x": "x"}]; Field.spawn("guard", main.where("start"), 1, 5).die(p); ok(Game.bag.size() > b or Game.points > pt, "every fifth contract pays in relics")
	for i in 3: N.accept(0)
	ok(N.jobs().size() == 3 and N.offers().size() == 3, "contracts can be taken from the list"); Game.save_game(); Game.load_game(); ok(N.jobs().size() == 3 and Game.nb("hall") == 3 and Game.temper("sh3") == 3, "buildings, tempering and contracts are saved"); Game.flags.erase("jobs"); clear()
	# paths
	Game.level = 25; Game.roster.clear(); Game.lt_on = []; var c0 := Game.command(); Game.put("path", "grave"); ok(Game.command() == c0 + 4, "Gravecaller commands four more"); var g := Field.spawn("guard", p.global_position + Vector3(3, 0, 0), 1, 5); g.die(p); var r := Field.raise(g, true); await wait(.2); ok(r.rank == 1, "and raises them ready for war"); clear(); Game.roster.clear()
	Game.flags.erase("rz_skeleton"); Game.put("path", "soul"); ok(is_equal_approx(Field.raise_cost("skeleton"), 13.0 * .8), "Soulbinder pays less   %.2f kin %d cheap %.2f mass %d" % [Field.raise_cost("skeleton"), Game.kin("skeleton"), Game.boon("cheap"), Game.rank("mass")]); Game.put("path", "bone"); p.invuln = 0; p.shield = 0; p.ward_cd = 0; p.hp = Game.max_hp(); p.control = true; p.take(Game.max_hp() * .85, null); ok(p.shield > 0 and p.hp > 0, "Ossuary Lord's armour rises by itself: %d" % p.shield); p.invuln = 1e9; p.hp = Game.max_hp()

func fights(N: Necro, w: World, p: Player):
	clear(); Game.roster.clear(); Game.level = 14; p.global_position = w.ground(main.where("dunmere") + Vector3(0, 0, 14)); main.camps.clear(); main.life.towns.clear(); await wait(.3); clear()
	# what the new soldiers do
	var at := p.global_position + Vector3(0, 0, -16); var b := Field.spawn("bearer", at, 1, 10); var gd := Field.spawn("guard", at + Vector3(3, 0, 0), 1, 10); await wait(1.4); ok(gd.buff > 0 and is_equal_approx(gd.hit(), gd.dmg * 1.2), "a banner lifts the guard beside it"); clear()
	var fb := Field.spawn("firebrand", at, 1, 10); var sk := Field.spawn("shade", at + Vector3(0, 0, 9), 0, 14); sk.life = 60; sk.mhp = 9e4; sk.hp = 9e4; sk.root_t = 99; fb.awake = true; await wait(6.0); ok(sk.hp < 9e4 - 5, "a firebrand's flask lands: %d damage" % (9e4 - sk.hp)); clear()
	for k in [["bearer", "dirge"], ["firebrand", "plague"], ["templar", "bulwark"]]:
		var u := Field.spawn(k[0], p.global_position + Vector3(4, 0, 0), 1, 10); await wait(.2); u.die(p); await wait(.2); var r := Field.raise(u, true); await wait(.3); ok(r.kind == k[1] and r.puppet.held.size() >= int(k[1] != "plague") and Data.rank_name(r.entry) != "", "%s rises as a %s, health %d" % [Data.UNITS[k[0]].n, r.def.n, r.mhp])
	var pl: Array = Field.allies().filter(func(u): return u.kind == "plague"); var foe := Field.spawn("guard", pl[0].global_position + Vector3(2, 0, 0), 1, 14); foe.root_t = 99; var fh := foe.hp; pl[0].entry = {}; pl[0].die(null); await wait(.2); ok(foe.hp < fh and foe.poison > 0, "a Plague Bearer bursts: %d damage and poison" % (fh - foe.hp))
	var bw: Unit = Field.allies().filter(func(u): return u.kind == "bulwark")[0]; foe = Field.spawn("knight", bw.global_position + Vector3(5, 0, 0), 1, 14); foe.target = p; bw.pulse = 0; bw._pulse(.1); ok(foe.target == bw, "a Bulwark is hard to ignore"); clear(); Game.roster.clear()
	var camps := {}; for c in w.info.camps: for l in main.garrison(c): camps[l] = camps.get(l, 0) + 1
	ok(camps.get("b", 0) > 8 and camps.get("f", 0) > 6 and camps.get("t", 0) > 6 and Array(main.garrison(w.info.camps[0])).size() == 2, "they serve in the garrisons: %s" % camps)
	for f in ["wings", "van", "ring"]:
		Field.form = f; var pts := []; for i in 26: pts.append(Field.spot(i, 0.0))
		var least := 9.0; for i in 26: for j in i: least = minf(least, pts[i].distance_to(pts[j]))
		ok(least > .75 and pts.all(func(q): return q.length() > 1.5), "formation %s: nobody closer than %.1f m" % [f, least])
	Field.form = "wings"; main.photo.toggle(); await get_tree().process_frame; var on: bool = main.photo.on and get_tree().paused and not main.hud.root.visible; main.photo.toggle(); ok(on and not get_tree().paused and main.hud.root.visible and p.cam.current, "photo mode opens and closes")
	# a siege, fought and then lost
	p.global_position = w.ground(N.altar + Vector3(3, 0, 3)); main.fight_hold = 0; Game.flags.erase("siege_best"); N.bell(); ok(not N.siege.is_empty(), "the bell starts a siege"); var stats := []
	for k in range(1, 6):
		N.siege.rest = .05; var t := 0.0; p.global_position = w.ground(N.altar + (Vector3(-90, 0, -40) if k == 1 else Vector3(3, 0, 3)))
		while N.siege.get("rest", 0) > 0 and t < 5: await get_tree().process_frame; t += get_process_delta_time()
		var f := N.foes(); var far := 0.0; for u in f: far = maxf(far, u.global_position.distance_to(N.altar))
		if k == 1:
			t = 0.0
			while N.foes().filter(func(u): return u.global_position.distance_to(N.altar) < 8).size() < 2 and t < 45: await get_tree().process_frame; t += get_process_delta_time()
			ok(t < 45, "they reach the altar in %d s from %d m away" % [t, far]); var h: float = N.siege.hp; await wait(3.0); ok(N.siege.hp < h, "and it burns: %d%%" % N.siege.hp)
		stats.append(f.size()); for u in N.foes(): u.die(p)
		N._siege(.02); await wait(.1); for c in Field.corpses.duplicate(): c.remove()
	ok(stats[4] > stats[0] and int(Game.flags.get("siege_best", 0)) == 5, "waves grow %s, best is remembered" % [stats]); N.siege.rest = .05; await wait(.4); N.siege.hp = .01; for u in N.foes(): u.global_position = N.altar + Vector3(2, 0, 0)
	await wait(.6); ok(N.siege.is_empty(), "the altar goes out and the siege ends"); await wait(7.0); ok(Field.foes_of(0).filter(func(u): return not u.def.has("civ")).size() == 0, "the living go home")
	# and again, stronger
	Game.level = 30; Game.lts = ["d_hale"]; Game.put("nb_well", 2); Game.put("titan_done"); Game.put("fallen0"); Game.roster = [{"kind": "skeleton", "src": "guard", "name": "Ned", "epi": "", "lv": 0, "kills": 9, "id": 77}]; Game.step = Quest.STEPS.size() - 1; await main.dawn_again(); await wait(.5)
	ok(Game.ng() == 1 and Game.step == 0 and Game.level == 30 and Game.nb("well") == 2 and not Game.has("fallen0") and not Game.has("w1") and Game.roster.size() == 1 and Game.maxlv() == 40, "the dawn comes back; you keep what you are"); var g := Field.spawn("guard", main.where("start"), 1, 1); ok(g.lv >= 22, "a level 1 watchman is now level %d" % g.lv); ok(not w.open.has("w1") and main.wards.size() == 5, "the wards are lit again")
