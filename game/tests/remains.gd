extends Node
# a boss who falls has fallen: however far off you were standing, if you fell at the same moment, or whatever you cast at the body. The last scene plays and they join you
var main: Node; var bad := 0
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func _ready():
	main.director.fast = true; await main.begin(true); var p: Player = Game.player; Game.level = 26; Game.step = 8; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; Game.skills["blast"] = 1
	for c in main.camps: Game.put("camp_" + c)
	var how := {"hale": "with you a long way off", "elowen": "with you a long way off", "bram": "at the moment that you fell", "ysolde": "and is not blown up", "cassian": "at the moment that you fell"}
	for k in how:
		Game.put("met_" + k); p.invuln = 1e9; p.global_position = main.world.ground(main.where(k) + Vector3(0, 0, 5)); await wait(.3); main.start_boss(k); await wait(.4); var u: Boss = Field.units.filter(func(q): return q.kind == k)[0]; u.active = false
		if (how[k] as String).contains("long way"): p.global_position = main.world.ground(main.where(k).move_toward(Vector3(0, main.where(k).y, 0), 90.0)); u.die(null)
		elif (how[k] as String).contains("moment"): p.invuln = 0; p.shield = 0; p.ward_cd = 1e9; Game.skills.erase("embrace"); u.die(null); p.invuln = 0; p.take(1e7, null)
		else:
			u.die(p); await wait(.1); ok(Field.corpse_near(u.global_position, 3.0) != u and not u in Field.corpses_in(u.global_position, 3.0), "%s: nothing else can use the body" % k)
			for i in 3: p.cds = {}; p.ess = 300.0; p.global_position = main.world.ground(u.global_position + Vector3(0, 0, 1.0)); p.cast("blast"); await wait(.3)
			for i in 50: var g := Field.spawn("peasant", main.world.ground(p.global_position + Vector3(randf_range(-9, 9), 0, randf_range(-9, 9))), 1, 3); g.die(p)
		await wait(12.0); ok(Game.has("boss_" + k) and main.boss_live == "", "%s falls %s, and it counts" % [k, how[k]]); ok(("d_" + k) in Game.lts, "   and joins you"); ok(p.control and not p.dead and not main.dying, "   and you are on your feet")
	print("RESULT failures: ", bad); get_tree().quit()
