extends Node
# a few steps away the engine takes a simpler version of a model. How much of it is still there? Petals and cobwebs used to vanish
var main: Node; var bad := 0
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func area(v: PackedVector3Array, ix: PackedInt32Array) -> float:
	var a := 0.0
	for i in range(0, ix.size() - 2, 3): a += (v[ix[i + 1]] - v[ix[i]]).cross(v[ix[i + 2]] - v[ix[i]]).length() * .5
	return a
func _ready():
	var out := []
	for dir in ["props", "weapons", "chars"]:
		for f in ResourceLoader.list_directory("res://assets/" + dir):
			if not f.ends_with(".glb") or f == "anims.glb": continue
			var n: Node = load("res://assets/%s/%s" % [dir, f]).instantiate(); var full := 0.0; var seen := {8: 0.0, 16: 0.0, 30: 0.0}
			for mi in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
				for s in mi.mesh.get_surface_count():
					var A: Array = mi.mesh.surface_get_arrays(s); var V: PackedVector3Array = A[Mesh.ARRAY_VERTEX]; var a0 := area(V, A[Mesh.ARRAY_INDEX]); full += a0
					var S: Dictionary = RenderingServer.mesh_get_surface(mi.mesh.get_rid(), s); var small: bool = V.size() <= 65536
					for d in seen:
						var got := a0
						for l in S.get("lods", []):
							if l.edge_length * 1080.0 / (2.0 * d * tan(deg_to_rad(34.0))) > 1.0: continue
							var ix := PackedInt32Array(); var b: PackedByteArray = l.index_data
							if small: ix.resize(b.size() / 2); for i in ix.size(): ix[i] = b.decode_u16(i * 2)
							else: ix = b.to_int32_array()
							got = minf(got, area(V, ix))
						seen[d] += got
			out.append([seen[8] / full, seen[16] / full, seen[30] / full, "%s/%s" % [dir, f]]); n.free()
	out.sort_custom(func(a, b): return a[1] < b[1]); ok(out.size() > 480, "%d models" % out.size())
	for o in out: if o[0] < .93 or o[1] < .90 or o[2] < .80: ok(false, "%s keeps %d%% at 8 m, %d%% at 16 m, %d%% at 30 m" % [o[3], o[0] * 100, o[1] * 100, o[2] * 100])
	ok(true, "the worst of them: %s, %d%% at 16 m" % [out[0][3], out[0][1] * 100]); print("RESULT failures: ", bad); get_tree().quit()
