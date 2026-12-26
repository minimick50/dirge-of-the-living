extends Node
## test=between : about every place there is, look every way, and see what stands between the eye and you. It goes by the real shape of things, not by their footprints
var main: Node; var tris := {}; var got := {}; var eg := {}
func shape(m: Mesh) -> TriangleMesh:
	if not tris.has(m):
		var solid := ArrayMesh.new()
		for i in m.get_surface_count(): var sm: Material = m.surface_get_material(i); var n: String = (sm as ShaderMaterial).shader.resource_path.get_file() if sm is ShaderMaterial else ""; if not n in ["foliage.gdshader", "fire.gdshader", "flow.gdshader", "shaft.gdshader"]: solid.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(i))
		tris[m] = solid.generate_triangle_mesh() if solid.get_surface_count() > 0 else null
	return tris[m]
func _ready() -> void:
	get_viewport().disable_3d = true; main.director.fast = true; await main.begin(true); var p: Player = Game.player; p.invuln = 1e9; p.control = false; Game.level = 24; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; var W: World = main.world; var rn := RandomNumberGenerator.new(); rn.seed = 5
	var all := {}  # everything there is, by squares of eight paces
	for n: String in W.spots: if not n in ["gate_door"] and not n.begins_with("rock") and not n.ends_with("_far"):
		var m := Mats.prop_mesh(n); for t: Transform3D in W.spots[n]: var ab := t * m.get_aabb(); for x in range(floori(ab.position.x / 8), floori(ab.end.x / 8) + 1): for z in range(floori(ab.position.z / 8), floori(ab.end.z / 8) + 1): all.get_or_add(Vector2i(x, z), []).append([n, m, t, ab])
	var looks := 0; var bad := 0
	for q in W.info.pois:
		var c := Vector3(q.x, 0, q.z); p.global_position = W.ground(c); for i in 2: await get_tree().process_frame
		var loose := []; for mi: MeshInstance3D in main.find_children("*", "MeshInstance3D", true, false): if mi.mesh and mi.is_visible_in_tree() and mi.global_position.distance_to(p.global_position) < 70 and Mats.meshes.find_key(mi.mesh) != null: loose.append([Mats.meshes.find_key(mi.mesh), mi.mesh, mi.global_transform, mi.global_transform * mi.mesh.get_aabb()])
		for k in 60:
			var g: Vector3 = c + Vector3(rn.randf_range(-1, 1), 0, rn.randf_range(-1, 1)) * float(q.r); if W.inside(g.x, W.h(g.x, g.z) + .5, g.z, .4) or W.h(g.x, g.z) < .1: continue
			g = W.ground(g); p.global_position = g
			for y in 6:
				p.yaw = y * TAU / 6 + rn.randf(); p.pitch = rn.randf_range(-.45, .05); for r in 10: p.camera(.5)
				var e := p.cam.global_position; var head := g + Vector3(0, 1.6, 0); looks += 1; var seg := AABB(e, Vector3.ZERO).expand(head); var hit := {}
				for L in [all.get(Vector2i(floori(e.x / 8), floori(e.z / 8)), []), all.get(Vector2i(floori(g.x / 8), floori(g.z / 8)), []), loose]: for o in L:
					if hit.has(o[0]) or not (o[3] as AABB).intersects(seg): continue
					var s := shape(o[1]); if s == null: continue
					var inv := (o[2] as Transform3D).affine_inverse(); var r := s.intersect_segment(inv * e, inv * head); if not r.is_empty(): hit[o[0]] = ((o[2] as Transform3D) * (r.position as Vector3)).distance_to(e)
				bad += int(not hit.is_empty()); for n in hit: if hit[n] < 1.6: got[n] = got.get(n, 0) + 1; eg[n] = [g.snapped(Vector3.ONE * .1), snappedf(p.yaw, .01), snappedf(hit[n], .01)]
	print("looked ", looks, " times; something between ", bad); var K := got.keys(); K.sort_custom(func(a, b): return got[a] > got[b])
	for n in K: print("  close to the eye: %-16s %4d   for one: at %s yaw %s, %s from the eye" % [n, got[n], eg[n][0], eg[n][1], eg[n][2]])
	var fine := bad < looks / 50; print("ok    " if fine else "FAIL  ", "something solid between you and the eye %.1f%% of the time" % (100.0 * bad / looks)); print("RESULT failures: ", int(not fine)); get_tree().quit()
