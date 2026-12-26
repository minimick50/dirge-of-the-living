extends Node
# the fourth school. part=ill|spells|forms|path|page
var main: Node; var bad := 0; var p: Player; var at := Vector3.ZERO
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t).timeout
func foe(k: String, z: float, x := 0.0) -> Unit: var u := Field.spawn(k, main.world.ground(at + Vector3(x, 0, -z)), Data.HUMAN, 14); u.def.spd = 0.0; u.dmg = 0.01; u.skill_t = 1e9; u.heal_t = 1e9; u.def.erase("block"); return u
func clear():
	for u in Field.units.duplicate() + Field.corpses.duplicate(): if is_instance_valid(u): u.remove()
	for q in Field.root.get_children(): if q is Miasma or q is Plague.Rats or q is Plague.Crows or q is Plague.Hearse: q.queue_free()
	await wait(.1)
func ready_(): p.cds.clear(); p.ess = 999.0; p.act_t = 0; p.global_position = main.world.ground(at); p.yaw = 0; p.pitch = -.12; await wait(.15)
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); p = Game.player; Game.level = 20; Game.step = 12; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; main.legend.hunt_t = 1e9; p.invuln = 1e9; for c in main.camps: Game.put("camp_" + c)
	Game.roster.clear(); at = main.world.ground(main.where("start") + Vector3(14, 0, -34)); at = main.world.ground(at); await clear(); await ready_(); await wait(.2); await call("_" + str(main.auto.get("part", "ill"))); print("RESULT failures: ", bad); get_tree().quit()
func _ill():
	var u := foe("guard", 6); var h := u.hp; u.ail(1); await wait(2.2); ok(u.sick == 1 and u.hp < h, "ill: %d in two seconds" % int(h - u.hp)); var a := h - u.hp; h = u.hp; u.ail(4); await wait(2.2); ok(u.sick == 5 and h - u.hp > a * 3, "and worse: %d" % int(h - u.hp)); u.ail(3); ok(u.sick == 5, "but there is only so ill that you can be"); await wait(8.4); ok(u.sick == 0 or u.dead, "it passes")
	await clear(); var s := foe("sentinel", 6); s.ail(3); ok(s.sick == 0, "not stone"); var m := Field.spawn("skeleton", main.world.ground(at + Vector3(2, 0, 0)), Data.UNDEAD, 20); m.ail(3); ok(m.sick == 0, "not yours")
	Game.skills["carrier"] = 2; var L := [foe("guard", 8), foe("guard", 8, 2), foe("guard", 8, -2), foe("guard", 8, 14)]; L[0].ail(3); L[0].hp = .5; await wait(.8); ok(L[0].dead and L[1].sick == 2 and L[2].sick == 2 and L[3].sick == 0, "and then it is somebody else's"); Game.skills.erase("carrier")
	await clear(); var d := foe("knight", 6); d.dmg = 100; var hit := d.hit(); Game.skills["fever"] = 4; d.ail(1); ok(d.hit() < hit * .8, "they do not hit as hard"); Game.skills.erase("fever"); var k := Game.kills; d.hp = .2; await wait(.8); ok(d.dead and Game.kills == k + 1, "and it is you who gets the credit"); ok(int(Game.flags.ailed) > 4, "%d so far" % int(Game.flags.ailed))
	Game.skills["stench"] = 3; await clear(); var v := foe("guard", 3); v.mhp = 9e4; v.hp = 9e4; var z := Field.spawn("zombie", main.world.ground(at + Vector3(0, 0, -1.5)), Data.UNDEAD, 20); for i in 60: if v.sick == 0 and not z.dead: await wait(1.0)
	ok(v.sick > 0 or z.dead, "they carry it")
func _spells():
	for s in Data.SKILLS: if Data.SKILLS[s].t == 3: Game.skills[s] = 2
	await ready_(); var L := [foe("guard", 6), foe("guard", 7, 1.5), foe("guard", 7, -1.5)]; ok(p.cast("miasma"), "miasma"); await wait(4.0); ok(L.any(func(u): return u.sick > 0 or u.dead), "%d of them have it" % L.filter(func(u): return is_instance_valid(u) and (u.sick > 0 or u.dead)).size())
	await clear(); await ready_(); L = [foe("knight", 7), foe("knight", 11, 1), foe("knight", 15, -1)]; ok(p.cast("swarm"), "rats"); await wait(2.6); ok(L.filter(func(u): return u.hp < u.mhp).size() >= 2, "%d bitten" % L.filter(func(u): return u.hp < u.mhp).size())
	await clear(); await ready_(); ok(not p.cast("lancet"), "nobody is ill"); await ready_(); var u := foe("knight", 7); u.ail(5); var h := u.hp; ok(p.cast("lancet"), "the lancet"); await wait(.3); ok(h - u.hp > 60, "all at once: %d" % int(h - u.hp)); await wait(.3); ok(u.sick == 0 or u.dead, "and that is that")
	await clear(); await ready_(); u = foe("knight", 9); var c := foe("guard", 9, 2); c.die(p); await wait(.2); ok(p.cast("crows"), "crows"); var souls := Game.souls; await wait(6.0); ok(u.hp < u.mhp and Game.souls > souls, "they are at the guard, and the other one: %d souls" % (Game.souls - souls)); await wait(6.0); ok(not Field.root.get_children().any(func(q): return q is Plague.Crows), "and gone")
	await clear(); await ready_(); u = foe("knight", 10); for i in 4: foe("guard", 6 + i * 4, 2.5).die(p)
	await wait(.3); ok(p.cast("cart"), "the cart"); await wait(7.5); var n := Field.allies().filter(func(q): return q.kind == "shade").size(); ok(n >= 3, "%d passengers" % n); ok(u.hp < u.mhp or u.dead, "over the knight"); await wait(2.0); ok(not Field.root.get_children().any(func(q): return q is Plague.Hearse), "and it goes")
	await clear(); await ready_(); L = []; for i in 6: L.append(foe("guard", 8 + i, i - 3.0))
	ok(p.cast("black"), "the Black Day"); await wait(3.0); ok(L.all(func(q): return not is_instance_valid(q) or q.dead or q.sick > 0) and main.atmos.dusk > .5, "everybody"); var q: Unit = L.filter(func(w): return is_instance_valid(w) and not w.dead)[0]; h = q.hp; q.heal(50); ok(q.hp <= h, "and nobody mends"); await wait(16.0); ok(Field.black <= 0, "and then the sun"); ok(Field.allies().size() > 0, "%d got up" % Field.allies().size())
func _forms():
	for s in Data.SKILLS: if Data.SKILLS[s].t == 3: Game.skills[s] = 3
	for z in 20:
		var s: String = ["miasma", "swarm", "lancet", "crows", "cart"][z / 4]; var f := 1 + z / 2 % 2; var full := z % 2 == 1
		await clear(); await ready_(); Game.practice[s] = Data.PR[s][1 if full else 0]; Game.forms[s] = f; var L := []; for i in 5: L.append(foe("knight" if i < 3 else "guard", (6 if s + str(f) != "miasma2" else 2) + i * (2.2 if s != "miasma" else 1.2), (i % 3 - 1) * 1.8))
		for u in L: if s == "lancet": u.ail(4)
		L[4].die(p); L[3].die(p); p.hp = 40; await wait(.2); var c := p.cast(s); await wait({"cart": 8.5, "crows": 5.0, "miasma": 5.0, "swarm": 5.0}.get(s, 2.6)); var hurt := L.slice(0, 3).filter(func(u): return not is_instance_valid(u) or u.dead or u.hp < u.mhp).size(); var F: Array = Data.FORMS[s][f - 1]; ok(c and hurt > 0, "      %s%s: %d hurt, %d on your side, life %d" % [F[0], ", in full" if full else "", hurt, Field.allies().size(), int(p.hp)])
func _path():
	Game.put("path", "plague"); Fx.tune(); p.dress(); ok(Fx.SOUL == Fx.HUES["plague"], "your colour"); var b := Plague.bite(); Game.put("path", "bone"); ok(b > Plague.bite() * 1.25, "worse than anybody else's"); Game.put("path", "plague"); var u := foe("guard", 6); u.ail(1); u.hp = u.mhp * .5; var h := u.hp; u.heal(40); ok(u.hp == h, "nobody who is sick can be mended"); var n := 0
	for i in 40: var q := foe("guard", 6 + i % 5, i % 7 - 3); q.ail(1); q.die(p)
	await wait(.6); n = Field.allies().size(); ok(n > 1 and n < 22, "%d of forty got up" % n); main.menu.paths(); await get_tree().process_frame; ok(main.menu.page == "altar", "the page"); main.menu.close()
	var keep := Game.points; Game.points = 4; ok(Game.can_learn("miasma") and Game.learn("miasma") and "miasma" in Game.bar, "learnt"); Game.respec(); ok(Game.rank("miasma") == 0 and Game.points == 4, "and unlearnt: %d" % Game.points); Game.points = keep
	for a in Data.SKILLS: var d: Dictionary = Data.SKILLS[a]; if d.t == 3: ok(ResourceLoader.exists("res://assets/icons/sk_%s.png" % a) and (not Data.PR.has(a) or range(2).all(func(i): return ResourceLoader.exists("res://assets/icons/fm_%s%d.png" % [a, i + 1])) and Data.FORMS.has(a)), "      a picture for %s" % a)
	for id in Data.ITEMS: if not ResourceLoader.exists("res://assets/icons/it_%s.png" % id): ok(false, "      no picture for %s" % id)
	for k in Data.TIERS: if not ResourceLoader.exists("res://assets/icons/un_%s.png" % k): ok(false, "      no picture for %s" % k)
