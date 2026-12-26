extends Node
# what grows and what gets left about: enough of it, in the right land, on the ground, off the roads, and not in anybody's way
var main: Node; var bad := 0
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func _ready():
	main.director.fast = true; await main.begin(true); var W: World = main.world; var t0 := Time.get_ticks_msec(); var foot: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/footprints.json")); var n0 := W.get_child_count(); W._dress(foot); print("      it takes %d ms" % (Time.get_ticks_msec() - t0)); var road := []; for rd in W.info.roads: for i in rd.size() - 1: road.append([Vector2(rd[i][0], rd[i][1]), Vector2(rd[i + 1][0], rd[i + 1][1])])
	for D: Array in World.DRESS + [["crook", 0, 20]]:
		var T: Array = W.spots[D[0]]; var in_town := 0; var off := 0; var float_ := 0; var on_road := 0
		for t: Transform3D in T:
			var p := t.origin; off += int(W.region_at(p.x, p.z) != D[1]); float_ += int(absf(p.y - W.h(p.x, p.z)) > .1); var q := Vector2(p.x, p.z); if D[0] in World.GROWN: in_town += int((W.info.camps + W.info.pois).any(func(o): return absf(o.x - p.x) < 20 and absf(o.z - p.z) < 20))
			for r in road: if absf(r[0].x - q.x) < 40 and absf(r[0].y - q.y) < 40 and Geometry2D.get_closest_point_to_segment(q, r[0], r[1]).distance_to(q) < 1.6: on_road += 1; break
		ok(T.size() >= int(D[2]) * .55 and off + float_ + on_road + in_town == 0, "%-13s %3d of %d  elsewhere %d, floating %d, on a road %d, in a street %d" % [D[0], T.size(), D[2], off, float_, on_road, in_town])
	print("RESULT failures: ", bad); get_tree().quit()
