extends SceneTree
# One simple skinned shape per character, used only to cast its shadow: a single draw in place of six to nine.
# godot --headless --path ../game --script ../tools/shades.gd
const LEAST := 1200
const INSET := .011  # sits just inside the real surface so it never shades it by mistake
func _init() -> void:
	var out := {}
	for f in DirAccess.get_files_at("res://assets/chars"):
		if not f.ends_with(".glb") or f == "anims.glb": continue
		var root: Node = load("res://assets/chars/" + f).instantiate(); var st := SurfaceTool.new(); st.set_skin_weight_count(SurfaceTool.SKIN_4_WEIGHTS); st.begin(Mesh.PRIMITIVE_TRIANGLES); var full := 0
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count():
				var m: Material = mi.mesh.surface_get_material(s)
				if m and m.resource_name in ["eye", "void", "soul", "holy"]: continue
				var a: Array = mi.mesh.surface_get_arrays(s); var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var B: PackedInt32Array = a[Mesh.ARRAY_BONES]; var W: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]; var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]; full += I.size() / 3
				for i in I: st.set_bones(B.slice(i * 4, i * 4 + 4)); st.set_weights(W.slice(i * 4, i * 4 + 4)); st.set_smooth_group(0); st.add_vertex(V[i])
		st.index(); st.generate_normals(); var arr: Array = st.commit_to_arrays(); var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr); im.generate_lods(180.0, 180.0, []); var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for l in im.get_surface_lod_count(0):
			var q: PackedInt32Array = im.get_surface_lod_indices(0, l)
			if q.size() / 3 >= LEAST and q.size() < ix.size(): ix = q
		var map := {}; var v := PackedVector3Array(); var b := PackedInt32Array(); var w := PackedFloat32Array(); var n := PackedInt32Array()
		for i in ix:
			if not map.has(i): map[i] = v.size(); v.append(arr[Mesh.ARRAY_VERTEX][i] - arr[Mesh.ARRAY_NORMAL][i] * INSET); b.append_array(arr[Mesh.ARRAY_BONES].slice(i * 4, i * 4 + 4)); w.append_array(arr[Mesh.ARRAY_WEIGHTS].slice(i * 4, i * 4 + 4))
			n.append(map[i])
		var o := []; o.resize(Mesh.ARRAY_MAX); o[Mesh.ARRAY_VERTEX] = v; o[Mesh.ARRAY_BONES] = b; o[Mesh.ARRAY_WEIGHTS] = w; o[Mesh.ARRAY_INDEX] = n; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o); out[f.get_basename()] = am
		print("%-16s %6d -> %5d triangles, %5d points" % [f.get_basename(), full, n.size() / 3, v.size()]); root.free()
	var r := Resource.new(); r.set_meta("shapes", out); print(ResourceSaver.save(r, "res://assets/chars/shades.res", ResourceSaver.FLAG_COMPRESS)); quit()
