extends "res://tests/bot.gd"
# bosses fought for real: who=nan|captain|cassian|odile gear=1 lv=n n=times clumsy=1 diff=n
var who := ""; var round_ := 0; var began := 0.0; var out_ := false; var won := 0; var hits := {}; var hp0 := 0.0; var saw := ""; var duck := -1.0
func _ready():
	who = main.auto.get("who", "nan"); var L := int(main.auto.get("lv", "9")); main.director.fast = true; Settings.shake = 0; await main.begin(true); p = Game.player; Game.level = L; Game.points = L; Game.step = 8; Game.put("boss_hale"); for k in ["w1", "w2", "w3"]: Game.put(k); main.world.remove(k)
	Game.difficulty = int(main.auto.get("diff", "1")); main.life.evt = 1e9; main.patrol = 1e9; Game.put("nb_pit", 3); for c in main.camps: Game.put("camp_" + c)
	for s in ["blast", "marrow", "legion", "might", "flesh", "drain", "mass", "storm", "curse", "armor", "reap", "well"]: while Game.points > 0 and Game.rank(s) < 3 and Game.learn(s): pass
	if main.auto.has("gear"): for i in ["st4", "sh3", "re5"]: Game.give(i); Game.equip(i)
	Engine.time_scale = 3; again()
func again():
	round_ += 1; Game.flags.erase("tries_" + who); Game.roster.clear(); main.necro.fill(); for r in Game.roster: r.kills = 8
	p.global_position = main.world.ground(main.where(who) + Vector3(5, 0, 2)); Field.muster(p.global_position); p.hp = Game.max_hp(); p.ess = Game.max_ess(); out_ = true; if who == "nan": await main.shore.bout()
	elif who == "odile":
		Game.step = 17; Game.flags.erase("nave_done"); Game.put("nave_met"); main.fight_hold = 0; if main.deep.on: await main.deep.leave()
		p.global_position = main.world.ground(main.where("nave")); await main.deep.enter("nave")
		while main.deep.busy: await get_tree().process_frame
		main.bosses["odile"] = main.nave.od; main.boss_live = "odile"; main.places["odile"] = main.nave.od.global_position
	elif who == "sorrel":
		Game.step = 14; Game.flags.erase("tc_done"); Game.put("tc_q", 5); Game.put("met_sorrel"); main.fight_hold = 0; if main.deep.on: await main.deep.leave()
		p.global_position = main.world.ground(main.where("tallow") + main.tallow.way_ * 8.0); await main.deep.enter("shut", 0, 5)
		while main.deep.busy or main.tallow.boss == null or not main.tallow.boss.active: await get_tree().process_frame
		main.bosses["sorrel"] = main.tallow.boss; main.boss_live = "sorrel"; main.places["sorrel"] = main.tallow.boss.global_position
	else: await main.start_boss(who)
	began = sim; out_ = false
func _process(dt):
	if p == null or not is_instance_valid(p) or out_ or main.director.on: return
	sim += dt; if p.hp < hp0 - 1.0: var bb: Variant = main.bosses.get(who); var kk: String = bb.last if is_instance_valid(bb) else "?"; hits[kk] = int(hits.get(kk, 0) + (hp0 - p.hp) / Game.max_hp() * 100)
	hp0 = p.hp; p.bot.clear(); var b: Variant = main.bosses.get(who)
	if p.dead or main.dying or main.boss_live == "" or sim - began > 240:
		var win: bool = not (p.dead or main.dying) and (not is_instance_valid(b) or b.hp <= 0); won += int(win); if not win: print("      by ", p.how, " (", b.last if is_instance_valid(b) else "-", ")  taken ", hits)
		hits = {}; print("%s level %d round %d: %s after %d s, you at %d%%, them at %d%%, horde %d of %d" % [who, Game.level, round_, "won" if win else "lost", int(sim - began), int(100 * p.hp / Game.max_hp()), int(100 * b.hp / b.mhp) if is_instance_valid(b) else 0, Field.allies().size(), Game.command()])
		if round_ >= int(main.auto.get("n", "3")): out_ = true; print("RESULT won %d of %d" % [won, round_]); get_tree().quit(); return
		out_ = true; await get_tree().create_timer(9.0, false).timeout; for k in ["boss_", "sh_", "met_"]: Game.flags.erase(k + (who if k != "sh_" else {"nan": "fair", "captain": "harbour"}.get(who, who)))
		main.boss_reset(); main.boss_live = ""; again(); return
	if who == "sorrel" and main.tallow.on:
		var C: Array = main.tallow.censers.filter(func(q): return q.lit); C.sort_custom(func(x, y): return x.p.distance_to(p.global_position) < y.p.distance_to(p.global_position))
		if not C.is_empty() and is_instance_valid(b) and not b.acting or not C.is_empty() and randf() < .02:
			look(main.deep.steer(p.global_position, main.deep.near(C[0].p), false) + Vector3.UP * 1.6); p.bot["dir"] = Vector2(0, -1); p.bot["sprint"] = true
			if p.global_position.distance_to(C[0].p) < 2.8: main.tallow.spill(C[0])
			return
	if who == "odile" and main.nave.lit() > 0 and sim - began > 6 + (6 - main.nave.lit()) * 11.0:
		var W: Array = main.nave.win.filter(func(q): return q.lit); W.sort_custom(func(x, y): return x.p.distance_to(p.global_position) < y.p.distance_to(p.global_position)); var q: Dictionary = W[0]; look(main.deep.steer(p.global_position, main.deep.near(q.p), false) + Vector3.UP * 1.6); p.bot["dir"] = Vector2(0, -1); p.bot["sprint"] = true
		if p.global_position.distance_to(q.p) < 3.2: main.nave.smash(q)
		return
	if is_instance_valid(b) and not b.dead:
		var I: Array = main.hall.up_() if main.hall.b == b and (b.shell < .9 or main.hall.mode == "fog") else []; I.sort_custom(func(x, y): return x.flat(p.global_position) < y.flat(p.global_position))
		if b.acting and b.last != saw: saw = b.last; duck = sim + randf_range(.45, .9) if randf() < .5 else -1.0
		if not b.acting: saw = ""
		var hq: Hall = main.hall; var spot := Vector3.INF
		if hq.b == b and hq.mode == "dark": for q in hq.lamps: if q.on and (spot == Vector3.INF or p.global_position.distance_to(q.p) < p.global_position.distance_to(spot)): spot = q.p
		if hq.b == b and b.acting and b.last == "winter" and not hq.ice.is_empty(): var d: Vector3 = hq.ice[0].p - hq.c; d.y = 0; spot = hq.ice[0].p + d.normalized() * 2.6
		if spot != Vector3.INF and p.global_position.distance_to(spot) > (4.0 if hq.mode == "dark" else .8): look(spot + Vector3.UP * 1.6); p.bot["dir"] = Vector2(0, -1); return
		if duck > 0 and sim > duck and p.dodge_cd <= 0: duck = -1.0; p.bot["dir"] = Vector2(1 if randf() < .5 else -1, .2); p.dodge(); return
		if b.reel > .5 and not b.seized:
			look(b.eye()); p.bot["dir"] = Vector2(0, -1) if b.flat(p.global_position) > 4.0 else Vector2.ZERO; p.bot["attack"] = true; if b.flat(p.global_position) < 4.6: b.seize()
		else: fight(b if I.is_empty() or main.auto.has("clumsy") else I[0])
