extends Node
# the Lands page: every land counts to its full number, the three rewards come once and at the right time, a servant can be left in charge, sends souls, survives a save, and comes back
var main: Node; var bad := 0
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t).timeout
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); var p: Player = Game.player; var Q: Realm = main.realm; p.invuln = 1e9; Game.level = 30; main.patrol = 1e9; main.life.evt = 1e9; main.notice.due = 1e9; await wait(.5)
	for r in 6:
		var L: Array = Q.tally(r); var tot := 0; for q in L: tot += q[2]
		print("      %s  %d%% of %d: %s" % [Data.REGIONS[r], int(Q.share(r) * 100), tot, ", ".join(L.map(func(q): return "%s %d/%d" % q))]); ok(tot >= 20 and L.any(func(q): return q[0] == "Cellars" and q[2] == 3) and L.any(func(q): return (q[0] as String).begins_with("Work") and q[2] == 7), "   there is enough in it")
	var keys := func(r: int) -> Array:
		var I: Dictionary = main.world.info; var o := ["six%d" % r]; if Realm.GREAT[r] != "": o.append("boss_" + Realm.GREAT[r])
		else: o.append("titan_done")
		for c in I.camps: if int(c.region) == r: o.append("camp_" + c.id)
		for c in I.chests: if int(c.region) == r: o.append(c.id)
		for k in Data.CHAMPIONS: if int(Data.CHAMPIONS[k][3]) == r: o.append(k)
		for k in 3: o.append_array(["shrine%d_%d" % [r, k], "cellar%d" % (r * 3 + k)])
		for S in main.toil.sites: if S.r == r: o.append(S.id)
		for k in Realm.SHORE[r]: o.append("sh_" + k)
		for k in 6: if int(Data.RESTLESS[k][6]) == r: o.append("rest%d" % k)
		o.append_array([[], [], ["hart_done"], ["stacks_done"], ["field_done", "streets_done", "nave_done"], []][r]); return o
	var K: Array = keys.call(1); var souls := Game.souls; var pts := Game.points; var cmd := Game.command(); var hp := Game.max_hp(); var got := []
	for i in K.size():
		if K[i] == "titan_done": continue
		Game.put(K[i]); Q.check(1)
		for s in 3: if Game.has("realm1_%d" % s) and not s in got: got.append(s); print("      step %d at %d%%" % [s, int(Q.share(1) * 100)])
	for k in 6: Game.flags["sy_%d" % k] = 1
	Q.check(1); print("      now %d%%" % int(Q.share(1) * 100)); ok(Game.has("realm1_0") and Game.has("realm1_1"), "a third, and more than half"); ok(Game.souls > souls and Game.points > pts and Game.command() == cmd + 1, "paid: %d souls, %d points, %d command" % [Game.souls - souls, Game.points - pts, Game.command() - cmd]); if Q.share(1) >= .999: ok(Game.has("realm1_2") and Game.max_hp() >= hp + 90, "all of it: life %d, was %d" % [Game.max_hp(), hp])
	var s2 := Game.souls; Q.check(1); ok(Game.souls == s2, "and only once"); Game.roster.clear(); var e := {"kind": "skeleton", "src": "guard", "name": "Hob", "epi": "", "lv": 0, "kills": 40, "id": Game.next_id}; Game.next_id += 1; Game.roster.append(e); Field.muster(p.global_position); await wait(.4); Q.leave(1, Q.fit()); ok(Q.minder(1).is_empty(), "nobody minds a land that has not fallen"); Game.put("fallen1"); main.menu.book("lands"); await wait(.3); ok(main.menu.page == "lands", "the page opens"); main.menu.close(); Q.leave(1, Q.fit()); await wait(.4)
	ok(not Q.minder(1).is_empty() and Game.roster.is_empty() and Field.allies().is_empty(), "Hob is in charge"); s2 = Game.souls; Game.toast.connect(func(t, _k): print("         > ", t)); Game.time += Realm.PAY + 1; for i in 40: if Game.souls == s2: main.fight_hold = 0.0; await wait(.2)
	ok(Game.souls > s2, "and sends %d" % (Game.souls - s2)); Game.save_game(); Game.flags.erase("mind1"); Game.load_game(); await wait(.2); ok(str(Q.minder(1).get("e", {}).get("name", "")) == "Hob", "the save remembers him"); Q.recall(1); await wait(.3); ok(Q.minder(1).is_empty() and Game.roster.size() == 1, "he comes when he is called")
	print("RESULT failures: ", bad); get_tree().quit()
