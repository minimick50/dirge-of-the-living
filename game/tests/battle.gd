extends Node
# the hill before the Dawn Gate: it draws up, waits for the drum, joins, the engines can be turned round, the reserves come, somebody wins, and nothing is left behind. end=0|1 what the marshal is told; pretend=1 lets a pretend player fight it out
var main: Node; var bad := 0; var p: Player; var B: Battle
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func _ready():
	main.director.fast = true; if not main.auto.has("end"): main.auto["end"] = "0"
	await main.begin(true); p = Game.player; B = main.battle; Game.level = 22; Game.step = 14; main.notice.due = 1e9
	for k in ["w1", "w2", "w3", "w4", "w6", "a_dawn", "a_frost", "a_pine", "a_har"]: Game.put(k)
	Game.roster.clear(); for k in ["revenant", "revenant", "skeleton", "skeleton", "skeleton_archer", "skeleton_archer", "wraith", "wraith", "gatereaper", "gloam", "marrowbolt", "abomination", "skeleton", "skeleton", "gatereaper", "cinder"]: Game.roster.append({"kind": k, "src": "guard", "name": "N", "epi": "", "lv": 0, "kills": 12, "id": Game.next_id}); Game.next_id += 1
	main.quest = main.quest; ok(main.quest.step().id == "gate", "it is the step it is for"); var n0 := main.get_child_count(); main.camps["gate1"].out = false
	p.global_position = main.world.ground(main.where("ws4")); Field.muster(p.global_position); await wait(1.0); ok(B.st == Battle.NONE, "nothing at the waystone"); p.global_position = B.at(64, 0); await wait(2.5)
	ok(B.st == Battle.DRAWN and not B.busy, "drawn up"); var F := B.foes(); ok(F.size() >= 26, "%d of them on the hill, %d of yours in the levy" % [F.size(), B.levy.size()]); var wall := 0; for u in F + B.levy: var q := Vector2(u.global_position.x, u.global_position.z); wall += int(main.world.push(q, .3).distance_to(q) > .05)
	ok(wall == 0, "nobody standing in anything (%d)" % wall); await wait(4.0); var far: float = F.map(func(u): return u.flat(u.home)).max(); ok(far < .5 and B.st == Battle.DRAWN, "they hold their line (%.1f)" % far)
	ok(p.control and p.cam.current, "you can move"); var other := Field.units.filter(func(u): return u.team == 1 and not u in B.live and not u.def.get("civ", false) and B.out_(u.global_position).length() < 80); ok(other.is_empty(), "nobody else on the field %s" % str(other.map(func(u): return [u.kind, B.out_(u.global_position).round(), u.flat(u.home)]))); var d0: float = B.out_(B.levy[0].global_position).x; p.global_position = B.at(56.5, -2.5); await wait(.3); var th: Dictionary = main.nearest_thing(p.global_position); ok(not th.is_empty() and str(th.text).begins_with("Beat"), "the drum"); if not th.is_empty(): th.call.call()
	ok(B.st == Battle.JOINED, "joined"); p.invuln = 1e9; await wait(6.0); ok(B.out_(B.levy[0].global_position).x < d0 - 6.0, "the levy walks (%d to %d)" % [int(d0), int(B.out_(B.levy[0].global_position).x)]); var hits := 0
	if main.auto.has("pretend"): await fight()
	else:
		for e in B.engines: for u in e.crew: if is_instance_valid(u): u.take(1e9, p)
		await wait(.5); p.global_position = B.engines[0].at + B.f * 5.4; await wait(.3); th = main.nearest_thing(p.global_position); ok(not th.is_empty() and str(th.text) == "Turn it round", "an engine with nobody on it: %s" % str(th.get("text", "-"))); if not th.is_empty(): th.call.call()
		await wait(3.0); ok(B.engines[0].ours and B.engines[0].at.distance_to(B.engines[0].body.global_position) < .1, "turned"); var hp: float = B.foes().reduce(func(a, u): return a + u.hp, 0.0)
		await wait(9.0); var hp2: float = B.foes().reduce(func(a, u): return a + u.hp, 0.0)
		ok(hp2 < hp or B.st == Battle.RESERVE, "it hurts them (%d to %d)" % [int(hp), int(hp2)]); for u in B.foes(): if B.st == Battle.JOINED: u.take(1e9, p)
		await wait(1.5); ok(B.st == Battle.RESERVE and is_instance_valid(B.marshal), "the reserves"); var m0: Vector3 = B.at(8, 36); for i in 20: if is_instance_valid(B.marshal) and B.marshal.flat(m0) <= 12.0: await wait(1.0)
		ok(not is_instance_valid(B.marshal) or B.marshal.flat(m0) > 12.0, "they come (%d m)" % int(B.marshal.flat(m0) if is_instance_valid(B.marshal) else 0.0))
		for u in B.foes(): u.take(1e9, p)
	await wait(9.0); var tt := 0.0
	while B.busy and tt < 20: await wait(.5); tt += .5
	var e_ := int(main.auto.get("end", "0")); ok(int(Game.flags.get("field_done", 0)) == e_ + 1, "it ends: %s" % str(Game.flags.get("field_done", "-"))); ok(Game.has("camp_gate1"), "the gate guard is dealt with"); ok(B.st == Battle.NONE, "it is over")
	ok("re18" in str(Game.bag) if e_ == 0 else Game.roster.any(func(e): return e.kind == "b_marshal"), "what you get for it"); await wait(5.0); ok(Field.allies().filter(func(u): return u.kind == "shade").is_empty(), "the levy lies down"); ok(p.control and p.cam.current, "control")
	ok(is_instance_valid(B.drum), "the drum stays"); ok(B.bits.is_empty() and main.get_child_count() - n0 < 60, "nothing left on the hill (%d)" % (main.get_child_count() - n0)); p.global_position = B.at(6, 0); await wait(.4); th = main.nearest_thing(p.global_position); ok(not th.is_empty() and str(th.text).begins_with("Break the Dawn"), "and there is the gate: %s" % str(th.get("text", "-")))
	Game.put("gate"); Game.step = 16; Game.flags["field_at"] = -1e9; main.fight_hold = 0; p.global_position = B.at(56.5, -2.5); await wait(.6); th = main.nearest_thing(p.global_position); ok(not th.is_empty() and "again" in (th.text.call() if th.text is Callable else str(th.text)), "again, if you like"); if not th.is_empty(): th.call.call()
	await wait(2.0); ok(B.st == Battle.DRAWN, "drawn up again"); B.join(); await wait(2.0); p.global_position = B.at(150, 0); await wait(1.0); ok(B.st == Battle.NONE and B.foes().is_empty(), "walk away from it, and it is still their hill")
	Game.step = 14; Game.flags.erase("gate"); Game.flags.erase("camp_gate1"); B.cool = 0; main.fight_hold = 0; p.global_position = B.at(60, 0); await wait(2.5); ok(B.st == Battle.DRAWN, "and it waits for you"); B.join(); await wait(1.0); p.invuln = 0; p.shield = 0; p.take(1e9, null); await wait(9.0); ok(B.st == Battle.NONE and not p.dead, "you fall, and it is put away"); print("RESULT failures: ", bad); get_tree().quit()
func fight():
	p.invuln = 0.0; var t := 0.0; var low := 1.0; var peak := 0
	while B.st in [Battle.JOINED, Battle.RESERVE] and t < 260:
		await get_tree().process_frame; var dt := get_process_delta_time(); t += dt; low = minf(low, p.hp / Game.max_hp()); peak = maxi(peak, Field.units.size()); var F := B.foes(); if F.is_empty(): continue
		F.sort_custom(func(a, b): return a.flat(p.global_position) < b.flat(p.global_position)); var u: Unit = F[0]; var d := u.flat(p.global_position); var w := Vector3.ZERO; var to := (u.global_position - p.global_position).normalized()
		p.yaw = atan2(-to.x, -to.z); p.bot = {"dir": Vector2(0, -1) if d > 17 else (Vector2(sin(t), 1) if d < 9 else Vector2(sin(t * .7), 0)), "fire": d < 24}
		if int(t) % 20 == 0 and int(t) != int(t - dt): print("   ", int(t), " s  foes ", F.size(), " levy ", B.levy.filter(func(q): return is_instance_valid(q) and not q.dead).size(), " yours ", Field.allies().size(), " hp ", int(p.hp), " st ", B.st, " engines ", B.engines.map(func(e): return B.manned(e)))
	p.bot = {}; print("   %d s, lowest health %d%%, at most %d on the field" % [int(t), int(low * 100), peak]); ok(B.st == Battle.OVER or Game.has("field_done"), "won")
