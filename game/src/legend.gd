class_name Legend extends Node
## What is said about you: the ones who put you down, what you have done, and who you have raised.

var main: Node; var think := 0.0; var out := {}; var hunt_t := 180.0
func reset() -> void: out.clear(); hunt_t = 180.0

# ------------------------------------------------------------------ grudges
func grudges() -> Array: return Game.flags.get("grudges", [])
func killed_by(u: Variant, at: Vector3) -> void:
	## whoever kills you is promoted for it, and does not sleep well afterwards
	if not is_instance_valid(u) or not (u is Unit) or u.dead or u.def.get("boss", false) or u.champ != "" or u.def.get("civ", false) or u.def.has("stone") or u.born != Data.HUMAN or u.person.has("job"): return
	var G := grudges(); var nm: String = u.person.name; var g := {}
	for q in G: if q.name == nm: g = q
	if g.is_empty(): g = {"name": nm, "k": u.kind, "n": 0, "gift": Data.TRAITS.keys().pick_random()}; G.append(g)
	g.n = mini(int(g.n) + 1, 4); g["at"] = [at.x, at.z]; g["lv"] = maxi(u.lv, Game.level) + int(g.n) - 1
	if G.size() > 3: out.erase(G[0].name); G.pop_front()
	Game.flags["grudges"] = G; out.erase(nm); hunt_t = randf_range(150, 260); u.remove(); Game.toast.emit("%s will be remembered for this" % nm, "warn")
	if g.n == 1 and G.size() == 1 or not Game.has("gr_met"): Game.put("gr_met"); main.director.voice("gr1")
	else: main.director.voice("gr2")
func _forget(g: Dictionary) -> void: Game.flags["grudges"] = grudges().filter(func(q): return q.name != g.name); out.erase(g.name)
func _stand(g: Dictionary, p: Vector3) -> Unit:
	var s: Vector2 = main.world.settle(Vector2(p.x, p.z), .7); var u := Field.spawn(g.k, main.world.at(s.x, s.y), Data.HUMAN, int(g.lv), {"name": g.name, "epi": "killed you once" if int(g.n) < 2 else "killed you %d times" % int(g.n), "grudge": g.name}); u.make_elite(g.name, g.gift); u.mhp *= .7 + .3 * int(g.n); u.hp = u.mhp; u.hunter = true; out[g.name] = u; return u
func _live(g: Dictionary) -> Unit: var u: Variant = out.get(g.name); return u if u != null and is_instance_valid(u) and not u.gone and not u.dead else null
func _grudges(p: Vector3) -> void:
	for g in grudges():
		var u := _live(g); var at := Vector3(g.at[0], 0, g.at[1])
		if u == null and Vector2(at.x - p.x, at.z - p.z).length() < 74: _stand(g, at)
		elif u and u.global_position.distance_to(p) > 170: u.remove(); out.erase(g.name)
	if hunt_t > 0 or grudges().is_empty() or main.fight_hold > 0 or main.boss_live != "" or not main.necro.siege.is_empty() or not main.life.ev.is_empty(): return
	if main.shore.isle(p) or not main.raid.on.is_empty() or main.battle.st > 0: return
	hunt_t = randf_range(240, 420); var g: Dictionary = grudges().pick_random(); if _live(g): return
	for t in 24:  # they come looking, and they bring friends
		var a := randf() * TAU; var q := p + Vector3(sin(a), 0, cos(a)) * randf_range(46, 58)
		if main.world.region_at(q.x, q.z) != main.world.region_at(p.x, p.z) or main.world.grad(q.x, q.z).length() > .45 or main.world.h(q.x, q.z) < 1.0: continue
		var u := _stand(g, q); u.route = [p]; u.march = u.def.spd * .8; for i in 1 + int(g.n): var s: Vector2 = main.world.settle(Vector2(q.x + randf_range(-4, 4), q.z + randf_range(-4, 4)), .6); var f := Field.spawn(["guard", "archer", "guard", "priest"].pick_random(), main.world.at(s.x, s.y), Data.HUMAN, maxi(1, int(g.lv) - 2)); f.route = [p]; f.march = u.march
		Game.toast.emit("%s has come to finish it" % g.name, "warn"); Sfx.ui("horn", -6); return
func on_died(u: Unit) -> void:
	if not u.person.has("grudge"): return
	for g in grudges():
		if g.name != u.person.grudge: continue
		var pay := (120 + 45 * Game.level) * int(g.n); Game.souls += pay; Game.flags["settled"] = int(Game.flags.get("settled", 0)) + 1; Game.toast.emit("Settled with %s.   +%d souls" % [g.name, pay], "soul"); _forget(g); if not "ch9" in Game.bag: Game.give("ch9")
		return
func markers() -> Array:
	var o := []
	for g in grudges(): var u := _live(g); o.append({"pos": u.global_position if u else main.world.at(g.at[0], g.at[1]), "col": Color(1, .15, .1), "s": 6.0})
	return o

# ------------------------------------------------------------------ deeds
func on_raised(u: Unit) -> void: var k := "rz_" + u.kind; Game.flags[k] = int(Game.flags.get(k, 0)) + 1; main.growth.kinship(u.kind); var c: String = {"crower": "ch36", "lastword": "ch37", "gravebear": "ch38"}.get(u.kind, ""); if c != "" and not c in Game.bag: Game.give(c)
func tally(k: String) -> int:
	match k:
		"raised": return Game.raised
		"kills": return Game.kills
		"works": return Data.WORKS.keys().reduce(func(a, w): return a + Game.nb(w), 0)
		"kinds": return Data.TIERS.keys().filter(func(q): return Game.flags.has("rz_" + q)).size()
		"champions": return Data.CHAMPIONS.keys().filter(func(q): return Game.has(q)).size()
		"echoes": return ["hale", "elowen", "bram", "ysolde", "cassian"].filter(func(q): return Game.has("echo_" + q)).size()
		"letters": return main.life.found()
		"shores": return main.shore.tally()
		"seconds": return main.shore.seconds()
		"vows_kept": return Deep.kept()
		"asleep": return main.town.beds().size()
		"worn": return main.borrow.tally()
		"crypts": return Crypt.count()
		"sky": return main.sky.tally()
		"faces": return Game.bag.filter(func(q): return Data.ITEMS[q].s == "mask").size()
		"tallow": return int(main.tallow.done())
		"br_kinds": return main.brew.known().size()
		"br_ways": return main.brew._d("br_tried").size()
		"br_plants": return main.brew.found().size()
		"v_known": return main.village.all_known()
		"v_mercy": return main.village.mercy()
		"v_taken": return main.village.taken()
		"errands": return main.town.done()
		"callers": return Parish.VISIT.keys().filter(func(q): return Game.has("tw_v_" + q)).size()
		"catch": return main.lake.caught()
		"case": return int(int(Game.flags.get("case_done", 0)) == 1)
		"stayed": return main.stay.tally()
		"notices": return main.notice.torn()
		"scenes": return main.life.seen()
		"six", "rest", "raid": return range(6).filter(func(i): return Game.has(k + str(i))).size()
		"shrines": return range(18).filter(func(i): return Game.has("shrine%d_%d" % [i / 3, i % 3])).size()
		"circles": return Data.PR.keys().filter(func(s): return Game.full(s) and Game.rank(s) > 0).size()
		"figures": return Game.main.growth.wholes()
		"toil": return Game.main.toil.sites.filter(func(S): return Game.has(S.id)).size()
		"whole": return range(6).filter(func(r): return Game.has("realm%d_2" % r)).size()
		"sets": return Data.SETS.keys().filter(func(q): return Game.pieces(q) == 3).size()
	return int(Game.flags.get(k, 0))
func update(dt: float) -> void:
	think -= dt; hunt_t -= dt; if think > 0: return
	think = 1.1; if not main.deep.on: _grudges(main.player.global_position)
	for d in Data.DEEDS:
		if not Game.has("dd_" + d[0]) and tally(d[3]) >= int(d[4]): Game.put("dd_" + d[0]); Game.souls += int(d[5]); Game.toast.emit("Deed:  %s.   +%d souls" % [d[1], d[5]], "quest"); Sfx.ui("quest", -3); return
