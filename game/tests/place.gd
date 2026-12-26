extends Node
# not a test: finds level, empty ground for the places in src/toil.gd, the emptiest first, and writes data/toil.json. Run it only to lay them all out again
var main: Node
func _ready():
	main.director.fast = true; await main.begin(true); var W: World = main.world; var rn := RandomNumberGenerator.new(); rn.seed = 1604; var out := []; var used := []
	for k in ["pois", "camps", "chests", "shrines", "sights", "barrows"]: for p in W.info[k]: used.append(Vector2(p.x, p.z))
	for t in main.things: used.append(Vector2(t.pos.x, t.pos.z))
	var road := []; for rd in W.info.roads: for i in rd.size() - 1: road.append([Vector2(rd[i][0], rd[i][1]), Vector2(rd[i + 1][0], rd[i + 1][1])])
	var big := []; for p in W.info.pois: if p.id in ["dunmere", "keep", "harrow", "chapel", "lodge", "college", "observatory", "gate", "plaza", "cathedral", "titan", "barracks", "w1", "w2", "w3", "w4"]: big.append(Vector2(p.x, p.z))
	for r in 6:
		var C := []
		for i in 5200:
			var g := deg_to_rad(rn.randf_range(-29, 29) - 60.0 * r); var d := sqrt(rn.randf_range(214.0 * 214.0, 536.0 * 536.0)); var q := Vector2(sin(g) * d, cos(g) * d)
			if W.region_at(q.x, q.y) != r or W.h(q.x, q.y) < 1.6 or W.grad(q.x, q.y).length() > .24 or big.any(func(b): return b.distance_to(q) < 34.0): continue
			var ok := true; var lo := 1e9; var hi := -1e9
			for a in 12:
				for m in [2.2, 4.4]:
					var u: Vector2 = q + Vector2(sin(a * .5236), cos(a * .5236)) * m; ok = ok and W.push(u, .5).distance_squared_to(u) < .001; var y := W.h(u.x, u.y); lo = minf(lo, y); hi = maxf(hi, y)
			if not ok or hi - lo > 1.15: continue
			var rd := 1e9; for s in road:
				if absf(s[0].x - q.x) < 90 and absf(s[0].y - q.y) < 90: rd = minf(rd, Geometry2D.get_closest_point_to_segment(q, s[0], s[1]).distance_to(q))
			if rd < 7.0 or rd > 46.0: continue
			C.append([q, rd])
		for k: String in ["rubble", "mound", "grille", "well", "cage", "thorns", "plate"]:
			var best := []; var bd := -1.0
			for c in C:
				var n := 1e9
				for u in used: n = minf(n, u.distance_to(c[0]))
				if n > bd: bd = n; best = c
			if best.is_empty(): print("NOWHERE for ", k, " in ", r); continue
			var q: Vector2 = best[0]; used.append(q); var to := q; var td := 1e9
			for s in road:
				var z := Geometry2D.get_closest_point_to_segment(q, s[0], s[1])
				if z.distance_to(q) < td: td = z.distance_to(q); to = z
			out.append({"id": "t%d%s" % [r, k], "k": k, "r": r, "x": snappedf(q.x, .01), "z": snappedf(q.y, .01), "yaw": snappedf(atan2(to.x - q.x, to.y - q.y), .001)}); print("land %d %-7s %4d %4d   %d m from anything, %d from a road" % [r, k, q.x, q.y, bd, best[1]])
	FileAccess.open("res://data/toil.json", FileAccess.WRITE).store_string(JSON.stringify(out)); print("PLACED ", out.size()); get_tree().quit()
