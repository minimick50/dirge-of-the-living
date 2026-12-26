extends Node
# what every great one does to the place they fight in, and what you can do about it. who=hale|elowen|bram|ysolde|cassian|mother|nan|captain|rules
var main: Node; var bad := 0; var p: Player; var H: Hall; var at: Vector3
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func hurts(t: float, spot := Vector3.INF) -> bool:
	## whether anything touches you in that time
	var a := 0.0; var h := false; p.invuln = 0; p.hurt = 0
	while a < t: p.hp = Game.max_hp() * .9; p.dead = false; await wait(.05); a += .05; h = h or p.hp < Game.max_hp() * .899; if spot != Vector3.INF: p.global_position = spot
	p.invuln = 1e9; return h
func clear(): for u in Field.units.duplicate(): u.remove()
func foe(k: String, lv := 24) -> Boss: clear(); await wait(.2); var b: Boss = Field.spawn(k, at, Data.HUMAN, lv); b.active = true; b.awake = true; b.move_t = 1e9; b.think = 1e9; b.target = p; b.dmg = 30.0; b.def.spd = 0.0; b.def.as = .01; b.cd = 1e9; await wait(.2); return b
func act(b: Boss, n: int): b.hp = b.mhp * Boss.GATE[n - 1]; b.phase = n - 1; await b.turn_over(n); b.move_t = 1e9; await wait(.3)
func dead_(n: int, r := 3.0) -> Array:
	var L := []
	for i in n: var u := Field.spawn("skeleton", main.world.ground(at + Vector3(sin(i * .9), 0, cos(i * .9)) * r), Data.UNDEAD, 24); u.mhp = 1e6; u.hp = 1e6; u.def.spd = 0.0; u.dmg = 0.0; L.append(u)
	return L
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); p = Game.player; H = main.hall; Game.level = 24; Game.step = 18; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; Game.roster.clear(); for c in main.camps: Game.put("camp_" + c)
	var who: String = main.auto.get("who", "rules"); at = main.world.ground(main.where(who if who in ["hale", "elowen", "bram", "ysolde", "cassian", "nan", "captain"] else "cassian")); p.global_position = main.world.ground(at + Vector3(0, 0, 7)); p.invuln = 1e9; clear(); await wait(.4); await call("_" + who); await wait(.5); clear(); await wait(.4)
	ok(H.b == null and H.bits.is_empty() and H.idols.is_empty() and main.atmos.override.is_empty() and not main.world.marks.has("hall"), "and the place is as it was"); print("RESULT failures: ", bad); get_tree().quit()
func _rules():
	var b := await foe("hale"); ok(H.b == b, "the hall knows who is in it")
	b.take(b.mhp * 5.0, p, {"nb": true}); ok(absf(b.hp / b.mhp - Boss.GATE[0]) < .01 and not b.dead, "nobody skips an act (%.2f left)" % (b.hp / b.mhp)); b.reel = 0; b.acting = false; b.sway_ = 0.0; await wait(2.2); ok(b.phase == 1 and H.mode == "line", "the second act")
	b.shell = 1.0; for u in H.up_(): u.remove()
	b.invuln = 0; b.acting = false; b.sway_ = 0; b.falls = 0; var n := 0
	while b.reel <= 0 and n < 60: b.take(b.mhp * .008, p, {"nb": true}); n += 1; await wait(.05)
	ok(b.reel > 0 and b.acting, "off balance after %d small blows (%.2f, at %.2f of life, act %d, shell %.1f, brk %.1f, falls %d)" % [n, b.sway_, b.hp / b.mhp, b.phase, b.shell, b.brk, b.falls]); p.global_position = main.world.ground(b.global_position + Vector3(0, 0, 3)); await wait(.3); var t: Dictionary = main.nearest_thing(p.global_position); ok(not t.is_empty() and t.text == "Take hold of them", "you can take hold of them"); p.hp = 10.0; p.ess = 0.0; var h := b.hp; for d in [true, false]: var e := InputEventKey.new(); e.physical_keycode = KEY_E; e.keycode = KEY_E; e.pressed = d; Input.parse_input_event(e); await wait(.1)
	await wait(1.0); ok(b.seized, "with E"); ok(p.hp > 20 and p.ess > 20 and b.hp < h - b.mhp * .02, "and it does you good"); await wait(4.6); ok(b.reel <= 0 and not b.acting and main.nearest_thing(p.global_position).get("text", "") is Callable or main.nearest_thing(p.global_position).is_empty() or str(main.nearest_thing(p.global_position).text) != "Take hold of them", "then they get up")
	b.phase = 1; b.special("hold"); await wait(.5); ok(b.brk > 0, "something that can be stopped"); b.hush = 0.0; b.take(b.brk * 1.5, p, {"nb": true}); await wait(.1); ok(b.reel > 0 and b.brk <= 0, "stopped"); var h2 := p.hp; await wait(3.4); ok(not b.dead, "and nothing comes of it")
	b.reel = 0.01; await wait(.3); b.sway_ = 0; p.invuln = 0; p.dodge_cd = 0; p.ess = 0; p.dodge(); await wait(.05); p.take(5, b, {}); ok(p.ess > 5 and b.sway_ > .05, "a near thing: %d essence" % p.ess); p.invuln = 1e9
	b.restless = true; b.sway_ = .99; b.sway(5); ok(b.reel <= 0, "a restless one does not go down by itself")
	b.restless = false; b.phase = 2; b.hp = b.mhp * .3; b.move_t = 1e9; await wait(1.0)
	while b.reel > 0: b.move_t = 1e9; await wait(.1)
	b.move_t = 1e9; while b.acting: await wait(.1)
	b.chain = 2; b.acting = false; b.move_t = 0; var seen := {}; var tt := 0.0
	while tt < 14 and b.open_ <= 0: await wait(.05); tt += .05; b.target = p; b.think = 1e9; if b.acting and not seen.has(b.last): seen[b.last] = 1
	ok(b.open_ > 0 and seen.size() >= 2, "one after another (%s), and then out of breath" % ", ".join(seen.keys())); b.remove()
func _hale():
	var b := await foe("hale"); await act(b, 1); ok(H.up_().size() == 3 and b.shell < .3, "three standards"); var h := b.hp; b.take(b.mhp * .05, p, {"nb": true}); ok(h - b.hp < b.mhp * .02, "nothing much hurts him"); await wait(1.0); var D := dead_(3, 9.0); for u in D: u.global_position = H.up_()[0].global_position + Vector3(1, 0, 0); u.dmg = 40.0
	for k in 20: if not D.any(func(u): return is_instance_valid(u) and u.target is Idol): await wait(.25)
	ok(D.any(func(u): return is_instance_valid(u) and u.target is Idol), "your dead go for them"); for u in H.up_(): u.take(u.mhp * 2.0, p, {"nb": true}); await wait(.1)
	await wait(.3); ok(b.shell == 1.0 and b.reel > 0, "and then there is only him"); b.reel = .01; await wait(.4); await act(b, 2); ok(H.fires.size() == 16 and H.mode == "man", "a ring of fire"); ok(await hurts(1.0, H.fires[0]), "it is hot"); b.remove()
func _elowen():
	var b := await foe("elowen"); await act(b, 1); ok(H.cands.size() == 6, "six candles"); b.hp = b.mhp * .5; await wait(2.0); ok(b.hp > b.mhp * .51, "they do her good (%.3f)" % (b.hp / b.mhp)); var n := 0
	for q in H.cands.duplicate(): p.global_position = q.p + Vector3(.8, 0, 0); await wait(.7); n += int(not q.lit)
	ok(n == 6 and b.reel > 0, "%d put out by hand" % n); b.reel = .01; var tt := 0.0; while H.cands.all(func(q): return not q.lit) and tt < 22: await wait(.2); tt += .2
	ok(tt < 21, "she lights one again after %.0f s" % tt); var L: Array = H.cands.filter(func(q): return q.lit); var D := dead_(1); D[0].global_position = L[0].p + Vector3(.6, 0, 0); for O: Dictionary in Field.orders: O.o = "hold"; O.at = L[0].p
	await wait(.8); ok(not L[0].lit, "one of your dead can do it"); for O: Dictionary in Field.orders: O.o = "follow"
	
	b.reel = .01; await wait(.3); await act(b, 2); ok(H.shafts.size() == 3, "three lights"); ok(await hurts(6.0), "one of them finds you"); b.remove()
func _bram():
	var b := await foe("bram"); await act(b, 1); ok(not main.atmos.override.is_empty(), "fog"); b.reel = 0; b.acting = false; b.special("stalk"); await wait(.3); ok(b.global_position.y < at.y - 50 and not b.puppet.visible, "he is not there"); var tt := 0.0; while H.up_().is_empty() and tt < 3: await wait(.05); tt += .05
	ok(H.up_().size() == 1, "eyes"); H.up_()[0].take(1e6, p, {"nb": true}); await wait(.3); ok(b.reel > 0 and b.puppet.visible and b.global_position.y > at.y - 3 and b.invuln <= 0, "you saw him first"); b.reel = .01; await wait(.4); b.acting = false; b.last = ""; b.dmg = 5.0; b.special("stalk"); tt = 0.0; while b.acting and tt < 15: await wait(.1); tt += .1
	ok(tt < 14 and b.puppet.visible and b.global_position.y > at.y - 3 and H.up_().is_empty() and b.global_position.distance_to(at) < 40, "or you do not, and he comes three times (%.0f s)" % tt)
	b.special("stalk"); await wait(.6); b.remove(); await wait(2.0); b = await foe("bram"); await act(b, 2); ok(H.fires.size() == 22, "fire"); var r0 := H.R; await wait(4.0); ok(H.R < r0 - .4, "coming in (%.1f from %.1f)" % [H.R, r0]); ok(await hurts(1.0, main.world.ground(at + Vector3(0, 0, H.R + 2))), "nobody waits outside it"); b.remove()
func _ysolde():
	var b := await foe("ysolde"); await act(b, 1); ok(H.ice.size() >= 4 and main.world.marks.has("hall"), "%d of ice" % H.ice.size()); b.dmg = 50.0; var q: Dictionary = H.ice[0]; var d: Vector3 = q.p - H.c; d.y = 0; var hid: Vector3 = main.world.ground(q.p + d.normalized() * 2.4)
	b.special("winter"); ok(not await hurts(4.6, hid), "out of the wind behind it"); await wait(.6); while H.ice.size() < 3: H._ice(5)
	b.last = ""; b.special("winter"); ok(await hurts(4.6, main.world.ground(H.c + Vector3(0, 0, 3))), "and not, in front of it"); await wait(.6); b.last = ""; b.special("winter"); await wait(.5); b.take(b.brk * 1.3, p, {"nb": true}); ok(b.reel > 0, "or stop her"); await wait(4.5); b.reel = .01; await wait(.4); await act(b, 2); b.special("lesson"); var hits := 0; var tt := 0.0; var was := 0.0; p.invuln = 0
	while b.acting and tt < 9: await wait(.05); tt += .05; p.hp = Game.max_hp(); hits += int(p.hurt > was + .05); was = p.hurt
	ok(tt < 8.5 and hits in range(1, 5), "a lesson: standing still costs %d of 4" % hits); p.invuln = 1e9; b.remove()
func _cassian():
	var b := await foe("cassian"); await act(b, 1); ok(H.up_().size() == 4 and b.shell < .4, "four of them"); b.dmg = 20.0; ok(await hurts(16.0), "each of them remembers how")
	var lt := Field.spawn("d_hale", main.world.ground(at + Vector3(3, 0, 3)), Data.UNDEAD, 24); lt.mhp = 1e6; lt.hp = 1e6; var tt := 0.0; while H.up_().any(func(u): return u.get_meta("k") == "hale") and tt < 25: await wait(.2); tt += .2
	ok(tt < 24, "Hale puts himself down, in %.0f s" % tt); for u in H.up_(): u.take(1e6, p, {"nb": true})
	await wait(.3); ok(b.shell == 1.0 and b.reel > 0, "and then he is alone"); b.reel = .01; await wait(.4); await act(b, 2); ok(not main.atmos.override.is_empty() and H.mode == "dawn", "morning"); b.remove()
func _mother():
	var b := await foe("mother"); var st0: int = Game.step; Game.step = 17; var fl: Vector3 = main.world.ground(main.where("flame")); main.boss_live = "mother"; var mid: Dictionary = main.nearest_thing(fl); main.boss_live = ""; ok(mid.is_empty() and not main.nearest_thing(fl).is_empty(), "nobody asks you the last question twice, or talks to the baker, while she is standing"); Game.step = st0
	await act(b, 1); await wait(.6); ok(H.lamps.size() == 5 and H.lamps.filter(func(q): return q.on).size() == 1, "one fire"); ok(not await hurts(3.0, H.lamps[0].p + Vector3(1.6, 0, 0)), "safe by it"); ok(await hurts(3.0, main.world.ground(at + Vector3(0, 0, -20))), "and not away from it"); var was := H.lamp_i; await wait(10.6); ok(H.lamp_i != was, "it does not stay where it is")
	await act(b, 2); var D := dead_(4, 4.0); b.special("five"); await wait(.8); ok(H.fives.size() == 4, "five of her"); ok(D.all(func(u): var d: Vector3 = b.global_position - u.global_position; return absf(wrapf(atan2(d.x, d.z) - u.rotation.y, -PI, PI)) < .4), "your dead know which"); H.fives[0].take(1e6, p, {"nb": true}); await wait(.4); ok(b.reel <= 0, "not that one"); b.take(b.mhp * .02, p, {"nb": true}); await wait(.2); ok(b.reel > 0 and H.fives.is_empty(), "that one"); b.reel = .01; await wait(.4); b.last = ""; b.special("five"); var tt := 0.0; while b.acting and tt < 14: await wait(.1); tt += .1
	ok(tt < 13 and H.fives.is_empty(), "or you never find out (%.0f s)" % tt); b.remove()
func _nan():
	var b := await foe("nan"); await act(b, 1); b.dmg = 20.0; ok(await hurts(14.0), "somebody rolls a barrel at you"); await act(b, 2); b.special("flurry"); ok(await hurts(6.0) and not b.acting, "and then she tells you off"); b.remove()
func _captain():
	var b := await foe("captain"); b.dmg = 20.0; p.global_position = main.world.ground(at + Vector3(0, 0, 9)); b.special("hook"); ok(await hurts(1.5) and p.global_position.distance_to(b.global_position) < 8.0, "hooked (%.1f away)" % p.global_position.distance_to(b.global_position)); await wait(1.5); await act(b, 1); b.acting = false; b.special("broadside"); ok(await hurts(3.5), "a broadside"); await act(b, 2); var D := dead_(12, 5.0); b.acting = false; b.special("tide"); var tt := 0.0; while b.acting and tt < 9: await wait(.1); tt += .1
	var n: int = D.filter(func(u): return u.hp < 1e6).size(); for u in D: if u.hp >= 1e6: pass
	ok(tt < 8 and n > 0 and n < 12, "the tide reaches %d of 12 (%s, %s)" % [n, H.sea(), at]); p.invuln = 1e9; b.remove()
