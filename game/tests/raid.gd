extends Node
# night raids: every town has enough that burns and a way up to it, one raid won, one abandoned, one held against the relief column. fight=1 plays with a real horde
var main: Node; var bad := 0; var R: Raid
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func _ready():
	main.director.fast = true; await main.begin(true); R = main.raid; var w: World = main.world; var p: Player = Game.player; Game.level = 26; Game.step = 18; for k in ["w1", "w2", "w3", "w4", "w6", "gate", "titan_done", "fallen0", "fallen1", "fallen2", "fallen3", "fallen4", "boss_hale"]: Game.put(k); w.remove(k)
	for c in w.info.camps: Game.put("camp_" + c.id)
	p.invuln = 1e9; main.life.evt = 1e9; main.patrol = 1e9; for k in Data.RAIDS: var c: Vector3 = main.where(k[0]); main.taint(c, 60, 1000)
	await wait(1.0)
	for i in 6:
		main.fight_hold = 0; ok(R.ready_(i) and R.rested(i), "%s can be raided" % Data.RAIDS[i][1]); await R.begin(i); var c: Vector3 = R.on.at; var near := R.homes.filter(func(h): return w.h(h.at.x, h.at.z) > -.7 and w.push(Vector2(h.at.x, h.at.z), .4).distance_to(Vector2(h.at.x, h.at.z)) < .3).size(); var d := p.global_position.distance_to(c)
		ok(R.homes.size() >= Raid.NEED and near == R.homes.size() and d > 35 and d < 75 and p.control, "   %d things to burn, you start %d paces out, %d defenders" % [R.homes.size(), int(d), R.foes().size()]); ok(w.corrupt(c.x, c.z) < .1, "   it has been put back as it was")
		if i % 3 == 2: p.global_position = w.ground(c * 1.0 + (p.global_position - c).normalized() * 90.0); await wait(.4); ok(R.on.is_empty() and not Game.has("raid%d" % i), "   walking away ends it"); ok(w.corrupt(c.x, c.z) > .9, "   and it is yours again"); continue
		for n in Raid.NEED: var h: Dictionary = R.homes[n]; p.global_position = w.ground(h.at); await wait(.1); var t: Dictionary = main.nearest_thing(p.global_position); if t.is_empty() or not t.text is String or t.text != "Set it alight": ok(false, "   nothing to light at %s" % h.at); continue
		for n in Raid.NEED: R.light(R.homes[n]); await wait(.2)
		ok(R.burnt() == Raid.NEED, "   %d roofs burn" % R.burnt())
		if i % 3 == 0: R.on.t = .1; await wait(.6); ok(R.on.relief, "   the relief comes"); for u in R.foes(): u.take(1e9, p)
		if i % 3 == 0: await wait(.8)
		else: p.global_position = w.ground(c + (p.global_position - c).normalized() * 90.0); await wait(.4)
		ok(R.on.is_empty() and Game.has("raid%d" % i) and w.corrupt(c.x, c.z) > .9 and not R.rested(i), "   won, and a banner to carry home"); for u in Field.units.duplicate(): if u.team == 1: u.remove()
	await wait(.3); ok(get_tree().get_nodes_in_group("banner").size() == 4, "%d banners round the crypt" % get_tree().get_nodes_in_group("banner").size()); ok(int(Game.flags.roofs) == 4 * Raid.NEED, "%d roofs" % int(Game.flags.roofs)); ok(main.atmos.override.is_empty(), "the night lets go of the sky")
	main.menu.raids(); await get_tree().process_frame; main.menu.close(); print("RESULT failures: ", bad); get_tree().quit()
