class_name Realm extends Node
## What there is to each land, how much of it you have had, and who is minding it for you

const TOWN := ["dunmere", "harrow", "outpost", "college", "plaza", "bone0"]; const GREAT := ["hale", "elowen", "bram", "ysolde", "cassian", ""]; const STEP := [.3, .6, 1.0]; const PAY := 240.0
const SHORE := [["weir", "isle"], ["fair"], ["sawyer"], ["harbour"], ["kings"], ["engine"]]
# what a land gives you once there is nothing left in it: name, what it does, how that is put
const WHOLE := [["The Moor Keeps You", {"ess": 40}, "+40 essence"], ["Bread, and No Mercy", {"hp": 90}, "+90 life"], ["The Wood Walks", {"spd": .06, "crit": .05}, "you are quicker, and strike true more often"], ["Cold Hands", {"minion": .12}, "your dead are 12% stronger"], ["The Keys of the City", {"cmd": 3}, "+3 command"], ["Nothing Left to Burn", {"dmg": .15}, "you hit 15% harder"]]
const WORD := ["%s sends %d souls from %s, and hopes you are well.", "%s sends %d souls from %s, and would like to know about the roof.", "%s sends %d souls from %s. Nobody has complained. Nobody has said anything at all.", "%s sends %d souls from %s, and a list.", "%s sends %d souls from %s. There was a wedding. There was no invitation, but it went very well.", "%s sends %d souls from %s. Somebody there waved.", "%s sends %d souls from %s, and a drawing.", "%s sends %d souls from %s. It rained."]
var main: Node; var given := {}; var think := 2.0; var bodies := {}

func place() -> void:
	given = {}; bodies = {}
	for r in 6:
		if Game.has("realm%d_2" % r): for k in WHOLE[r][1]: given[k] = float(given.get(k, 0.0)) + float(WHOLE[r][1][k])
		_stand(r)
func boon(k: String) -> float: return float(given.get(k, 0.0))
func tally(r: int) -> Array:
	## [what it is called, how many you have had, how many there are]
	var I: Dictionary = main.world.info; var o := []
	var add := func(t: String, L: Array) -> void: if not L.is_empty(): o.append([t, L.filter(func(k): return Game.has(k)).size(), L.size()])
	add.call("The one who holds it", ["boss_" + GREAT[r]] if GREAT[r] != "" else ["titan_done"]); add.call("Camps", I.camps.filter(func(c): return int(c.region) == r).map(func(c): return "camp_" + c.id)); add.call("Champions", Data.CHAMPIONS.keys().filter(func(k): return int(Data.CHAMPIONS[k][3]) == r))
	add.call("Sun shrines", [0, 1, 2].map(func(k): return "shrine%d_%d" % [r, k])); add.call("Chests", I.chests.filter(func(c): return int(c.region) == r).map(func(c): return c.id)); add.call("Work for the dead", main.toil.sites.filter(func(S): return S.r == r).map(func(S): return S.id)); add.call("Cellars", [0, 1, 2].map(func(k): return "cellar%d" % (r * 3 + k)))
	add.call("Barrow", ["six%d" % r]); add.call("Crypt", ["wy_b%d" % r]); add.call("Shores", SHORE[r].map(func(k): return "sh_" + k)); add.call("What was left there", SHORE[r].map(func(k): return "sx_" + k)); add.call("Out of the lake", Data.CATCH.filter(func(c): return SHORE[r].any(func(k): return Shore.ALL.find(k) == int(c[1]))).map(func(c): return "ct_" + c[0])); add.call("The restless", range(6).filter(func(k): return int(Data.RESTLESS[k][6]) == r).map(func(k): return "rest%d" % k))
	var st := range(6).filter(func(k): return main.world.region_at(main.stay.home(k).x, main.stay.home(k).z) == r)
	if not st.is_empty(): o.append(["The ones who stayed", st.filter(func(k): return main.stay.done(k) > 0).size(), st.size()])
	add.call(["", "", "The White Hart", "The Stacks", "The fall of the city", ""][r], [[], [], ["hart_done"], ["stacks_done"], ["field_done", "streets_done", "nave_done"], []][r]); return o
func share(r: int) -> float:
	var a := 0; var b := 0
	for q in tally(r): a += q[1]; b += q[2]
	return float(a) / maxi(b, 1)
func open_(r: int) -> bool: return r == 0 or Game.has(["", "w1", "w2", "w3", "w4", "w6"][r])
func check(r: int) -> void:
	if r < 0 or r > 5: return
	var k := share(r); var nm: String = Data.REGIONS[r]
	for i in 3:
		if k < STEP[i] - .0001 or Game.has("realm%d_%d" % [r, i]): continue
		Game.put("realm%d_%d" % [r, i]); Sfx.ui("quest"); Sfx.ui("bell", -8)
		match i:
			0: var n := 300 + 260 * r; Game.souls += n; Game.toast.emit("%s has begun to talk to you.   +%d souls" % [nm, n], "soul"); main.hud.hint("You have had a third of %s. From now on it tells you where things are: chests show on your compass there." % nm, 9)
			1: Game.points += 1; Game.flags["cmd_bonus"] = int(Game.flags.get("cmd_bonus", 0)) + 1; Game.toast.emit("%s does not lock its doors to you any more.   +1 command, +1 skill point" % nm, "soul")
			2:
				for b in WHOLE[r][1]: given[b] = float(given.get(b, 0.0)) + float(WHOLE[r][1][b])
				Game.points += 1; main.hud.banner(nm, "There is nothing left in it that is not yours", "%s:  %s" % [WHOLE[r][0], WHOLE[r][2]], 6.0)
		Game.changed.emit()

# ------------------------------------------------------------------ somebody to mind it
func minder(r: int) -> Dictionary: var m: Variant = Game.flags.get("mind%d" % r, {}); return m if m is Dictionary else {}
func fit() -> Dictionary:
	## the best of them who has not got a name of his own to live up to
	var L: Array = Game.roster.filter(func(e): return not e.has("bound") and not e.has("champ") and e.kind != "bone_hound"); L.sort_custom(func(a, b): return int(a.get("kills", 0)) > int(b.get("kills", 0))); return L[0] if not L.is_empty() else {}
func leave(r: int, e: Dictionary) -> void:
	if e.is_empty() or not minder(r).is_empty() or not Game.has("fallen%d" % r): return
	for u in Field.allies(): if u.entry == e: Fx.rise(u.global_position); u.remove()
	Game.roster.erase(e); Game.flags["mind%d" % r] = {"e": e, "at": Game.time, "n": 0}; Game.toast.emit("%s is minding %s" % [e.name, Data.REGIONS[r]], "quest"); if not Game.has("wd_met"): Game.put("wd_met"); main.director.voice("wd1")
	_stand(r); Game.changed.emit()
func recall(r: int) -> void:
	var m := minder(r); if m.is_empty(): return
	if Game.used() + int(Data.UNITS[m.e.kind].cost) > Game.command(): Game.toast.emit("You have nobody to spare a place for", "warn"); return
	Game.flags.erase("mind%d" % r); Game.roster.append(m.e); if not main.deep.on: Field.conscript(m.e, main.player.global_position + Field.spot(2, main.player.facing))
	if bodies.has(r) and is_instance_valid(bodies[r]): bodies[r].queue_free()
	bodies.erase(r); Game.changed.emit()
func _stand(r: int) -> void:
	var m := minder(r); if m.is_empty(): return
	var d: Dictionary = Data.UNITS[m.e.kind]; var a := Puppet.new(); a.add_to_group("state"); main.add_child(a); a.setup(d.m if d.m != "" else str(m.e.get("body", "guard")), d.get("w", ""), d.get("off", "")); a.param("undeath", 1.0); a.param("rim", Fx.rim(.2)); var c: Vector3 = main.where(TOWN[r]); var s: Vector2 = main.world.settle(Vector2(c.x + 3.5, c.z + 5.0), .7); a.global_position = main.world.at(s.x, s.y); a.rotation.y = randf_range(-.6, .6); a.play(d.get("idle", "idle"), .8, 0); bodies[r] = a
func update(dt: float) -> void:
	think -= dt; if think > 0: return
	think = 2.5; var p: Vector3 = main.player.global_position; check(main.world.region_at(p.x, p.z)); if main.fight_hold <= 0 and not main.director.on and not Game.has("wd_told") and range(5).any(func(r): return Game.has("fallen%d" % r)): Game.put("wd_told"); Game.flags["mind_t"] = Game.time; main.hud.hint("A whole land is yours, and you cannot be everywhere. Look at Lands in your book (Tab): you can leave one of your dead in charge.", 10)
	if main.fight_hold > 0 or main.director.on or main.player.dead: return
	for r in 6:
		var m := minder(r); if m.is_empty() or Game.time - float(m.at) < PAY: continue
		m.at = float(m.at) + PAY; m.n = int(m.n) + 1; if Game.time - float(m.at) > PAY * 3: m.at = Game.time
		var n := int((40 + 9 * Game.level) * (1.0 + .4 * Data.tier(m.e)) * (.6 + share(r))); Game.souls += n; m.e["kills"] = int(m.e.get("kills", 0)) + 1; Game.toast.emit((WORD[randi() % WORD.size()] as String) % [m.e.name, n, Data.REGIONS[r]], "soul")
		if int(m.n) % 5 == 0: var P: Array = Data.ITEMS.keys().filter(func(q): return not q in Game.bag and not q in Data.TOLD and Data.ITEMS[q].q <= 2); if not P.is_empty(): Game.toast.emit("There is something with it, wrapped in a shirt", "quest"); Game.give(P.pick_random())
		Game.changed.emit(); return
func markers() -> Array:
	var p: Vector3 = main.player.global_position; var r: int = main.world.region_at(p.x, p.z); if not Game.has("told") and not Game.has("realm%d_0" % r): return []
	return main.world.info.chests.filter(func(c): return int(c.region) == r and not Game.has(c.id) and absf(c.x - p.x) < 150 and absf(c.z - p.z) < 150).map(func(c): return {"pos": main.world.at(c.x, c.z), "col": Color(1, .92, .6), "s": 4.5})
