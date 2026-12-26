extends Node
# the places that want the right pair of hands: refused without them, done with them, nobody left standing about afterwards, and what is behind each. land=0..5
var main: Node; var bad := 0; var p: Player; var T: Toil
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func crew(k: Array): Game.roster.clear(); for q in k: Game.roster.append({"kind": q, "src": "guard", "name": "N%d" % Game.next_id, "epi": "", "lv": 0, "kills": 0, "id": Game.next_id}); Game.next_id += 1
func _ready():
	main.director.fast = true; await main.begin(true); p = Game.player; T = main.toil; Game.level = 24; Game.step = 18; p.invuln = 1e9; main.patrol = 1e9; main.life.evt = 1e9; main.notice.due = 1e9; var W: World = main.world; var land := int(main.auto.get("land", "0"))
	for k in ["w1", "w2", "w3", "w4", "w6", "gate", "camp_gate1", "camp_dh0"]: Game.put(k)
	for c in main.camps: Game.put("camp_" + c)
	for c in Data.CHAMPIONS: Game.put(c)
	ok(T.sites.size() == 42, "%d of them" % T.sites.size())
	for S in T.sites:
		if S.r != land: continue
		crew(["skeleton"] if S.k != "well" else ["zombie"]); p.global_position = T.front(S, 5.0); Field.muster(p.global_position); await wait(.8); var th: Dictionary = main.nearest_thing(T.front(S, 2.8)); ok(not th.is_empty() and "wants" in str(th.text.call()), "%s: %s" % [S.id, "nothing there" if th.is_empty() else th.text.call()]); ok(not T.begin(S), "   not with those")
		crew({"rubble": ["zombie", "zombie", "revenant"], "grille": ["wraith"], "mound": ["bone_hound"], "well": ["skeleton"], "cage": ["skeleton_archer", "skeleton_archer"], "thorns": ["cinder"], "plate": ["skeleton", "skeleton", "skeleton", "zombie", "zombie", "skeleton", "skeleton", "zombie", "wraith", "skeleton", "skeleton"]}[S.k]); Field.muster(p.global_position); await wait(1.4); var s0 := Game.souls; var n0 := Field.corpses.size(); var b0 := Game.bag.size(); var pt := Game.points; var c0 := Game.command(); var r0 := Game.roster.size()
		ok(T.begin(S), "   with these"); var t := 0.0; while T.busy.has(S.id) and t < 40.0: await wait(.5); t += .5
		await wait(2.4); ok(T.done(S), "   done, after %d s" % int(t)); ok(Field.allies().all(func(u): return u.post == Vector3.INF and u.puppet.visible), "   and they come back")
		if T.HAS.has(S.k): th = main.nearest_thing(T.front(S, 2.0)); ok(not th.is_empty() and str(th.text.call()).begins_with("Go down"), "   %s" % ("nothing" if th.is_empty() else th.text.call())); ok(W.push(Vector2(T.front(S, 1.9).x, T.front(S, 1.9).z), .4).distance_to(Vector2(T.front(S, 1.9).x, T.front(S, 1.9).z)) < .3, "   you can get to it")
		else: ok(Game.souls > s0 or Field.corpses.size() > n0 or Game.bag.size() > b0 or Game.points > pt or Game.command() > c0 or Game.roster.size() > r0, "   something for it")
	print("RESULT failures: ", bad); get_tree().quit()
