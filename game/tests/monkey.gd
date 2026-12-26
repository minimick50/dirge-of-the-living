extends Node
# mashes everything at random, everywhere, and expects no script errors
var main: Node; var t0 := 0; var n := {}
func bump(k: String): n[k] = n.get(k, 0) + 1
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; seed(int(main.auto.get("seed", "1"))); t0 = Time.get_ticks_msec(); main.director.fast = true; await main.begin(true); var places: Array = main.places.keys(); Game.level = randi_range(5, 28); Game.points = 40; Game.step = randi_range(2, 16); Game.souls = 9000; main.auto["end"] = str(randi() % 2)
	for k in ["w1", "w2", "w3", "w4", "w6"]: Game.put(k); main.world.remove(k)
	for i in 6: Game.put("ws%d" % i)
	for i in 60: var s: String = Data.SKILLS.keys().pick_random(); if Game.can_learn(s): Game.learn(s)
	for k in ["re0", "st3", "sh3", "re5"]: Game.give(k)
	while (Time.get_ticks_msec() - t0) / 1000.0 < float(main.auto.get("secs", "50")):
		await get_tree().process_frame; var p: Player = Game.player; if p == null or not is_instance_valid(p): continue
		if main.director.on or main.dying or main.state != "play": continue
		p.bot = {"dir": Vector2(randf_range(-1, 1), randf_range(-1, .4))}; p.yaw += randf_range(-.2, .2)
		if randf() < .3: p.bot["attack"] = true
		if randf() < .2: p.bot["slot%d" % randi_range(1, 5)] = true
		if randf() < .15: p.bot["use"] = true
		if randf() > .12: continue
		var a := randi() % 62; var under: bool = main.deep.on or main.deep.busy
		if under and not a in [1, 2, 3, 4, 6, 9, 10, 11, 15, 16, 17, 57, 58, 59, 60, 61, 24, 29, 30, 31, 34, 35, 36, 37, 40]: a = 36
		bump(str(a)); if main.auto.has("trace"): printerr("act ", a, " t ", int(Game.time), " players ", Sfx.get_child_count(), " voice ", Sfx.speaking(), " cur ", Sfx.cur, " loops ", Sfx.loops.keys(), " boss ", main.boss_live, " siege ", main.necro.siege.get("wave", -1))
		match a:
			0: main.menu.close(); p.global_position = main.world.ground(main.where(places.pick_random()) + Vector3(randf_range(-20, 20), 0, randf_range(-20, 20))); bump("moved")
			1: p.dodge()
			2: p.recall(); p.recall_cd = randf() * 3
			3: p.order(["attack", "follow", "hold"].pick_random())
			4: main.menu.book(["skills", "horde", "relics", "journal", "sky", "lands", "deeds", "map"].pick_random()); if randf() < .3 and main.menu.page == "skills": main.menu._click_skill(Data.SKILLS.keys().filter(func(s): return Data.SKILLS[s].t < 3).pick_random())
			5, 6, 7: main.menu.close()
			8: if Game.roster.size() > 0: Field.dismiss(Game.roster.pick_random())
			9: var t: Dictionary = main.nearest_thing(p.global_position); if not t.is_empty(): t.call.call(); bump("things")
			10: p.devour()
			11: if randf() < .15: p.invuln = 0; p.shield = 0; p.take(1e6, Field.nearest(p.global_position, 0, 60)); bump("deaths")
			12: Game.save_game(); if randf() < .1 and not get_tree().paused: await main.begin(false); bump("reloads")
			13: if main.life.ev.is_empty(): main.life._event_new(); bump("events")
			14: Field.spawn(Data.LETTER.values().pick_random(), p.global_position + Vector3(randf_range(-9, 9), 0, randf_range(-9, 9)), 1, Game.level)
			15: for u in Field.foes_of(0).slice(0, 4): u.die([p, null].pick_random())
			16: Game.equip(Game.bag.pick_random())
			17: var s: String = Game.skills.keys().pick_random(); if Data.SKILLS[s].get("act", false): Game.slot(s); p.cds = {}; p.ess = Game.max_ess(); p.cast(s)
			24: p.formation()
			34: p.ride()
			35: var s: String = ["wall", "march", "candle"].pick_random(); Game.skills[s] = 2; p.cds.erase(s); p.ess = 200; p.cast(s)
			36:
				if not under: continue
				var D: Deep = main.deep; if D.rooms.is_empty() or D.busy: continue
				if D.kind == "cellar":
					main.auto["end"] = str(randi() % 2); var near: Array = main.things.filter(func(t): return t.has("deep") and t.on.call()); if near.is_empty(): continue
					if randf() < .75: var t: Dictionary = near.pick_random(); p.global_position = t.pos; t.call.call(); bump("cellar things")
					elif randf() < .3: D.leave(); bump("up")
					continue
				if D.kind == "stacks":
					var K: Stacks = main.stacks; main.auto["end"] = str(randi() % 2); if K.rows.is_empty(): continue
					if randf() < .4: K.turn(K.rows.pick_random())
					elif randf() < .4 and not K.vols.is_empty(): K.take(K.vols.pick_random())
					elif randf() < .3: K.noise(p.global_position, 12.0)
					elif K.vols.size() == 3 and K.found() == 3: K.read()
					elif randf() < .2: D.leave(); bump("up")
					continue
				if D.kind == "nave":
					var N: Nave = main.nave; main.auto["end"] = str(randi() % 2); if N.win.is_empty(): continue
					if randf() < .5: N.smash(N.win.pick_random())
					elif randf() < .3 and N.od and is_instance_valid(N.od) and not N.od.dead: N.od.hp = 5.0; N.od.def.armor = 0; N.od.take(50, p)
					elif randf() < .3: D.leave(); bump("up")
					continue
				var r := randf()
				if r < .4: p.global_position = main.world.ground(D.rooms.pick_random().mid + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)))
				elif r < .55:
					for l in D.lamps: if l.lit: D.dark(l); break
				elif r < .7: D.descend(); bump("down")
				elif r < .76: D.leave(); bump("up")
				elif r < .82 and D.kind == "barrow" and D.goal == "tomb" and not D.gone_down: main.director.sleeper(D.which, D.rooms[1].mid)
				elif r < .9 and D.boss and is_instance_valid(D.boss) and not D.boss.dead: D._wake_boss(); D.boss.hp = 5.0
			37: main.unstick() if under and randf() < .1 else null
			48, 50:
				if under or main.battle.st != Battle.NONE: continue
				var T: Streets = main.streets
				if not T.on:
					Game.put("gate"); for q in ["streets_done", "camp_street1", "camp_street2", "cut0", "cut1", "cut2", "st_door0", "st_door1", "st_door2", "st_door3"]: Game.flags.erase(q)
				p.global_position = T.at(randf_range(8, 84), randf_range(-7, 7)); bump("street")
				if T.on and not T.busy and randf() < .6: T.knock(T.doors.pick_random())
				elif T.on and randf() < .4: T.cut(randi() % 3)
			49:
				if not under and main.life.ev.is_empty(): main.life._event_new(["star", "pedlar", "digging", "bout", "deserter"].pick_random()); bump("met")
				elif main.life.ev.has("asks") and not main.life.ev.asks.is_empty() and not main.life.ev.get("done", false) and not get_tree().paused: main.auto["end"] = str(randi() % 3); (main.life.ev.asks.pick_random().call as Callable).call()
			46, 47:
				if under: continue
				if main.battle.st == Battle.NONE and main.battle.quiet() and not main.battle.busy: Game.put("gate"); main.auto["end"] = str(randi() % 2); main.battle.begin(); bump("battles")
				elif main.battle.st == Battle.DRAWN: main.battle.join()
				elif randf() < .4:
					for u in main.battle.foes(): u.take(1e9, p)
			38: if main.fight_hold <= 0 or randf() < .3: main.fight_hold = 0; main.deep.enter(["stair", "barrow", "echo", "seventh", "nave", "nave", "stacks", "stacks"].pick_random(), randi() % 5, [1, 5, 9].pick_random()); bump("delves")
			40: p.choose(); p.order(["attack", "follow", "hold"].pick_random())
			41, 42:
				var i := randi() % 6; var Y: Stay = main.stay; if get_tree().paused or not Y.folk.has(i) or Y.done(i) > 0 or main.boss_live != "" or not main.raid.on.is_empty(): continue
				if Y.on < 0: main.auto["end"] = str(randi() % 3 if i == 5 else randi() % 2); p.global_position = main.world.ground(Y.folk[i].at + Vector3(2, 0, 1)); await Y.begin(i); bump("asked")
				elif randf() < .4: p.global_position = main.world.ground(Y.markers()[-1].pos) if not Y.markers().is_empty() else p.global_position; bump("nearer")
				elif Y.on == 0: Y.folk[0].k = 10
			43: Game.kills += 60; main.notice.think = 0; main.notice.due = 0; Game.flags["cw_t"] = 0.0
			44: var N: Notice = main.notice; if not get_tree().paused: N.read(N.boards.pick_random()); main.menu.close(); N.tear(N.boards.pick_random())
			45: if main.raid.on.is_empty() and main.necro.siege.is_empty() and main.boss_live == "" and not get_tree().paused: main.menu.close(); await main.raid.begin(randi() % 6); bump("raids")
			57, 58, 59:
				var s: String = Data.PR.keys().pick_random() if a < 59 else ["hand", "rising", "lich"].pick_random(); Game.skills[s] = randi_range(1, 3); if a < 59: Game.practice[s] = [0, Data.PR[s][0], Data.PR[s][1]].pick_random(); Game.forms[s] = randi() % 3
				p.cds.clear(); p.ess = 500; if s == "drain": p.drain(.03)
				else: p.cast(s)
				bump("forms")
			60:
				if randf() < .25: Game.stars.clear()
				else: for c in Data.SKY: if randf() < .3: for i in Data.SKY[c][4].size(): if not "%s:%d" % [c, i] in Game.stars: Game.stars.append("%s:%d" % [c, i])
				main.growth.tally(); main.growth.draw_sky(); bump("skies")
			61: for e in main.growth.waiting(): main.growth.call_(e, main.growth.offer(e).pick_random()); bump("callings")
			51, 52:
				if under or get_tree().paused: continue
				var S: Dictionary = main.toil.sites.pick_random(); if Game.has(S.id) and randf() < .7: Game.flags.erase(S.id)
				p.global_position = main.toil.front(S, 4.0); Field.muster(p.global_position); main.toil.begin(S); bump("jobs")
			53, 54:
				if under or main.fight_hold > 0 and randf() < .7: continue
				var c := randi() % 18; if randf() < .6: Game.flags.erase("cellar%d" % c)
				main.fight_hold = 0; main.auto["end"] = str(randi() % 2); main.deep.enter("cellar", c); bump("cellars")
			55:
				if under or get_tree().paused: continue
				var H: Hunt = main.hunt; main.auto["end"] = str(randi() % 2); Game.put("boss_bram")
				if not H.on: Game.flags.erase("hart_done"); p.global_position = main.world.ground(main.where("lodge") + Vector3(5, 0, 11)); H.begin(); bump("hunts")
				elif is_instance_valid(H.beast) and randf() < .5: H.beast.invuln = 0; H.beast.take(1e9, p); bump("harts")
				elif H.path.size() == 5: p.global_position = main.world.ground(H.path[mini(H.stage(), 4)] + Vector3(6, 0, 0))
			56:
				var r := randi() % 6; Game.put("fallen%d" % r)
				if main.realm.minder(r).is_empty(): main.realm.leave(r, main.realm.fit())
				else: main.realm.recall(r)
			39: Game.put("steed"); p.horse_cd = 0; p.ride()
			25: main.necro.raise_work(Data.WORKS.keys().pick_random()); bump("built")
			26: if randf() < .5: main.necro.bell(); bump("bells")
			27: if not main.necro.siege.is_empty(): main.necro.siege.rest = minf(main.necro.siege.rest, .2)
			28: main.necro.accept(randi() % 3); bump("contracts")
			29: if randf() < .5: Game.put("path", Data.PATHS.keys().pick_random()); p.dress()
			30: main.photo.toggle(); if main.photo.on: main.photo.toggle()
			31: main.menu.call(["necropolis", "contracts", "paths", "altar"].pick_random()); main.menu.close()
			32: if randf() < .06 and not main.dying and not main.director.on and main.boss_live == "": bump("dawns"); await main.dawn_again()
			33: for j in main.necro.jobs(): if j.t == "hunt" and randf() < .3: p.global_position = main.world.at(j.at[0] + 20, j.at[1])
			18: if randf() < .3: main.travel(randi() % 6); bump("travels")
			19: main.menu.altar()
			20: if Game.roster.size() > 0 and not get_tree().paused: main.menu.exalt(Game.roster.pick_random(), 10)
			21: Game.lt_on = Game.lts.slice(0, 2)
			22: main.roam()
			23: main.life._banter(); main.life._murmur()
	print("MONKEY seed ", main.auto.get("seed", "1"), " survived; level ", Game.level, " step ", Game.step, " deaths ", Game.deaths, " raised ", Game.raised, " kills ", Game.kills, " game-time ", int(Game.time), " s  ", {"delves": n.get("delves", 0), "down": n.get("down", 0), "up": n.get("up", 0), "built": n.get("built", 0), "bells": n.get("bells", 0), "contracts": n.get("contracts", 0), "dawns": n.get("dawns", 0), "forms": n.get("forms", 0), "skies": n.get("skies", 0), "callings": n.get("callings", 0), "jobs": n.get("jobs", 0), "cellars": n.get("cellars", 0), "cellar things": n.get("cellar things", 0), "hunts": n.get("hunts", 0), "harts": n.get("harts", 0), "moved": n.get("moved", 0), "things": n.get("things", 0), "events": n.get("events", 0), "reloads": n.get("reloads", 0), "travels": n.get("travels", 0)}); get_tree().quit()
