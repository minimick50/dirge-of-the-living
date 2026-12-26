extends Node
# the last four kinds of soldier, what each of them does, and what they do for you afterwards
var main: Node; var bad := 0; var p: Player; var at: Vector3
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func clear(): for u in Field.units.duplicate(): u.remove()
func foe(k: String, d: float, lv := 22) -> Unit: var u := Field.spawn(k, at + Vector3(0, 0, -d), Data.HUMAN, lv); u.awake = true; u.lag = 0; return u
func mine(k: String, d: float) -> Unit: var u := Field.spawn(k, at + Vector3(0, 0, -d), Data.UNDEAD, 22); u.mhp = 1e6; u.hp = 1e6; return u
func _ready():
	main.director.fast = true; await main.begin(true); p = Game.player; Game.level = 24; Game.step = 18; Game.difficulty = 1; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; Game.roster.clear()
	for k in ["w1", "w2", "w3", "w4", "w6", "gate"]: Game.put(k)
	for c in main.camps: Game.put("camp_" + c)
	at = main.world.ground(main.where("start") + Vector3(4, 0, 4)); p.global_position = at; clear(); p.invuln = 1e9; await wait(.5)
	# who is where
	var seen := {4: {}, 5: {}}; for c in main.world.info.camps: if int(c.region) >= 4: for l in main.garrison(c): seen[int(c.region)][Data.LETTER[l]] = 1
	ok(seen[4].has("vesper") and seen[4].has("halberdier"), "Dawnhold: %s" % [seen[4].keys()]); ok(seen[5].has("arbalest") and seen[5].has("stoker"), "the Ashfields: %s" % [seen[5].keys()])
	for k in ["vesper", "halberdier", "arbalest", "stoker"]: var r: String = Data.UNITS[k]["raise"]; ok(Data.TIERS.has(r) and ResourceLoader.exists("res://assets/icons/un_%s.png" % r) and Data.UNITS[r].has("desc"), "%s becomes %s" % [Data.UNITS[k].n, Data.UNITS[r].n])
	var mt := foe("stoker", 6); mt.awake = false; mt.think = 0; mt.def.spd = 0; mt.def.erase("spout"); await wait(1.2); ok(Game.has("tip_stoker"), "you are told about each of them once"); clear()
	ok(["vesper", "arbalest", "woman", "mage"].all(func(k): return Data.person(k).name.get_slice(" ", 0) in Data.FIRST_F) and Data.person("stoker").name.get_slice(" ", 0) in Data.FIRST_M, "everybody has a name of their own sort")
	# the lamp
	var v := foe("vesper", 5); var s := mine("skeleton", 3); var far := mine("skeleton", -9); v.def.spd = 0; far.def.spd = 0; s.dmg = 0; await wait(2.0); ok(s.hp < 1e6 and v.lamp != null, "her lamp burns what stands in it (%d)" % int(1e6 - s.hp)); ok(far.hp == 1e6, "   and nothing that does not"); clear()
	# the pole
	var h := foe("halberdier", 6); var a := mine("skeleton", 1); var b := mine("skeleton", 2.4); for u in [a, b]: u.def.spd = 0; u.dmg = 0
	h.target = a; h.skill_t = 0; h.lunge(); await wait(1.2); ok(a.hp < 1e6 and b.hp < 1e6, "one lunge, and everybody on the way (%d, %d)" % [int(1e6 - a.hp), int(1e6 - b.hp)]); clear()
	# the bolt
	var home := at; for z in [40, 60, 80, 100, 120]: if main.world.clear(home + Vector3(0, 1.2, z), home + Vector3(0, 1.2, z - 16), 1.2): at = main.world.ground(home + Vector3(0, 0, z)); break
	p.global_position = at + Vector3(4, 0, 4); var x := foe("arbalest", 14); var line := [mine("skeleton", 2), mine("skeleton", 4), mine("skeleton", 6)]; for u in line: u.def.spd = 0; u.dmg = 0
	x.target = line[0]; x.think = 9; x.rotation.y = 0; x.swing(); await wait(1.9); ok(line.all(func(u): return u.hp < 1e6), "one bolt goes through three of them (%s)" % [line.map(func(u): return int(1e6 - u.hp))]); clear(); at = home; p.global_position = at
	# the furnace, and what is on his back
	var f := foe("stoker", 5); var g := [mine("skeleton", 1.5), mine("skeleton", 2.5)]; for u in g: u.def.spd = 0; u.dmg = 0
	f.target = g[1]; f.rotation.y = 0; f.think = 9; f.swing(); await wait(2.4); ok(g.all(func(u): return u.hp < 1e6), "a long breath of fire"); var pal := foe("guard", 6.5); pal.def.spd = 0; var was: float = pal.hp; f.take(1e7, p); ok(f.dead, "he falls"); await wait(1.4); ok(pal.hp < was or pal.dead, "   and his tank does not mind whose side anybody is on"); ok(is_instance_valid(f) and not f.gone, "   there is still enough of him to raise"); clear()
	var q := foe("arbalest", 4); q.puppet.play("xbow", 1.0, 0, true); q.puppet.anim.seek(.7, true); await get_tree().process_frame; var hb: Basis = (q.puppet.held.R.get_child(0) if q.puppet.held.R is BoneAttachment3D else q.puppet.held.R).global_transform.basis.orthonormalized(); ok(absf(hb.y.y) < .12, "it is held level (%.2f)" % hb.y.y); clear()
	# yours

	for k in ["vesper", "halberdier", "arbalest", "stoker"]:
		Field.corpses.clear(); Game.roster.clear(); var c := foe(k, 3); c.def.erase("tank"); c.die(p); await wait(1.6); Field.raise(c, true); await wait(2.4); var L := Field.allies(); ok(L.size() == 1 and L[0].kind == Data.UNITS[k]["raise"], "%s gets up as %s" % [k, L[0].kind if L.size() else "nothing"]); if L.is_empty(): continue
		var m: Unit = L[0]; m.mhp = 1e6; m.hp = 1e6; var t := foe("guard", 9); t.mhp = 1e6; t.hp = 1e6; t.dmg = 0; t.def.erase("block"); await wait(7.0); ok(t.hp < 1e6, "   and fights for you (%d in 7 s)" % int(1e6 - t.hp)); ok(k != "vesper" or t.curse > 0, "   her lamp slows the living" if k == "vesper" else "   (%s)" % m.kind); clear()
	print("RESULT failures: ", bad); get_tree().quit()
