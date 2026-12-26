extends "res://tests/bot.gd"
# fights its way down for real: kind=stair|barrow|echo i=n floor=n lv=n floors=n clumsy=1
var D: Deep; var over_ := false; var at_floor := 0; var t1 := 0.0; var low := 1.0; var n_ := 0; var way := PackedInt32Array(); var way_to := -1; var stuck_ := 0.0; var was := Vector3.ZERO; var idle_ := 0.0; var tag := ""
func _ready():
	var L := int(main.auto.get("lv", "14")); main.director.fast = true; Settings.shake = 0; await main.begin(true); p = Game.player; D = main.deep; Game.level = L; Game.points = L; Game.step = 8; Game.put("boss_hale"); Game.difficulty = int(main.auto.get("diff", "1")); main.life.evt = 1e9; main.patrol = 1e9; Game.put("nb_pit", 3)
	for s in ["blast", "marrow", "legion", "might", "flesh", "drain", "mass", "storm", "curse", "armor", "reap", "well"]: while Game.points > 0 and Game.rank(s) < 3 and Game.learn(s): pass
	main.necro.fill(); for r in Game.roster: r.kills = 8
	if main.auto.get("kind", "stair") == "barrow": p.global_position = main.world.ground(main.where("barrow" + main.auto.get("i", "0")))
	p.hp = Game.max_hp(); p.ess = Game.max_ess(); Engine.time_scale = 3; D.enter(main.auto.get("kind", "stair"), int(main.auto.get("i", "0")), int(main.auto.get("floor", "1")))
func toward(v: Vector3):
	## one step along the shortest way there
	var a := D.cell(p.global_position); var b := D.cell(v)
	if b != way_to:
		way_to = b; way.resize(Deep.NC * Deep.NC); way.fill(Deep.INF_); way[b] = 0; var q := [b]; var h := 0; if D.walk[b] == 0: for k in way.size(): if D.walk[k] and D.spot(k).distance_to(v) < 4.4: way[k] = 1; q.append(k)
		while h < q.size(): var k: int = q[h]; h += 1; for s in [-1, 1, -Deep.NC, Deep.NC]: var m: int = k + s; if m >= 0 and m < way.size() and D.walk[m] and way[m] == Deep.INF_ and absi(m % Deep.NC - k % Deep.NC) < 2: way[m] = way[k] + 1; q.append(m)
	if D.sees(p.global_position, v): walk(v); return
	var best := way[a]; var to := a
	for s in [-1, 1, -Deep.NC, Deep.NC] if best < Deep.INF_ else [-1, 1, -Deep.NC, Deep.NC, -Deep.NC - 1, -Deep.NC + 1, Deep.NC - 1, Deep.NC + 1]: var m: int = a + s; if m >= 0 and m < way.size() and way[m] < best: best = way[m]; to = m
	walk(D.spot(to) if to != a else v)
	if main.auto.has("why") and int(sim / 10) != int((sim - .1) / 10): print("   way at ", p.global_position, " cell ", D.spot(a), " ", way[a], " -> ", D.spot(to), " ", way[to], "  sees ", D.sees(p.global_position, v), " dir ", p.bot, " yaw ", snappedf(p.yaw, .01), " speed ", p.speed_now, " act ", snappedf(p.act_t, .1), " free ", World.I.push(Vector2(p.global_position.x, p.global_position.z), .45))
func _process(dt):
	if D == null or over_ or not is_instance_valid(p) or D.busy or main.director.on: return
	sim += dt; p.bot.clear(); low = minf(low, p.hp / Game.max_hp())
	if at_floor > 0 and (not D.on or main.dying or p.dead) or sim > float(main.auto.get("max", "420")): over_ = true; print("END on level ", at_floor, " after ", int(sim), " s: ", "died" if p.dead or main.dying else ("out" if not D.on else "time, goal %s, way open %s, at %s" % [D.goal, D.way_open(), p.global_position.round()]), ", player level ", Game.level, ", souls ", Game.souls); get_tree().quit(); return
	if D.depth != at_floor:
		if at_floor > 0: print("level ", at_floor, " done in ", int(sim - t1), " s, lowest health ", int(low * 100), "%, horde ", Field.allies().size(), " of ", Game.command(), ", gifts ", D.gifts)
		at_floor = D.depth; t1 = sim; low = 1.0; n_ += 1
		if n_ > int(main.auto.get("floors", "6")): over_ = true; print("END reached level ", D.depth, " after ", int(sim), " s, player level ", Game.level, ", souls ", Game.souls); get_tree().quit(); return
	stuck_ = stuck_ + dt if p.global_position.distance_to(was) < .02 else 0.0; was = p.global_position
	if main.auto.has("why") and int(sim / 10) != int((sim - dt) / 10): print("  t", int(sim), " at ", p.global_position.round(), " control ", p.control, " left ", D.left(), " lamps ", D.lamps.map(func(l): return [l.p.round(), l.lit]), " foes ", Field.units.filter(func(u): return u.team == 1).size(), " tag ", tag, " walk here ", D.walk[D.cell(p.global_position)], " sees ", Field.units.filter(func(u): return u.team == 1 and u.global_position.distance_to(p.global_position) < 22 and D.sees(p.global_position, u.global_position)).map(func(u): return "%s %d/%d at %s" % [u.kind, u.hp, u.mhp, u.global_position.round()]))
	var foe: Unit = null; var fd := 22.0
	for u in Field.units: if u.team == 1 and not u.dead and u.global_position.distance_to(p.global_position) < fd and D.sees(p.global_position, u.global_position): fd = u.global_position.distance_to(p.global_position); foe = u
	if foe: fight(foe); if stuck_ > 2.0: p.bot["dir"] = Vector2(randf_range(-1, 1), randf_range(-1, 1))
	if foe: tag = "foe " + foe.kind; return
	var c := Field.corpse_near(p.global_position, 14.0)
	if c and c.def.has("raise") and not c.def.get("boss", false) and Game.used() + int(Data.UNITS[c.def["raise"]].cost) <= Game.command() and p.ess > 30:
		tag = "corpse %s used %d of %d ess %d at %s rc %.1f" % [c.kind, Game.used(), Game.command(), p.ess, c.global_position, p.raise_cd]; toward(c.global_position); if p.global_position.distance_to(c.global_position) < 3 and p.raise_cd <= 0: p.near_corpse = c; p.bot["use"] = true
		return
	tag = "resting"; if p.hp < Game.max_hp() * .6: return
	var g := Vector3.INF
	if D.goal == "lamps": for l in D.lamps: if l.lit: g = l.p; break
	if D.goal == "warden" and not D.way_open(): g = D.warden.global_position if D.warden and is_instance_valid(D.warden) else D.stair_at
	if D.goal == "boss" and not D.gone_down and is_instance_valid(D.boss): g = D.boss.global_position
	if D.goal == "tomb": g = D.rooms[1].mid + Vector3(0, 0, -2)
	if D.way_open() and D.goal != "tomb": g = D.stair_at
	if D.goal == "tomb" and D.gone_down: D.leave(); return
	tag = "goal %s" % g; if g == Vector3.INF: return
	var near_ := {}; for t in main.things: if t.has("deep") and t.on.call() and Vector2(t.pos.x - p.global_position.x, t.pos.z - p.global_position.z).length() < t.r and t.pos.distance_to(D.start_at) > 1.0 and not (t.text is String and (t.text as String).begins_with("Climb")): near_ = t
	if not near_.is_empty() and (near_.pos as Vector3).distance_to(g) < 5.0 and (D.goal != "warden" or D.way_open()): tag = "using"; near_.call.call(); return
	toward(g); if stuck_ > 1.5: p.bot["dir"] = Vector2(randf_range(-1, 1), randf_range(-1, 1))
