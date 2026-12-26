extends Node
# plays the game: godot --headless --fixed-fps 30 main.tscn -- test=play secs=50 [cont=1] [stop=step] [end=0|1]
var main: Node; var t0 := 0; var last := -1; var goal_t := 0.0; var p: Player; var sim := 0.0; var log_t := 0.0; var st := 0.0; var deaths := 0; var warp_n := 0; var minhp := 1.0; var tries := {}
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; t0 = Time.get_ticks_msec(); main.director.fast = true; main.menu.diff = int(main.auto.get("diff", "1"))
	await main.begin(not main.auto.has("cont")); p = Game.player
	if main.auto.has("ng"):
		Game.level = 30; Game.points = 34; Game.put("cmd_bonus", 6); Game.put("path", "grave"); Game.put("nb_pit", 3); Game.put("nb_well", 2); Game.bag.append_array(["st4", "sh4", "re5"]); for i in ["st4", "sh4", "re5"]: Game.equip(i)
		for s in Data.SKILLS: while Game.can_learn(s): Game.learn(s)
		for i in 14: Game.roster.append({"kind": ["skeleton", "revenant", "skeleton_archer", "wraith"][i % 4], "src": "guard", "name": "Old", "epi": "", "lv": 0, "kills": 9, "id": Game.next_id}); Game.next_id += 1
		await main.dawn_again(); p = Game.player
	print("BEGIN step ", Game.step, " level ", Game.level, " army ", Game.roster.size())
func finish(why: String):
	print("PRACTICE ", Game.practice); print("GROWN circles %s, forms %s, stars %d of %d, whole %s, longest litany %d, years %d, bonds %s, callings %d, kin %s" % [Data.PR.keys().filter(func(s): return Game.circle(s) > 1).map(func(s): return "%s %d" % [s, Game.circle(s)]), Game.forms, Game.stars.size(), main.growth.earned(), Data.SKY.keys().filter(func(c): return main.growth.whole(c)), int(Game.flags.get("lit_best", 0)), main.growth.year("blood") + main.growth.year("bone") + main.growth.year("grave") + main.growth.year("soul"), Data.BONDS.keys().map(func(l): return main.growth.bond(l)), Game.roster.filter(func(e): return e.has("calls")).size(), Data.TIERS.keys().filter(func(k): return Game.kin(k) > 0).map(func(k): return "%s %d" % [k, Game.kin(k)])])
	Game.save_game(); print("walked %d m, jams %d" % [legs, jams]); print("END %s: step %d (%s) level %d xp %d army %d/%d lts %s kills %d raised %d deaths %d souls %d game-time %.0fs fps-real %.0f" % [why, Game.step, main.quest.step().id, Game.level, Game.xp, Game.used(), Game.command(), Game.lts, Game.kills, Game.raised, Game.deaths, Game.souls, Game.time, Engine.get_process_frames() / maxf(.1, (Time.get_ticks_msec() - t0) / 1000.0)]); set_process(false); get_tree().quit()
func _process(dt):
	if (Time.get_ticks_msec() - t0) / 1000.0 > float(main.auto.get("secs", "50")): finish("time"); return
	if p == null or main.state != "play" or not is_instance_valid(p): return
	sim += dt; st += dt; var q: Dictionary = main.quest.step()
	if Game.step != last:
		print("> [%6.0fs] step %2d %-9s L%2d army %d/%d deaths %d" % [Game.time, Game.step, q.id, Game.level, Game.used(), Game.command(), Game.deaths]); for b in tries: print(">    boss %s took %.0fs, lowest health %d%%" % [b, tries[b][2] - tries[b][0], tries[b][1] * 100])
		if last >= 0: print(">    lowest health this step %d%%" % (minhp * 100))
		tries = {}; minhp = 1.0; last = Game.step; st = 0; warp_n = 0
	if q.id == "done": finish("COMPLETE"); return
	if main.auto.has("stop") and Game.step >= int(main.auto.stop): finish("stop"); return
	if st > 900: finish("STUCK"); return
	if main.auto.has("why") and int(st / 60) != int((st - dt) / 60):
		var cc := Field.corpse_near(p.global_position, 40); var ff := Field.nearest(p.global_position, 0, 42.0); print("   t", int(st), " at ", Vector2(p.global_position.x, p.global_position.z).round(), " hp ", int(p.hp), "/", int(Game.max_hp()), " ess ", int(p.ess), " foe ", ff.person.name + " d" + str(int(ff.global_position.distance_to(p.global_position))) + " hp" + str(int(ff.hp)) if ff else "-", " corpse ", cc.person.name + " d" + str(snappedf(cc.global_position.distance_to(p.global_position), .1)) if cc else "-", " near ", p.near.text if not p.near.is_empty() and p.near.text is String else "-", " left ", main.quest.left(q), " route ", route.size())
	minhp = minf(minhp, p.hp / Game.max_hp())
	if main.boss_live != "" and main.bosses.has(main.boss_live) and is_instance_valid(main.bosses[main.boss_live]) and not main.director.on:
		if not tries.has(main.boss_live): tries[main.boss_live] = [Game.time, 1.0]
		tries[main.boss_live][1] = minf(tries[main.boss_live][1], p.hp / Game.max_hp()); tries[main.boss_live].resize(3); tries[main.boss_live][2] = Game.time
	if main.director.on or p.dead or main.dying:
		if p.dead: route = PackedVector2Array(); goal_t = 0  # you wake up somewhere else
		p.bot = {}; return
	for s in ["legion", "marrow", "blast", "might", "flesh", "drain", "armor", "frenzy", "curse", "well", "stitch", "host", "harvest", "undying", "mass", "splinter", "storm", "reap", "prison", "terror", "embrace", "puppet", "step", "hand", "rising", "lich"]:
		if Game.points > 0 and Game.can_learn(s): Game.learn(s)
	if not main.auto.has("plain") and p.combat <= 0:  # everything there is to grow into
		for s in Data.PR: if Game.circle(s) >= 2 and Game.form(s) == 0 and Game.rank(s) > 0: main.growth.shape(s, 1 + int(Game.time) % 2)
		for e in main.growth.waiting(): main.growth.call_(e, main.growth.offer(e)[0])
		while Game.yp > 0: main.growth.spend(Data.YEARS.keys().pick_random())
		if main.growth.spare() > 0:
			var L := []
			for c in Data.SKY: for i in Data.SKY[c][4].size(): if main.growth.can_light(c, i): L.append([main.growth.lit(c), c, i])
			L.sort_custom(func(a, b): return a[0] > b[0]); if not L.is_empty(): main.growth.light(L[0][1], L[0][2])
	p.bot = {"dir": Vector2.ZERO}; ignore = ignore.filter(func(u): return is_instance_valid(u)); var foe: Node = null; var fd := 42.0
	for u in Field.units:
		if u.team == 1 and not u.dead and not u in ignore and u.global_position.distance_to(p.global_position) < fd and (u.global_position.distance_to(p.global_position) < 12 or main.world.clear(p.global_position + Vector3(0, 1.6, 0), u.eye(), 1.5)): fd = u.global_position.distance_to(p.global_position); foe = u
	if foe:
		if foe != ob_f or foe.hp < ob_h - 1: ob_f = foe; ob_h = foe.hp; ob_t = 0
		ob_t += dt
		if ob_t > 25: ignore.append(foe); print("     CANNOT REACH ", foe.person.name, " (", foe.kind, ") at ", foe.global_position.round(), " from ", p.global_position.round(), " clear ", main.world.clear(p.global_position + Vector3(0, 1.6, 0), foe.eye()), " target ", foe.target != null, " awake ", foe.awake, " inside ", main.world.push(Vector2(foe.global_position.x, foe.global_position.z), .4).distance_to(Vector2(foe.global_position.x, foe.global_position.z)) > .02, " slope ", main.world.grad(foe.global_position.x, foe.global_position.z).length())
		fight(foe); return
	var c := Field.corpse_near(p.global_position, 40)
	if c and c.def.has("raise") and not c.def.get("boss", false) and Game.used() + int(Data.UNITS[c.def["raise"]].cost) <= Game.command() and st < 600:
		if p.global_position.distance_to(c.global_position) > 3.2: walk(c.global_position)
		else: p.bot["use"] = true
		return
	if p.hp < Game.max_hp() * .75 and c: p.near_corpse = c; p.devour()
	if p.hp < Game.max_hp() * .6: return
	if travel(dt): return
	goal_t -= dt; if goal_t > 0: return
	goal_t = 1.2; go()
func go():
	var q: Dictionary = main.quest.step(); var tgt := Vector3.INF; var wk: bool = main.auto.has("walk")
	if q.has("ward"):
		var w: Dictionary = main.ward(q.ward)
		if Game.level >= w.level:
			near(main.where(q.ward), 5.0)
			if wk and p.global_position.distance_to(main.where(q.ward)) > 12: return
			use(main.where(q.ward), 9); return
		tgt = farm()
		if tgt == Vector3.INF:
			if route.is_empty(): main.roam()
			return
	else:
		for a in q.get("acts", []):
			if Game.has(a) or not (Game.has("camp_" + a) or a in ["gate", "flame"]) or (a == "gate" and not Game.has("camp_gate1")): continue
			near(main.where(a), 5.0)
			if not route.is_empty() or use(p.global_position, 14): return
		var sp: Array = main.quest.spots(); if sp.size() > 0: tgt = sp[0]
	if tgt != Vector3.INF and route.is_empty() and Vector2(tgt.x - p.global_position.x, tgt.z - p.global_position.z).length() < 17.0:  # one of them is round the back
		var last := Field.nearest(tgt, 0, 30.0); if last: print("     round the back to ", last.person.name, " (", last.kind, ") at ", last.global_position.round()); near(last.global_position, 3.0); return
	if tgt != Vector3.INF: warp_n += 1; near(tgt, 15.0 if not q.has("boss") else 17.0)
func farm() -> Vector3:
	var bt := {}; var bd := 1e9
	for t in main.things:
		if t.on.call() and t.text is String and (t.text.begins_with("Open") or t.text.begins_with("Desec") or t.text.begins_with("Take")) and unlocked(t.pos):
			var d: float = t.pos.distance_to(p.global_position)
			if d < bd: bd = d; bt = t
	if not bt.is_empty():
		near(bt.pos, 1.5)
		if route.is_empty(): bt.call.call()
		return Vector3.INF
	for c in main.world.info.camps: if not Game.has("camp_" + c.id) and unlocked(main.where(c.id)) and int(c.lv) <= Game.level + 2: return main.world.at(c.x, c.z)
	return Vector3.INF
func unlocked(v: Vector3) -> bool: var r: int = main.world.region_at(v.x, v.z); return r == 0 or Game.has({1: "w1", 2: "w2", 3: "w3", 4: "w4", 5: "w6"}[r])
var ignore: Array = []; var ob_f: Node = null; var ob_h := 0.0; var ob_t := 0.0; var grid: AStarGrid2D; var route := PackedVector2Array(); var ri := 0; var rt := Vector3.INF; var rr := 5.0; var legs := 0.0; var gates := -1; var lp := Vector3.ZERO; var jam := 0.0; var jams := 0
func bad_at(x: float, z: float) -> bool:
	var w: World = main.world
	if w.h(x, z) < -.4 or w.grad(x, z).length() > .92: return true
	for q in [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var o: Vector2 = Vector2(x, z) + q
		if w.push(o, .5).distance_squared_to(o) > .0025: return true
		if w.region_at(o.x, o.y) != w.region_at(x, z) and not w.may_cross(o): return true
	return false
func build_grid():
	var first := grid == null
	if first: grid = AStarGrid2D.new(); grid.region = Rect2i(-300, -300, 601, 601); grid.cell_size = Vector2(2, 2); grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; grid.update()
	var spots := []; for g in main.world.info.wards: spots.append(Vector2(g.x, g.z))
	spots.append(Vector2(main.where("gate").x, main.where("gate").z))
	for i in range(-300, 301):
		for j in range(-300, 301):
			var v := Vector2(i * 2, j * 2); var todo := first and v.length_squared() < 350000 and v.length_squared() > 14000
			if first and not todo: grid.set_point_solid(Vector2i(i, j), true)
			if not first: for q in spots: todo = todo or q.distance_squared_to(v) < 1100
			if todo: grid.set_point_solid(Vector2i(i, j), bad_at(v.x, v.y))
var conn := {}
func link():
	conn = {}; var a := Vector2i(roundi(main.where("ws0").x / 2), roundi(main.where("ws0").z / 2)); var st := []
	for r in range(0, 9): for i in range(-r, r + 1): for j in range(-r, r + 1): if st.is_empty() and not grid.is_point_solid(a + Vector2i(i, j)): st.append(a + Vector2i(i, j)); conn[st[0]] = 1
	while st.size() > 0:
		var c: Vector2i = st.pop_back()
		for n in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = c + n
			if not conn.has(q) and grid.is_in_boundsv(q) and not grid.is_point_solid(q): conn[q] = 1; st.append(q)
func cell(v: Vector3) -> Vector2i:
	var c := Vector2i(roundi(v.x / 2), roundi(v.z / 2)); var b := c; var bd := 1e9
	for i in range(-9, 10): for j in range(-9, 10):
		var q := c + Vector2i(i, j); var d := Vector2(q.x * 2 - v.x, q.y * 2 - v.z).length()
		if d < bd and conn.has(q): bd = d; b = q
	return b
func travel(dt: float) -> bool:
	## follow the planned route on foot; true while still going
	if route.is_empty(): return false
	if Vector2(rt.x - p.global_position.x, rt.z - p.global_position.z).length() < rr or ri >= route.size(): route = PackedVector2Array(); return false
	var t := route[ri]; if Vector2(t.x - p.global_position.x, t.y - p.global_position.z).length() < 1.5: ri += 1; return true
	walk(main.world.at(t.x, t.y)); legs += p.global_position.distance_to(lp); jam = jam + dt if p.global_position.distance_to(lp) < dt * 1.5 else maxf(0, jam - dt); lp = p.global_position
	if jam > 1.5: jam = 0; jams += 1; print("     jam at ", Vector2(lp.x, lp.z), " heading ", t, " region ", main.world.region_at(lp.x, lp.z)); p.bot["dir"] = Vector2(1, -.2); ri = mini(ri + 1, route.size())
	return true
func near(v: Vector3, r: float):
	if main.auto.has("walk"):
		if Vector2(v.x - p.global_position.x, v.z - p.global_position.z).length() < maxf(r + 1, 3.0): return
		var g: int = main.world.open.size() + int(Game.has("gate")); if g != gates: gates = g; build_grid(); link()
		var a := cell(p.global_position); var b := cell(v); route = grid.get_point_path(a, b); ri = 1; rt = v; rr = maxf(r + .8, 2.6); if route.is_empty(): print("     NO ROUTE from ", Vector2(p.global_position.x, p.global_position.z), " to ", Vector2(v.x, v.z)); finish("NO ROUTE")
		return
	if Vector2(v.x - p.global_position.x, v.z - p.global_position.z).length() < r + 1: return
	var d: Vector3 = (Vector3.ZERO - v).normalized() if v.length() > 1 else Vector3.FORWARD; d.y = 0; var a := randf() * TAU
	var b := v + Vector3(sin(a), 0, cos(a)) * r; if main.world.region_at(b.x, b.z) != main.world.region_at(v.x, v.z) and r > 6: b = v
	p.global_position = main.world.ground(b); for i in 6: var k: Vector2 = main.world.push(Vector2(p.global_position.x, p.global_position.z), .5); p.global_position = main.world.at(k.x, k.y)
	for u in Field.allies(): u.global_position = main.world.ground(p.global_position + Field.spot(u.idx, 0))
func use(v: Vector3, r: float) -> bool:
	for t in main.things: if t.on.call() and Vector2(t.pos.x - v.x, t.pos.z - v.z).length() < r and not (t.text is String and t.text.begins_with("Commune")): t.call.call(); goal_t = 3.0; return true
	return false
func look(v: Vector3): var d := v - (p.global_position + Vector3(0, 1.72, 0)); p.yaw = atan2(-d.x, -d.z); p.pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1.2, .6)
func walk(v: Vector3): look(v + Vector3(0, 1, 0)); p.bot["dir"] = Vector2(0, -1); p.bot["sprint"] = true
var slow_hands := 0.0
func fumble(f: Node):
	## a newcomer: stands still, shoots half the time, forgets abilities, dodges late, raises when it is quiet
	look(f.eye() if f is Unit else f.global_position); var d: float = p.global_position.distance_to(f.global_position); p.aim_unit = f if sin(sim * 1.9) > -.25 else null; p.aim_point = f.eye() + Vector3(sin(sim * 3.1), 0, cos(sim * 2.3)) * 1.4
	if d > 15: p.bot["dir"] = Vector2(0, -1)
	elif d < 3: p.bot["dir"] = Vector2(0, .5)
	p.bot["attack"] = sin(sim * 1.3) > .1; if p.ess > 60 and sin(sim * .6) > .7: p.bot["slot1"] = true
	if p.dodge_cd <= 0 and p.hurt > .5 and randf() < .02: p.dodge()
	var c := Field.corpse_near(p.global_position, 4.0); slow_hands -= 1.0 / 30.0
	if c and p.raise_cd <= 0 and p.ess > 30 and slow_hands <= 0: slow_hands = 3.5; p.near_corpse = c; if Game.used() < Game.command(): p.bot["use"] = true
	if p.hp < Game.max_hp() * .25 and c and randf() < .02: p.near_corpse = c; p.devour()
func fight(f: Node):
	if main.auto.has("clumsy"): fumble(f); return
	look(f.eye() if f is Unit else f.global_position); var d: float = p.global_position.distance_to(f.global_position); p.aim_unit = f; p.aim_point = f.eye()
	if d > 17: p.bot["dir"] = Vector2(0, -1)
	elif d < 6: p.bot["dir"] = Vector2(.6, .8)
	else: p.bot["dir"] = Vector2(sin(sim * .7), 0) * .8
	p.bot["attack"] = true; if Game.ess_regen() > 0 and p.ess > 45: p.bot["slot%d" % (1 + int(sim * 2) % 5)] = true
	if p.dodge_cd <= 0 and p.hurt > .3: p.dodge()
	var c := Field.corpse_near(p.global_position, 4.0); if c and p.raise_cd <= 0 and p.ess > 30: p.near_corpse = c; if Game.used() < Game.command(): p.bot["use"] = true
	if p.hp < Game.max_hp() * .4 and c: p.near_corpse = c; p.devour()
