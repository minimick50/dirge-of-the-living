extends Node
# Old Mercy, worked by somebody who aims at the thickest of them (good=1) and by somebody who does nothing (good=0)
var main: Node; var bad := 0; var p: Player; var G: Gunner
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t).timeout
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); p = Game.player; G = main.gunner; Game.level = 17; Game.step = 9; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; var good := int(main.auto.get("good", "1")) == 1
	for k in ["w1", "w2", "w3", "w4", "w6"]: Game.put(k); main.world.remove(k)
	for c in main.camps: Game.put("camp_" + c)
	Game.put("sh_engine"); for i in 4: Game.roster.append({"kind": "skeleton", "src": "guard", "name": "N%d" % i, "epi": "", "lv": 0, "kills": 0, "id": Game.next_id}); Game.next_id += 1
	p.global_position = main.shore.spot("engine", -5, 9); await wait(.3); var t: Dictionary = main.nearest_thing(p.global_position); ok(not t.is_empty() and str(t.text.call()).begins_with("Work her"), "she is yours to work"); t.call.call(); await wait(2.0); ok(G.on and G.cam != null and p.at_game == G, "behind her")
	var tt := 0.0; var shots := 0; var seen := 0; var lows := 100.0; var steep := 0
	while G.on and tt < 400:
		var F: Array = G.foes.filter(func(u): return is_instance_valid(u) and u.has_meta("mercy") and not u.dead); seen = maxi(seen, F.size() + G.towers.size()); lows = minf(lows, G.hp)
		if good and G.wait_ <= 0 and G.wave > 0 and (not F.is_empty() or not G.towers.is_empty()):
			var best := Vector3.ZERO; var bn := -1
			for u in F: var n: int = F.filter(func(q): return q.global_position.distance_to(u.global_position) < 6.0).size(); if n > bn: bn = n; best = u.global_position - G.fwd * 3.4
			for q in G.towers: if bn < 5: best = q.n.global_position - G.fwd * 3.0
			var v := best - G.o(); v.y = 0; G.range_ = v.length() + randf_range(-3, 3); G.yaw = G.fwd.signed_angle_to(v.normalized(), Vector3.UP) + randf_range(-.03, .03); var k := 0
			if bn >= 6 and G.left[3] > 0: k = 3
			elif bn >= 4 and G.left[1] > 0: k = 1
			elif v.length() < 50 and G.left[2] > 0: k = 2
			p.bot = {"kind": k}; await get_tree().process_frame; p.bot = {"hit": true}; shots += 1; await get_tree().process_frame; p.bot = {}
		await get_tree().process_frame; tt += get_process_delta_time()
	await wait(2.0); ok(not G.on and p.at_game == null and p.visible and G.cam == null and Field.allies().size() == 4, "back on your feet after %.0f s, %d throws, wave %d, at most %d at once, she was at %d%%" % [tt, shots, G.wave, seen, lows]); ok(Game.has("gun_done") == good and ("st15" in Game.bag) == good, "%d of them: %s" % [G.best(), "she is still yours" if good else "they had her"]); ok(Field.foes_of(0).filter(func(u): return u.has_meta("mercy")).is_empty(), "and nobody left standing about"); print("RESULT failures: ", bad); get_tree().quit()
