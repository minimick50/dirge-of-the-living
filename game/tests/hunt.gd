extends Node
# the White Hart: the way is laid through real woods, it notices, it bolts, it fights, it can be beaten, falling puts it back, and both ways of ending it work. way=0|1 pretend=1 lets a pretend player fight it
var main: Node; var bad := 0; var p: Player; var H: Hunt
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); p = Game.player; H = main.hunt; Game.level = 18; Game.step = 11; main.patrol = 1e9; main.life.evt = 1e9; main.notice.due = 1e9; p.invuln = 1e9; var way := int(main.auto.get("way", "0")); main.auto["end"] = str(way); var W: World = main.world
	for k in ["w1", "w2", "w3", "a_pine", "a_frost", "a_har"]: Game.put(k)
	for c in main.camps: Game.put("camp_" + c)
	for c in Data.CHAMPIONS: Game.put(c)
	p.global_position = W.ground(main.where("lodge") + Vector3(5, 0, 11)); await wait(.6); ok(not H.ready_(), "not while Bram is alive"); Game.put("boss_bram"); H.place(); await wait(.3); var th: Dictionary = main.nearest_thing(p.global_position); ok(not th.is_empty() and str(th.text.call()).begins_with("Read what Bram"), "he wrote it down"); H.begin(); await wait(.5)
	ok(H.on and H.path.size() == 5, "a way through the wood, %d places" % H.path.size()); var far := []; for i in 4: far.append(int(H.path[i].distance_to(H.path[i + 1])))
	ok(H.bits.size() > 60, "%d flowers and lights along it, legs of %s paces" % [H.bits.size(), far]); main.atmos.update(p.global_position, .1, true); ok(main.atmos.mood(2)[1] == 3, "and it is night there")
	for i in [1, 2]: p.global_position = W.ground(H.path[i] + Vector3(6, 0, 0)); await wait(.6); ok(H.stage() == i + 1, "place %d" % i)
	ok(Field.corpses.size() >= 3, "three of the Huntsmaster's people"); p.global_position = W.ground(H.path[3] + Vector3(24, 0, 0)); await wait(1.0); ok(H.stage() == 3 and is_instance_valid(H.ghost), "it lets you look"); p.global_position = W.ground(H.path[3] + Vector3(13, 0, 0)); await wait(1.5); ok(H.stage() == 4, "and then it goes"); await wait(7.0); ok(not is_instance_valid(H.ghost), "   out of sight")
	Game.roster.clear(); for k in ["revenant", "skeleton", "skeleton", "skeleton_archer", "wraith", "zombie", "zombie", "skeleton", "revenant", "skeleton_archer"]: Game.roster.append({"kind": k, "src": "guard", "name": "N", "epi": "", "lv": 0, "kills": 10, "id": Game.next_id}); Game.next_id += 1
	p.global_position = W.ground(H.path[4] + Vector3(12, 0, 0)); Field.muster(p.global_position); await wait(3.4); ok(is_instance_valid(H.beast) and H.beast.awake_, "it stands"); var h0: float = H.beast.hp; var at := H.beast.global_position; await wait(5.0); ok(H.beast.global_position.distance_to(at) > 2.0, "it moves"); ok(H.beast.hp < h0, "it can be hurt (%d of %d)" % [H.beast.hp, h0])
	if main.auto.has("pretend"):
		p.invuln = 0; var t := 0.0; var low := 1.0
		while is_instance_valid(H.beast) and not H.beast.kneeling and t < 200 and not p.dead:
			await get_tree().process_frame; var dt := get_process_delta_time(); t += dt; low = minf(low, p.hp / Game.max_hp()); var to := H.beast.global_position - p.global_position; to.y = 0; p.yaw = atan2(-to.x, -to.z); p.bot = {"dir": Vector2(sin(t * .8), -1 if to.length() > 18 else 0), "attack": to.length() < 26}; p.aim_unit = H.beast; if p.dodge_cd <= 0 and H.beast.doing == "aim" and H.beast.clock < .25: p.bot["dir"] = Vector2(1, 0); p.dodge()
		p.bot = {}; print("      %d s, lowest health %d%%, it had %d%% left" % [int(t), int(low * 100), int(H.beast.hp / H.beast.mhp * 100) if is_instance_valid(H.beast) else 0]); p.invuln = 1e9
	else:
		p.invuln = 0; p.shield = 0; p.take(1e9, null); await wait(9.0); ok(not H.on and H.stage() == 3 and not main.dying, "you fall, and it waits"); p.invuln = 1e9; p.global_position = W.ground(main.where("lodge") + Vector3(5, 0, 11)); await wait(.3); H.begin(); await wait(.5); p.global_position = W.ground(H.path[3] + Vector3(10, 0, 0)); await wait(8.0); p.global_position = W.ground(H.path[4] + Vector3(12, 0, 0)); await wait(6.0); ok(is_instance_valid(H.beast), "again"); H.beast._herd(); await wait(3.6); H.beast._bloom(); await wait(2.4); H.beast.invuln = 0; H.beast.take(1e9, p)
	await wait(1.0); ok(is_instance_valid(H.beast) and H.beast.kneeling and not H.beast.dead, "it stops, and does not die"); await wait(24.0); ok(int(Game.flags.get("hart_done", 0)) == way + 1, "what you said: %s" % Game.flags.get("hart_done", "-")); ok(not H.on and not is_instance_valid(H.beast) and not main.atmos.held.has(2) and p.control and not get_tree().paused, "over")
	if way == 0: main.fight_hold = 0; Game.roster.clear(); p.ride(); await wait(1.0); ok(p.horse != null and p.horse.kind == "hart", "you ride it")
	else: ok("ch23" in Game.bag and W.spots.get("hartsfoot", []).size() > 200, "a white hair, and %d flowers" % W.spots.get("hartsfoot", []).size())
	print("RESULT failures: ", bad); get_tree().quit()
