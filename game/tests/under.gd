extends Node
# test=under [kinds=barrow:0,wyrm:4,...] : wander about every place under the ground, back to the wall, and look: is the eye in the room with you, with nothing between
var main: Node; var bad := 0
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); var p: Player = Game.player; p.invuln = 1e9; Game.level = 24; Game.step = 17; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; for k in ["w1", "w2", "w3", "w4", "w6", "gate", "wy_met", "nave_met", "stacks_met", "tc_saw"]: Game.put(k)
	var W: World = main.world; var D: Deep = main.deep; var rn := RandomNumberGenerator.new(); rn.seed = int(main.auto.get("seed", "7")); var L: String = main.auto.get("kinds", "barrow:0,barrow:3,barrow:5,seventh:0,wyrm:0,wyrm:1,wyrm:2,wyrm:3,wyrm:4,wyrm:5,cellar:0,cellar:7,cellar:14,stair:0,echo:0,nave:0")
	for s in L.split(","):
		var q := s.split(":"); await D.enter(q[0], int(q[1])); for i in 3: await get_tree().process_frame
		if not D.on: ok(false, "could not go down: " + s); continue
		p.yaw = 0.0; p.pitch = -.12; for r in 30: p.camera(.1)
		var e0 := p.cam.global_position; var back := Vector2(e0.x - p.global_position.x, e0.z - p.global_position.z).length(); ok(back > 2.6, "%s: %.1f paces of room behind you where you begin" % [s, back])
		var g := p.global_position; var a := 0.0; var n := 0; var out := 0; var cut := 0; var near := 0; var far := 0.0
		for step in 2400:
			if step % 37 == 0: a = rn.randf() * TAU
			var was := g; g = W.walk(g, Vector2(sin(a), cos(a)) * .3, 1.1 if s == "wyrm:5" else .4); if g.distance_to(was) < .05 and rn.randf() < .3: a = rn.randf() * TAU
			if step % 12 != 0: continue
			p.global_position = g
			for k in 5:
				p.yaw = rn.randf() * TAU; p.pitch = rn.randf_range(-.5, .1); for r in 8: p.camera(.5)
				var e := p.cam.global_position; n += 1; var head := g + Vector3(0, 2.5 if s == "wyrm:5" else 1.72, 0); var dist := Vector2(e.x - g.x, e.z - g.z).length(); near += int(dist < .5); far = maxf(far, e.y - g.y); out += int(W.inside(e.x, e.y, e.z, -.4)); var blocked := false  # it may lean into the wall that you lean on: that far, and no farther
				var way := e - head; for j in range(1, 10): var m := head + way * minf(j / 10.0, 1.0 - .5 / way.length()); if W.inside(m.x, m.y, m.z, -.06): blocked = true
				cut += int(blocked)  # five looks from every spot: one awkward corner counts five times
		ok(out <= n / 100 and cut <= n / 150, "%s: looked %d times. In a wall %d, a wall between %d, right up against you %d. Highest %.1f over your feet" % [s, n, out, cut, near, far])
		p.global_position = D.start_at; await D.leave(); for i in 3: await get_tree().process_frame
	print("RESULT failures: ", bad); get_tree().quit()
