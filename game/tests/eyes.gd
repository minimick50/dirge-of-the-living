extends Node
# test=eyes : how often the camera is jammed up against you, standing anywhere near anything in the world, before this and now
var main: Node
func was(o: Vector3, z: Vector3, d: float) -> float:
	for i in range(1, 13): var q := o + z * d * i / 12.0; if World.I.inside(q.x, q.y - .25, q.z, .12): return maxf(d * (i - 1) / 12.0 - .1, .7)
	return d
func _ready():
	main.director.fast = true; await main.begin(true); var p: Player = Game.player; var W: World = main.world; var rn := RandomNumberGenerator.new(); rn.seed = 4; var T := {}; var n := 0; var a := [0, 0, 0]; var c := [0, 0, 0]; var sa := 0.0; var sc := 0.0
	for poi in W.info.pois:
		var near := 0; var tot := 0
		for i in 60:
			var x: float = poi.x + rn.randf_range(-1, 1) * float(poi.r); var z: float = poi.z + rn.randf_range(-1, 1) * float(poi.r); var q := W.push(Vector2(x, z), .4); if W.h(q.x, q.y) < 0 or W.push(q, .38).distance_to(q) > .01: continue
			for k in 6:
				var b := Basis.from_euler(Vector3(-.12, k * TAU / 6, 0)); var o := W.at(q.x, q.y) + Vector3(0, 1.72, 0) + b.x * .55; var l0 := was(o, b.z, 5.0); o = W.at(q.x, q.y) + Vector3(0, 1.72, 0); o += b.x * p.shoulder(o, b.x); var L := p.room(o, b.z, 5.0)
				if L < 2.8: for h in [.6, 1.2, 1.8, 2.4]: var m := p.room(o + Vector3(0, h, 0), b.z, 5.0); if m > L + .5: L = m; if m > 3.4: break
				n += 1; sa += l0; sc += L; tot += 1; near += int(L < 1.5)
				for j in 3: a[j] += int(l0 < [1.0, 1.5, 2.5][j]); c[j] += int(L < [1.0, 1.5, 2.5][j])
		if tot > 0: T[poi.id] = snappedf(100.0 * near / tot, .1)
	print("looked ", n, " times.  Nearer than 1 m, 1.5 m, 2.5 m:   was ", a.map(func(v): return snappedf(100.0 * v / n, .1)), " %   is ", c.map(func(v): return snappedf(100.0 * v / n, .1)), " %   average ", snappedf(sa / n, .01), " -> ", snappedf(sc / n, .01))
	var K := T.keys(); K.sort_custom(func(x, y): return T[x] > T[y]); print("worst: ", K.slice(0, 8).map(func(k): return "%s %s%%" % [k, T[k]])); print("RESULT failures: ", int(c[1] > a[1])); get_tree().quit()
