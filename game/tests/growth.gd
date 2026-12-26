extends Node
# how you grow: practice and circles, the litany, kinship, bonds, callings, stars and what whole figures do, years, a save and an old save, and dawn coming back. part=a|b
var main: Node; var bad := 0; var p: Player; var G: Growth; var W: World
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func foe(d := 6.0, k := "guard", tough := 1.0) -> Unit: var u := Field.spawn(k, W.ground(p.global_position + Vector3(d, 0, 0)), Data.HUMAN, Game.level); u.mhp *= tough; u.hp = u.mhp; return u
func one(k := "skeleton", kills := 0) -> Dictionary: var e := {"kind": k, "src": "guard", "name": "Hob", "epi": "", "lv": 0, "kills": kills, "id": Game.next_id}; Game.next_id += 1; Game.roster.append(e); return e
func clean() -> void:
	for u in Field.units.duplicate(): u.remove()
	for c in Field.corpses.duplicate(): c.remove()
	Game.roster.clear(); await get_tree().process_frame; await get_tree().process_frame
func fill(c: String) -> void:
	for i in Data.SKY[c][4].size(): if not "%s:%d" % [c, i] in Game.stars: Game.stars.append("%s:%d" % [c, i])
	G.tally(); G.draw_sky()
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); p = Game.player; G = main.growth; W = main.world; Game.level = 12; Game.step = 6; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; p.invuln = 1e9; Game.flags["cmd_bonus"] = 40
	for c in main.camps: Game.put("camp_" + c)
	p.global_position = W.ground(main.where("grave") + Vector3(0, 0, 14)); await wait(.4); if str(main.auto.get("part", "a")) == "a": await _a()
	else: await _b()
	print("RESULT failures: ", bad); get_tree().quit()
func _a():
	ok(Game.circle("lance") == 1 and Game.form("lance") == 0 and not G.shape("lance", 1), "a new spell does not listen"); G.practise("lance", Data.PR.lance[0]); ok(Game.circle("lance") == 2, "the second circle"); p.combat = 5; ok(not G.shape("lance", 1), "not in a fight"); p.combat = 0; ok(G.shape("lance", 1) and Game.form("lance") == 1, "three sisters"); ok(G.shape("lance", 2) and Game.form("lance") == 2, "and changed your mind"); G.practise("lance", 500); ok(Game.full("lance"), "the third"); G.practise("storm", 50); ok(int(Game.practice.get("storm", 0)) == 0, "nothing learnt from a spell you have not got")
	var u := foe(5, "guard", 9.0); u.global_position = W.ground(p.global_position + Vector3(0, 0, -5)); u.root_t = 9; p.yaw = 0; p.pitch = -.1; await wait(.1); p.ess = 200; Game.practice["lance"] = 0; p.cast("lance"); await wait(.8); ok(int(Game.practice.lance) == 1, "one hit is one lesson (%d)" % int(Game.practice.lance)); await clean()
	# the litany
	var x0 := Game.xp + Game.level * 100000; for i in 10: foe(3.0 + i * .2).die(p)
	ok(G.chain == 10 and absf(G.bonus() - .36) < .01, "ten names, +%d%%" % int(G.bonus() * 100)); await wait(.2); ok(main.hud.lit.visible and main.hud.lit_n.text == "10", "and they are on the screen"); var s := Game.souls; G.chain_t = .1; await wait(.5); ok(G.chain == 0 and Game.souls > s, "and then it ends, for %d souls" % (Game.souls - s)); ok(Game.xp + Game.level * 100000 > x0, "you learnt something"); await clean()
	# knowing them
	var c0 := Field.raise_cost("zombie"); for i in 3: main.legend.on_raised(Field.conscript(one("zombie"), p.global_position))
	ok(Game.kin("zombie") == 1 and Field.raise_cost("zombie") < c0 * .7, "zombies cost %.0f, and then %.0f" % [c0, Field.raise_cost("zombie")]); Game.flags["rz_zombie"] = 9; var z: Unit = Field.allies()[0]; var h := z.mhp; main.legend.on_raised(z); ok(z.mhp > h * 1.1, "then stronger"); Game.flags["rz_zombie"] = 25; var c := foe(3, "peasant"); c.die(p); await wait(.1); var r := Field.raise(c); ok(Data.tier(r.entry) == 1, "then they get up as %ss" % Data.rank_name(r.entry)); await clean()
	# lieutenants
	Game.lts = ["d_bram"]; Game.lt_on = ["d_bram"]; Field.muster(p.global_position); var b: Unit = Field.allies()[0]; h = b.mhp; b.credit(Data.BOND_AT[0]); ok(G.bond("d_bram") == 1 and b.mhp > h * 1.15, "Thorne is stronger"); var cr := Game.stat("crit"); b.credit(Data.BOND_AT[2]); ok(G.bond("d_bram") == 3 and Game.stat("crit") > cr + .05, "and has taught you something"); Game.lt_on = []; await clean()
	# callings
	for k in Data.CALLS:
		var e := one("skeleton", 24); e["calls"] = []; Field.muster(p.global_position); await wait(.1); var a: Unit = Field.allies()[0]; var d0 := a.dmg; var sp: float = a.def.spd; var o1: Array = G.offer(e); if k == "butcher": ok(o1.size() == 3 and o1 == G.offer(e) and G.owed(e) == 2, "always the same three")
		G.call_(e, k); G.call_(e, k); ok(e.calls == [k] and a.has_call(k) and G.owed(e) == 1, "%s" % Data.CALLS[k][0]); u = foe(1.6, "guard", 8.0)
		match k:
			"butcher": ok(a.dmg > d0 * 1.3, "      hits for %d, was %d" % [a.dmg, d0])
			"unmoved": var q := a.hp; a.take(50, null); ok(q - a.hp < 38, "      fifty is %d" % (q - a.hp))
			"restless": ok(a.def.spd > sp * 1.2, "      quicker")
			"hungry": a.hp = a.mhp * .3; a.target = u; var q := a.hp; a.global_position = u.global_position + Vector3(1.2, 0, 0); a.strike(); ok(a.hp > q, "      mends")
			"volatile": q_(a, u)
			"cold":
				a.target = u; a.global_position = u.global_position + Vector3(1.2, 0, 0); for i in 12: a.strike()
				ok(u.curse > 0, "      slowed")
			"herald": ok(a.def.get("aura", 0.0) > 0, "      lifts the rest")
			"stubborn": a.die(null); await wait(2.2); ok(Field.allies().size() == 1 and Game.roster.size() == 1, "      up again"); Field.allies()[0].die(null); await wait(2.2); ok(Field.allies().is_empty(), "      but not twice")
			"thief": var s0 := Game.souls; u.die(a); var s1 := Game.souls - s0; var v := foe(3); s0 = Game.souls; v.die(p); ok(s1 > (Game.souls - s0) * 2, "      %d souls, not %d" % [s1, Game.souls - s0])
			"shepherd":
				for i in 30: foe(4).die(a)
				ok(Field.allies().size() > 2, "      %d got up" % (Field.allies().size() - 1))
		await clean()
	Game.roster.clear(); var e2 := one("skeleton", 8); Field.muster(p.global_position); ok(G.waiting().size() == 1, "one of them would like to be something"); main.menu.calling(e2); await get_tree().process_frame; ok(main.menu.page == "calling", "and is asked"); main.menu._call(e2, G.offer(e2)[0]); ok(main.menu.page == "horde" and e2.calls.size() == 1, "and answered"); main.menu.close()
func q_(a: Unit, u: Unit) -> void: var h := u.hp; a.global_position = u.global_position + Vector3(1.5, 0, 0); a.die(null); ok(u.hp < h, "      goes off, for %d" % (h - u.hp))
func _b():
	# stars
	ok(G.earned() == 0 and not G.can_light("raven", 0), "nobody has noticed you yet"); for k in ["boss_hale", "boss_elowen", "ch0", "ch1", "ch2", "ch3", "six0", "six1"]: Game.put(k)
	ok(G.earned() == 8, "eight stars"); var cr := Game.stat("crit"); ok(G.light("raven", 2) and Game.stat("crit") > cr, "one lit, anywhere"); ok(not G.can_light("raven", 4) and G.can_light("raven", 1) and not G.light("door", 0), "then only what touches it"); for i in [1, 0, 3, 4, 5]: G.light("raven", i)
	ok(G.whole("raven") and G.spare() == 2, "the ravens are whole"); await wait(.3); ok(G.birds.size() == 2 and is_instance_valid(G.birds[0].n), "and here"); var u := foe(8, "guard", 9.0); p.combat = 5; G.bird_t = 0; p.aim_unit = null; var h := u.hp; for i in 20: p.combat = 5; await wait(.1)
	ok(u.hp < h, "one of them has been at him: %d" % (h - u.hp)); G.forget(); await wait(.3); ok(G.spare() == 8 and G.birds.is_empty(), "let go"); await clean()
	fill("gallows"); u = foe(5); u.hp = u.mhp * .02; await wait(1.8); ok(u.dead, "the gallows (%d of %d, think %.1f, on %s, st %s)" % [u.hp, u.mhp, G.think, main.director.on, main.battle.st]); await clean()
	fill("lantern"); await wait(.3); p.combat = 5; p.hp = 50; await wait(1.0); ok(is_instance_valid(G.lamp) and p.hp > 50.3, "the lantern: life %.1f" % p.hp)
	fill("hand"); G.hand_up = true; var e := one(); one(); Field.muster(p.global_position); await wait(.2); p.combat = 9; Field.allies()[0].die(null); await wait(2.0); ok(Field.allies().size() == 2, "the first to fall gets up"); Field.allies()[0].die(null); await wait(2.0); ok(Field.allies().size() == 1, "the second does not"); await clean()
	var m := Game.lt_max(); fill("crown"); ok(Game.lt_max() == m + 1, "the crown")
	fill("spade"); p.combat = 0; var c := foe(1.5); c.die(p); await wait(.2); p.combat = 0; p.near_corpse = c; p.ess = 3; p.raise_dead(); await wait(.7); ok(Field.allies().size() == 1 and Field.allies()[0].invuln > 2, "the spade: for nothing"); await clean()
	fill("bell"); Game.skills["terror"] = 1; Game.skills["frenzy"] = 1; u = foe(4, "guard", 9.0); var d := p.flat(u.global_position); p.ess = 200; p.cds.clear(); p.cast("frenzy"); var h2 := u.hp; await wait(.6); ok(p.flat(u.global_position) > d + 1.0 and h2 < u.mhp, "the bell: %.1f to %.1f, %d of %d, cd %.1f" % [d, p.flat(u.global_position), u.hp, u.mhp, p.cds.get("frenzy", -1.0)]); await clean()
	fill("serpent"); u = foe(1.0, "guard", 9.0); u.root_t = 9; p.bot = {"dir": Vector2(0, -1)}; p.dodge(); await wait(1.4); p.bot = {}; ok(u.hp < u.mhp and G.trail.size() == 1, "the worm"); await clean()
	ok(G.wholes() >= 4, "enough of them"); fill("door"); u = foe(9, "guard", 20.0); G.door_t = .1; p.combat = 9; await wait(.6); ok(Field.allies().size() == 1 and Field.allies()[0].kind == "oldguard", "the door"); await clean()
	# years
	Game.level = Game.maxlv(); Game.xp = 0; Game.gain(Data.need(Game.level) * 2 + 10); ok(Game.yp == 2 and Game.level == Game.maxlv(), "two years"); h = Game.max_hp(); ok(G.spend("blood") and G.spend("bone") and not G.spend("soul") and Game.max_hp() > h, "spent: life %d, was %d" % [Game.max_hp(), h])
	# saving
	Game.practice["lance"] = 77; Game.forms["lance"] = 2; e = one("skeleton", 24); e["calls"] = ["cold"]; G.offer(e); var of := G.offer(e); Game.save_game(); Game.reset(); ok(Game.stars.is_empty() and Game.form("lance") == 0, "all gone"); Game.load_game(); G.tally(); ok(Game.stars.size() > 40 and Game.form("lance") == 2 and G.year("blood") == 1, "and all back"); ok(G.offer(Game.roster[-1]) == of, "and they have not changed their minds")
	var t := FileAccess.get_file_as_string(Game.SAVE); var j: Dictionary = JSON.parse_string(t); for k in ["practice", "forms", "stars", "years", "yp"]: j.erase(k)
	var f := FileAccess.open(Game.SAVE, FileAccess.WRITE); f.store_string(JSON.stringify(j)); f.close(); Game.load_game(); G.tally(); ok(Game.stars.is_empty() and G.spare() == 8 and Game.circle("lance") == 1, "an older save: %d stars waiting for it" % G.spare())
	var was := G.earned(); await main.dawn_again(); ok(G.earned() == was, "the dawn comes back, and the stars stay: %d" % G.earned()); for q in ["skills", "sky", "horde", "deeds"]: main.menu.book(q); await get_tree().process_frame; ok(main.menu.page == q, q)
	main.menu.close()
