extends "res://tests/bot.gd"
# a night raid fought for real: i=town lv=n clumsy=1 stay=1 (wait for the relief column)
var R: Raid; var began := 0.0; var done_ := false; var low := 1.0; var stuck_ := 0.0; var was := Vector3.ZERO; var kills0 := 0; var seen_ := false
func _ready():
	var L := int(main.auto.get("lv", "8")); var i := int(main.auto.get("i", "0")); main.director.fast = true; Settings.shake = 0; await main.begin(true); p = Game.player; R = main.raid; Game.level = L; Game.points = L; Game.step = 18; for k in ["boss_hale", "w1", "w2", "w3", "w4", "w6", "gate", "titan_done", "fallen0", "fallen1", "fallen2", "fallen3", "fallen4"]: Game.put(k); main.world.remove(k)
	for c in main.world.info.camps: Game.put("camp_" + c.id)
	Game.difficulty = int(main.auto.get("diff", "1")); main.patrol = 1e9; Game.put("nb_pit", 3)
	for s in ["blast", "marrow", "legion", "might", "flesh", "drain", "mass", "storm", "curse", "armor", "reap", "well"]: while Game.points > 0 and Game.rank(s) < 3 and Game.learn(s): pass
	var G := 0 if L < 6 else (1 if L < 11 else (2 if L < 16 else (3 if L < 21 else 4))); for s in ["st%d" % G, "sh%d" % G, "re%d" % mini(G, 3)]: Game.give(s); Game.equip(s)
	for q in range(G): main.lieutenant(["d_hale", "d_elowen", "d_bram", "d_ysolde"][q])
	main.necro.fill(); for r in Game.roster: r.kills = 8
	Engine.time_scale = 3; p.hp = Game.max_hp(); kills0 = Game.kills; await R.begin(i); began = sim; seen_ = true
func _process(dt):
	if not seen_ or done_ or not is_instance_valid(p) or main.director.on: return
	sim += dt; p.bot.clear(); low = minf(low, p.hp / Game.max_hp()); var k := R.burnt()
	if R.on.is_empty() or p.dead or main.dying or sim - began > 330:
		done_ = true; print("END raid on %s at level %d: %s after %d s, lowest health %d%%, horde %d of %d, killed %d, roofs %d" % [Data.RAIDS[int(main.auto.get("i", "0"))][1], Game.level, "died" if p.dead or main.dying else ("won" if Game.has("raid" + main.auto.get("i", "0")) else "gave up"), int(sim - began), int(low * 100), Field.allies().size(), Game.command(), Game.kills - kills0, int(Game.flags.get("roofs", 0))]); get_tree().quit(); return
	if main.auto.has("why") and int(sim / 15) != int((sim - dt) / 15): print("  t%d at %s, %d paces from the middle, hp %d%%, horde %d, soldiers %d awake %d, nearest roof %.0f" % [int(sim - began), p.global_position.round(), int(p.global_position.distance_to(R.on.at)), int(100 * p.hp / Game.max_hp()), Field.allies().size(), R.foes().filter(func(u): return not u.def.get("civ", false)).size(), R.foes().filter(func(u): return u.awake).size(), R.homes.filter(func(h): return not h.lit).map(func(h): return h.at.distance_to(p.global_position)).min()])
	stuck_ = stuck_ + dt if p.global_position.distance_to(was) < .03 else 0.0; was = p.global_position
	var foe: Node = Field.nearest(p.global_position, 0, 11.0); if foe and foe.def.get("civ", false): foe = null
	var c := Field.corpse_near(p.global_position, 5.0)
	if c and c.def.has("raise") and Game.used() + int(Data.UNITS[c.def["raise"]].cost) <= Game.command() and p.ess > 30 and p.raise_cd <= 0: p.near_corpse = c; p.bot["use"] = true
	if foe: fight(foe); if stuck_ > 2.0: p.bot["dir"] = Vector2(randf_range(-1, 1), randf_range(-1, 1))
	if foe: return
	if k >= Raid.NEED and not main.auto.has("stay"): walk(p.global_position + (p.global_position - R.on.at).normalized() * 9.0)
	else:
		var h := {}; var bd := 1e9
		for q in R.homes: var d: float = q.at.distance_to(p.global_position); if not q.lit and d < bd and float(q.get("shun", -99.0)) < sim: bd = d; h = q
		if h.is_empty(): return
		if bd < 3.2: R.light(h); return
		walk(h.at)
	if stuck_ > .8: for q in R.homes: if q.at.distance_to(p.global_position) < 22: q["shun"] = sim + 9.0
	if stuck_ > .5: p.bot["dir"] = Vector2(randf_range(-1, 1), randf_range(-1, .2))
