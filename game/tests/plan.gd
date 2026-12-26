extends Node
# a drawing of the Paupers' Field from above, north at the top: # something in the way, ~ water, ^ steep, . free, letters for what is where. For deciding where things go
var main: Node
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); var W: World = main.world; var c: Vector3 = main.where("start"); var M := {}
	for q in W.info.plots: M[q.k] = Vector2(q.x, q.z)
	for k in ["grave", "altar", "crypt", "tobias", "ws0", "yard", "oldchapel"]: if main.places.has(k) or W.spots.has(k): var v: Vector3 = main.where(k) if k != "altar" else (W.spots["altar"][0] as Transform3D).origin; M[k] = Vector2(v.x, v.z)
	var i := 0
	for k in M: print("%s  %s  (%.0f, %.0f)" % [char(65 + i), k, M[k].x - c.x, M[k].y - c.z]); i += 1
	print("middle ", c)
	for z in range(-64, 66, 2):
		var l := "%4d " % z
		for x in range(-64, 66, 2):
			var v := Vector2(c.x + x, c.z + z); var h := W.h(v.x, v.y); var ch := "#" if W.push(v, .7).distance_to(v) > .01 else ("~" if h < -.05 else ("^" if W.grad(v.x, v.y).length() > .45 else ".")); var j := 0
			for k in M:
				if absf(M[k].x - v.x) <= 1.0 and absf(M[k].y - v.y) <= 1.0: ch = char(65 + j)
				j += 1
			l += ch
		print(l)
	get_tree().quit()
