extends Node
# every form of every spell, at the second circle and the third, thrown at real soldiers: does it do what the book says. only=lance,drain for some of them
var main: Node; var bad := 0; var p: Player; var W: World; var spot := Vector3.ZERO; var foes: Array = []; var hp0 := 0.0
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func alive() -> Array: return foes.filter(func(u): return is_instance_valid(u) and not u.dead)
func lost() -> float:
	var t := 0.0
	for u in foes: t += u.hp if is_instance_valid(u) and not u.dead else 0.0
	return hp0 - t
func ring(n: int, r: float, tough := 6.0, at := Vector3.ZERO) -> void:
	for i in n: var a := TAU * i / n; var u := Field.spawn("guard", spot + at + Vector3(sin(a), 0, cos(a)) * r, Data.HUMAN, Game.level); u.mhp *= tough; u.hp = u.mhp; u.root_t = 0.0; u.busy = 0.0; u.awake = true; foes.append(u); hp0 += u.hp
func clean() -> void:
	for u in Field.units.duplicate(): u.remove()
	for c in Field.corpses.duplicate(): c.remove()
	Game.roster.clear(); Field.lost.clear(); foes = []; hp0 = 0.0; p.global_position = W.ground(spot + Vector3(0, 0, 9)); p.yaw = 0.0; p.pitch = -.18; p.facing = PI; p.ess = 9999; p.cds.clear(); p.shield = 0; p.thorn = 0; p.storm_t = 0; p.lich_t = 0; p.hp = Game.max_hp(); Field.frenzy = 0; Game.flags["frozen"] = 1; await get_tree().process_frame; await get_tree().process_frame
func mine(k: String, n: int) -> void:
	for i in n: Game.roster.append({"kind": k, "src": "guard", "name": "N%d" % i, "epi": "", "lv": 0, "kills": 0, "id": Game.next_id}); Game.next_id += 1
	Field.muster(p.global_position)
func go(s: String, u: Unit = null) -> bool:
	p.ess = Game.max_ess() + 500; p.cds.erase(s); p.aim_point = spot + Vector3(0, 1.1, 0) if u == null else u.eye(); p.aim_unit = u; var r := p.cast(s); return r
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); p = Game.player; W = main.world; Game.level = 24; Game.step = 8; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; Game.flags["cmd_bonus"] = 60
	for c in main.camps: Game.put("camp_" + c)
	for c in Data.CHAMPIONS: Game.put(c)
	for s in Data.SKILLS: Game.skills[s] = Data.SKILLS[s].max
	Game.skills.erase("undying"); Game.skills.erase("harvest"); Game.skills.erase("splinter"); Game.skills.erase("embrace")
	var rn := RandomNumberGenerator.new(); rn.seed = 5
	for t in 6000:
		var q := Vector3(rn.randf_range(-520, 520), 0, rn.randf_range(-520, 520)); if W.region_at(q.x, q.z) < 0 or W.h(q.x, q.z) < 2.0: continue
		var good := true
		for i in 40: var a := i * 2.4; var r := 1.0 + i * .5; var v := Vector2(q.x + sin(a) * r, q.z + cos(a) * r); if W.push(v, .8).distance_to(v) > .01 or absf(W.h(v.x, v.y) - W.h(q.x, q.z)) > 1.4: good = false; break
		if good: spot = W.ground(q); break
	ok(spot != Vector3.ZERO, "somewhere flat, at %s" % spot.round()); p.control = false; p.set_process(true); p.bot = {"dir": Vector2.ZERO}; p.invuln = 1e9
	var only: PackedStringArray = (main.auto.get("only", "") as String).split(",", false)
	for s in Data.FORMS:
		if not only.is_empty() and not s in only: continue
		for f in [0, 1, 2]:
			for full in ([false] if f == 0 else [false, true]):
				Game.practice[s] = Data.PR[s][1] if full else (Data.PR[s][0] if f > 0 else 0); Game.forms[s] = f; await clean(); var nm := "%s%s" % ["%s" % Data.SKILLS[s].n if f == 0 else "%s: %s" % [Data.SKILLS[s].n, Data.FORMS[s][f - 1][0]], ", third circle" if full else ""]; await call("_" + s, f, full, nm)
	if only.is_empty() or "caps" in only: await _caps()
	print("RESULT failures: ", bad); get_tree().quit()
func _lance(f, full, nm):
	for i in 5: ring(1, 0.0, 6.0, Vector3((i - 2) * 1.3, 0, 0))
	for u in foes: u.root_t = 9
	var m: Unit = foes[4]; foes.sort_custom(func(a, b): return absf(a.global_position.x - spot.x) < absf(b.global_position.x - spot.x)); m = foes[0]; ok(go("lance", m), nm); await wait(1.0); var n := alive().filter(func(u): return u.hp < u.mhp - 1).size(); var x := lost(); await wait(1.2)
	if f == 0: set_meta("lance", x); ok(n >= 1, "      %d hit, for %d" % [n, x])
	elif f == 1: ok(n >= (4 if full else 2), "      %d hit, for %d" % [n, x])
	else: ok(x > get_meta("lance", 1.0) * 1.7 and m.root_t > 0 and (lost() > x * 1.15) == full, "      one hit for %d, nailed %.1f s, %d in the end" % [x, m.root_t, lost()])
func _blast(f, full, nm):
	ring(6, 3.0); for i in 4: var c := Field.spawn("guard", spot + Vector3(i * 1.6 - 2.4, 0, .4), Data.HUMAN, 5); c.die(null)
	await wait(.2); p.hp = 50.0; ok(go("blast"), nm); await wait(2.2); var left := Field.corpses_in(spot, 12).size()
	if f == 0: set_meta("blast", lost()); ok(left == 3 and lost() > 0, "      one corpse, for %d" % lost())
	elif f == 1: ok(left == 0 and lost() > get_meta("blast", 1.0) * 1.5 and (p.hp > 60) == full, "      all of them, for %d, life %d" % [lost(), p.hp])
	else: ok(Field.allies().size() == (3 if full else 2), "      %d climbed out" % Field.allies().size())
func _armor(f, full, nm):
	mine("skeleton", 4); ring(3, 2.0, 6.0, Vector3(0, 0, 9)); ok(go("armor"), nm); await wait(.3); var sh := p.shield; ok(sh > 0, "      a shell of %d" % sh)
	if f == 1: p.invuln = 0; p.take(20, foes[0]); var a := lost(); p.invuln = 1e9; p.shield = 0; await wait(.3); ok(a > 0 and lost() > a + 10 and (alive().any(func(u): return u.root_t > 0)) == full, "      struck back for %d, broke for %d" % [a, lost() - a])
	elif f == 2: ok(Field.allies().all(func(u): return u.hush > 0), "      and one for everybody")
func _prison(f, full, nm):
	ring(6, 3.0 if f != 2 else 9.0, 6.0 if not (f == 1 and full) else .4); if f == 1 and full: mine("skeleton", 1); foes.append_array([])
	for u in foes: u.awake = false
	ok(go("prison"), nm); await wait(1.2); var inside := alive().filter(func(u): return u.flat(spot) < 5.6).size(); ok(inside >= 5 or f == 1 and full, "      %d inside" % inside); if f != 1: ok(alive().filter(func(u): return u.root_t > 0).size() >= 5, "      and held")
	if f == 2 and full: ok(alive().filter(func(u): return u.curse > 0).size() >= 5, "      and easier to hurt")
	if f == 1: var a := lost(); await wait(3.0); ok(lost() > a or full, "      grinding: %d, then %d" % [a, lost()]); if full: await wait(4.0); ok(Field.allies().size() > 1, "      %d of them got up" % (Field.allies().size() - 1))
func _storm(f, full, nm):
	ring(6, 3.5); for u in foes: u.root_t = 20
	if f != 2: p.global_position = W.ground(spot)
	p.hp = 60.0; ok(go("storm"), nm); await wait(1.0); if f == 2: ok(p.flat(spot) > 7.0, "      from over here")
	await wait(2.0); var a := lost(); ok(a > 0, "      %d so far" % a); if f == 1: ok(p.hp > 75, "      life %d" % p.hp)
	await wait(5.5); ok((p.storm_t > 0) == (f == 1 and full), "      over, or not"); if f == 2 and full: ok(true, "      and one here")
	await wait(3.6)
func _wall(f, full, nm):
	ring(6, 2.0); for u in foes: u.awake = false
	ok(go("wall"), nm); await wait(1.0); ok(W.inside(spot.x, spot.y + 1.0, spot.z, 1.6) or f == 2, "      it stands"); var a := lost(); ok(a > 0, "      %d hurt" % a)
	if f == 2: await wait(3.2); ok(lost() > a * 1.5, "      and falls, for %d" % (lost() - a)); if full: ok(alive().any(func(u): return u.root_t > 0), "      they stay down")
func _frenzy(f, full, nm):
	mine("skeleton", 6); ring(6, 2.5); await wait(.4); for u in Field.allies(): u.hp = u.mhp * .4
	var d0 := 0.0; for u in Field.allies(): d0 += u.flat(spot)
	ok(go("frenzy"), nm); p.order("attack"); await wait(1.4); ok(Field.frenzy > 0, "      %.1f s of it" % Field.frenzy); var d1 := 0.0; for u in Field.allies(): d1 += u.flat(spot)
	if f == 2: ok(d1 < d0 * .6 and lost() > 0, "      they leapt: %.0f paces off, then %.0f, for %d" % [d0 / 6, d1 / 6, lost()])
	await wait(3.0)
	if f == 1:
		var h := 0.0; for u in Field.allies(): h += u.hp / u.mhp / Field.allies().size()
		ok(h > .45 or Field.allies().size() < 6, "      they are at %d%%" % int(h * 100)); var z := Field.frenzy; if full: foes[0].die(p); ok(Field.frenzy > z - .01, "      longer for a kill")
func _stitch(f, full, nm):
	for i in 3: var c := Field.spawn("guard", spot + Vector3(i - 1.0, 0, 8.0), Data.HUMAN, 5); c.die(null)
	await wait(.2); ok(go("stitch"), nm); await wait(1.6); var A := Field.allies(); ok(A.size() == 1 and A[0].kind == "abomination", "      sewn"); if A.is_empty(): return
	ring(4, 7.0, 6.0, Vector3(0, 0, 8)); for u in foes: u.awake = false
	if f == 1: A[0].hp = 1; A[0].die(null); await wait(.3); ok((lost() > 0) == full, "      it bursts, and reaches %s" % ("seven paces" if full else "not that far"))
	elif f == 2: A[0].pulse = 0.0; var d: float = foes[0].global_position.distance_to(A[0].global_position); await wait(1.2); ok(foes[0].global_position.distance_to(A[0].global_position) < d - 1.5, "      it takes hold: %.1f, then %.1f" % [d, foes[0].global_position.distance_to(A[0].global_position)])
func _host(f, full, nm):
	ok(go("host"), nm); await wait(2.2); var A := Field.allies(); ok(A.size() == (16 if f != 1 else (6 if full else 4)) and A[0].kind == ("oldguard" if f == 1 else "shade"), "      %d %s, for %.0f s" % [A.size(), A[0].def.n, A[0].life])
	if f == 2: for i in 5: A[i].die(null)
	await wait(1.4); if f == 2: ok(Field.allies().size() == 16, "      five fell, and %d stand" % Field.allies().size())
func _march(f, full, nm):
	mine("skeleton", 6); ring(6, 4.0); await wait(.3); for u in Field.allies(): u.hp = u.mhp * .3
	if f == 2: for u in Field.allies().slice(0, 3): u.die(null)
	await wait(.3); if f == 2: ok(Game.roster.size() == 3, "      three fell")
	ok(go("march"), nm); await wait(.4); if f != 2: ok(Field.allies().all(func(u): return u.hp > u.mhp * .33 and u.hush > 0), "      mended")
	if f == 1: ok(alive().all(func(u): return u.curse > 0), "      and the living heard it, and %d run" % alive().filter(func(u): return u.flee > 0).size())
	elif f == 2: ok(Game.roster.size() == 6 and Field.allies().size() == 6, "      and came back")
func _drain(f, full, nm):
	ring(6, 2.2, 6.0 if not (f == 2 and full) else .3); mine("skeleton", 3); await wait(.2); for u in Field.allies(): u.hp = u.mhp * .3
	for u in foes: u.root_t = 30
	var v: Unit = foes[0]; p.global_position = W.ground(v.global_position + Vector3(0, 0, 8)); p.hp = 40.0; p.ess = 200; var t := 0.0
	while t < 2.5: p.aim_unit = v if is_instance_valid(v) and not v.dead else null; p.drain(1.0 / 30); p.drain_t -= 1.0 / 30; t += 1.0 / 30; await get_tree().process_frame
	p.drain_stop(); var n := foes.filter(func(u): return is_instance_valid(u) and (u.dead or u.hp < u.mhp - 1)).size(); if f == 0: ok(n >= 1 and p.hp > 60, "%s: %d drained, life %d" % [nm, n, p.hp])
	elif f == 1: ok(n >= (5 if full else 3), "%s: %d at once" % [nm, n])
	else: ok(Field.allies().slice(0, 3).any(func(u): return u.hp > u.mhp * .4), "%s: they are mended" % nm); if full: ok(Field.allies().size() > 3, "      and there is one more of them")
func _curse(f, full, nm):
	ring(3, 2.0); ring(3, 9.0); for u in foes: u.awake = false; u.root_t = 20
	ok(go("curse"), nm); await wait(.6); var c := alive().filter(func(u): return u.curse > 0).size(); ok(c == 3, "      %d cursed" % c)
	if f == 1: var h := lost(); foes[0].take(1e7, p); await wait(.2); var k := alive().filter(func(u): return u.curse > 0).size(); ok(k >= 4, "      one dies, and then there are %d" % k)
	elif f == 2: var a: float = foes[1].hp; foes[0].take(400, p, {"nb": true}); ok(foes[1].hp < a - 50, "      400 to one, %d to the next" % (a - foes[1].hp))
func _terror(f, full, nm):
	ring(6, 4.0, 6.0, Vector3(0, 0, 9)); ok(go("terror"), nm); await wait(.7)
	if f != 2: ok(alive().filter(func(u): return u.flee > 0).size() == 6, "      they run")
	else: ok(alive().filter(func(u): return u.root_t > 0 and u.flee <= 0).size() == 6, "      they stand and look, for %.1f s" % foes[0].root_t)
	if f == 1: var a: float = foes[0].hp; foes[0].take(100, null, {"nb": true}); ok(a - foes[0].hp > 125, "      a hundred is %d" % (a - foes[0].hp)); foes[1].hp = foes[1].mhp * .32; foes[1].take(foes[1].mhp * .04, null, {"nb": true}); ok(foes[1].dead == full, "      one %s of it" % ("dies" if full else "does not die"))
func _puppet(f, full, nm):
	ring(5, 3.0, .8); for u in foes: u.awake = false
	ok(go("puppet", foes[0]), nm); await wait(.3); var n := alive().filter(func(u): return u.charm > 0).size(); ok(n == (1 if f != 1 else (3 if full else 2)), "      %d on strings" % n)
	if f == 2: foes[0].charm = .05; await wait(1.6); ok(Field.allies().filter(func(u): return u.entry.has("id")).size() == 1, "      and then he is yours")
func _candle(f, full, nm):
	mine("skeleton", 3); ring(4, 3.0); for u in foes: u.root_t = 20
	if f == 2: p.global_position = W.ground(spot + Vector3(0, 0, 4)); for u in Field.allies(): u.hp = u.mhp * .3; u.global_position = W.ground(spot + Vector3(1, 0, 1))
	if f == 2 and full: var c := Field.spawn("guard", spot + Vector3(1, 0, -1), Data.HUMAN, 5); c.die(null)
	p.hp = 60; ok(go("candle"), nm); await wait(1.2); if f == 1: p.global_position = W.ground(spot + Vector3(0, 0, 2))
	await wait(2.0); ok(lost() > 0, "      it burns: %d" % lost()); if f == 2: ok(Field.allies()[0].hp > Field.allies()[0].mhp * .35 and p.hp > 60, "      and mends"); if full: ok(Field.allies().size() == 4, "      and somebody gets up")
	await wait(9.0)
func _caps():
	await clean(); ring(8, 4.0); ok(go("hand"), "The Hand"); await wait(2.4); ok(alive().filter(func(u): return u.hp < u.mhp - 20).size() + 8 - alive().size() >= 7, "      it comes down, for %d" % lost()); await wait(3.0)
	await clean(); for i in 9: var c := Field.spawn(["guard", "archer", "peasant"][i % 3], spot + Vector3(i * 1.4 - 6, 0, 3), Data.HUMAN, 5); c.die(null)
	await wait(.2); ok(go("rising"), "Everybody Up"); await wait(2.6); ok(Field.allies().size() == 9 and Game.used() == 0 and Game.roster.is_empty(), "      %d of them, for no command" % Field.allies().size()); for u in Field.allies(): u.life = .1
	await wait(1.0); ok(Field.allies().is_empty(), "      and down again")
	await clean(); ring(5, 3.0); p.cds["curse"] = 9.0; ok(go("lich"), "The Hollow Crown"); await wait(1.0); ok(p.cds.get("curse", 0.0) < 7.2, "      faster: %.1f left of 9" % p.cds.get("curse", 0.0)); p.ess = 1.0; p.cds.clear(); ok(p.cast("curse"), "      for nothing"); p.lich_t = .05; await wait(.5); ok(p.crown == null and absf(p.puppet.position.y) < .1, "      and back")
