extends Node
# can the library be done? Somebody rather careless: walks straight at the next volume, and waits for the clock before touching a wheel. care=1 also stops and backs off when a lantern is coming
var main: Node
func _ready():
	main.director.fast = true; await main.begin(true); var K: Stacks = main.stacks; var p: Player = Game.player; var care: bool = main.auto.get("care", "0") == "1"; Game.level = 18; Game.step = 12; main.life.evt = 1e9; main.patrol = 1e9; for k in ["w1", "w2", "w3"]: Game.put(k)
	Game.difficulty = int(main.auto.get("diff", "1")); await main.deep.enter("stacks"); var t := 0.0; var was := Vector3.ZERO; var stuck := 0.0; var back := 0.0; var held := 0.0; var log := []; var f0 := 0; var nx := 60.0
	while t < 1500 and K.on and not K.over:
		await get_tree().process_frame; var dt := get_process_delta_time(); t += dt; p.bot = {}
		if t > nx and main.auto.has("where"): nx += 60.0; print("%4d s  at %s  aisle %d  found %d  folk %s  gaps %s" % [int(t), (p.global_position - K.at(0, 0, 0)).snapped(Vector3.ONE * .1), K.aisle(p.global_position.z), K.found(), K.folk.map(func(q): return "%.0f,%.0f%s" % [q.a.global_position.x - Deep.X0, q.a.global_position.z, "" if q.st == "" else "*"]), K.rows.map(func(q): return q.gap)])
		if K.busy: continue
		if K.found() != f0: f0 = K.found(); log.append("%d at %d s" % [f0, int(t)])
		var near_row := false; var off := 0.0; for q in K.rows: if absf(p.global_position.z - q.z) < 1.15 and int(q.gap) >= 0 and absf(p.global_position.x - Deep.X0 - (int(q.gap) - 2) * 5.2) < 2.6: near_row = true; off = p.global_position.z - q.z  # half way through a gap: finish going through it
		var goal: Vector3 = K.at(0, 0, -15.8) if K.found() == 3 else Vector3.ZERO
		if goal == Vector3.ZERO: for v in K.vols: if not v.got: goal = v.p; break
		var a := K.aisle(p.global_position.z); var b := K.aisle(goal.z); var to := goal; var i := a if b > a else a - 1
		if a != b:
			var r: Dictionary = K.rows[i]
			if int(r.gap) < 0:
				to = r.w.global_position + Vector3(-r.side * .5, 0, .7)
				if p.global_position.distance_to(to) < 1.0: if K.ringing > 3.0 and not r.busy: K.turn(r)
				if p.global_position.distance_to(to) < 1.0: continue
			else: to = K.at(K.gapx(i), 0, r.z + (1.3 if b > a else -1.3)); if absf(p.global_position.x - to.x) < 1.2: to = K.at(K.gapx(i), 0, r.z + (-1.6 if b > a else 1.6))
		elif p.global_position.distance_to(goal) < 1.5:
			if K.found() == 3: main.auto["end"] = "0"; await K.read(); break
			for v in K.vols: if v.p == goal: K.take(v)
			continue
		if a == 0 and p.global_position.z > 15.6: to = K.at(0, 0, 15.2)  # round the tables
		var d := to - p.global_position; d.y = 0; if near_row and absf(d.z) < .9: d = Vector3(0, 0, (signf(off + .001) if a == b else (1.0 if b < a else -1.0)) * 2.0)
		if care:
			var bad := false
			for f in K.folk:
				var e: Vector3 = p.global_position - f.a.global_position; e.y = 0
				if f.q:
					if e.length() < 2.6: d = Vector3.ZERO; bad = true
				elif e.length() < 3.6 and absf(angle_difference(f.a.rotation.y, atan2(e.x, e.z))) >= 1.0 and K.aisle(f.a.global_position.z) == a: d = Vector3.ZERO if d.dot(-e) > 0 else d; bad = true
				elif e.length() < 8.8 and absf(angle_difference(f.a.rotation.y, atan2(e.x, e.z))) < .7 and main.world.clear(f.a.global_position + Vector3(0, 1.5, 0), p.global_position + Vector3(0, 1.2, 0), .5): bad = true; back = .9
			back -= dt; held = held + dt if bad or back > 0 else 0.0; if held > 14.0: back = 0.0; bad = false; d = to - p.global_position; d.y = 0; if held > 18.0: held = 0.0
			if back > 0 and held <= 14.0:  # to the nearest shelf, and stand there
				var r2: Dictionary = K.rows[clampi(K.aisle(p.global_position.z), 0, 4)] if true else {}; var best: Dictionary = r2; for q in K.rows: if absf(q.z - p.global_position.z) < absf(best.z - p.global_position.z): best = q
				d = Vector3.ZERO if absf(p.global_position.z - best.z) < 1.3 else Vector3(0, 0, signf(best.z - p.global_position.z))
		if d.length() > .05: d = d.normalized(); stuck = stuck + dt if p.global_position.distance_to(was) < dt * .6 else 0.0; was = p.global_position; if stuck > .5: d = d.rotated(Vector3.UP, 1.3)
		if d.length() > .05: p.bot = {"dir": Vector2(d.x, d.z).rotated(p.yaw)}
	var ok: bool = K.over or Game.has("stacks_done"); print("%s after %d s, put out %d times: %s" % ["done" if ok else "FAIL  not done", int(t), int(Game.flags.get("tries_stacks", 0)), log]); print("RESULT failures: ", int(not ok)); get_tree().quit()
