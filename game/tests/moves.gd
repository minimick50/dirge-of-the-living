extends Node
# what each of the great ones keeps back until it is hurt: it does something, it can be got out of the way of, and it ends
var main: Node; var bad := 0; var p: Player; var at: Vector3
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func clear(): for u in Field.units.duplicate(): u.remove()
func _ready():
	main.director.fast = true; await main.begin(true); p = Game.player; Game.level = 24; Game.step = 18; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; Game.roster.clear(); for c in main.camps: Game.put("camp_" + c)
	at = main.world.ground(main.where("cassian")); clear(); await wait(.4)
	for k: String in Boss.LATE:
		clear(); p.global_position = main.world.ground(at + Vector3(0, 0, 9)); p.hp = Game.max_hp(); p.invuln = 1e9; var b: Boss = Field.spawn(k, at, Data.HUMAN, 24); b.active = false; b.home = at; var D := []
		for i in 14: var u := Field.spawn("skeleton", main.world.ground(at + Vector3(sin(i * .9), 0, cos(i * .9)) * (3.5 + (i % 5) * 1.6)), Data.UNDEAD, 24); u.mhp = 1e6; u.hp = 1e6; u.def.spd = 0; u.dmg = 0; D.append(u)
		b.phase = 1; b.target = p; b.active = true; b.move_t = 1e9; b.special(Boss.LATE[k]); var t := 0.0; var props0 := get_tree().get_node_count()
		while b.acting and t < 14.0: await wait(.1); t += .1
		await wait(2.0); var hit: int = D.filter(func(u): return u.hp < 1e6).size(); ok(t < 13.9 and not b.acting, "%s, %s: over in %.1f s" % [b.def.n, Boss.LATE[k], t]); ok(hit > 0, "   it reached %d of 14" % hit); ok(hit < 14 or k in ["hale", "elowen"], "   and not everybody"); b.active = false
		b.last = ""
		b.dead = false; b.remove(); await wait(9.5 if k == "bram" else .5)
	# and nobody is left with anything if they fall in the middle of it
	for k: String in Boss.LATE:
		clear(); var b: Boss = Field.spawn(k, at, Data.HUMAN, 24); b.active = true; b.phase = 1; b.target = p; b.move_t = 1e9; p.invuln = 1e9; var n0 := Fx.where().get_child_count(); b.special(Boss.LATE[k]); await wait(1.4); b.remove(); await wait(10.0 if k == "bram" else 4.0); ok(Fx.where().get_child_count() <= n0 + 3, "%s gone half way through, and nothing left hanging (%d)" % [k, Fx.where().get_child_count() - n0])
	print("RESULT failures: ", bad); get_tree().quit()
