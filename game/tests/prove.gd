extends Node
# test=prove out=FILE names=FILE part=pics|props|weapons|chars|snd : loads everything the way the game does, and writes a fingerprint of what comes out. Two builds with the same assets must write the same file
var main: Node
var L: Array[String] = []
var F: FileAccess
func h(v: Variant) -> String: var c := HashingContext.new(); c.start(HashingContext.HASH_SHA256); c.update(v if v is PackedByteArray else var_to_bytes(v)); return c.finish().hex_encode().left(24)
func pic(t: Texture2D) -> String:
	if t == null: return "none"
	var i := t.get_image(); return "%d %d %d %s %s" % [i.get_width(), i.get_height(), i.get_format(), i.has_mipmaps(), h(i.get_data())]
func mesh(m: Mesh, k: String) -> void:
	if m is ArrayMesh:
		for s in m.get_surface_count():
			var d := RenderingServer.mesh_get_surface(m.get_rid(), s); var r := ""; var ks := d.keys(); ks.sort_custom(func(a, b): return str(a) < str(b))
			for q in ks: r += "%s=%s " % [q, h(d[q]) if not d[q] is RID else ""]
			F.store_line("%s surf%d fmt %d prim %d len %d idx %d %s arrays %s" % [k, s, m.surface_get_format(s), m.surface_get_primitive_type(s), m.surface_get_array_len(s), m.surface_get_array_index_len(s), h(r), h(m.surface_get_arrays(s))])
			mat(m.surface_get_material(s), k + " mat%d" % s)
		F.store_line("%s box %s blend %d shadow %s" % [k, h(m.custom_aabb), m.get_blend_shape_count(), m.shadow_mesh != null])
		if m.shadow_mesh != null: mesh(m.shadow_mesh, k + " shadow")
func props(o: Object, k: String, deep := true) -> void:
	var r := ""
	for p in o.get_property_list():
		if not p.usage & PROPERTY_USAGE_STORAGE or p.name in ["resource_path", "script", "owner", "scene_file_path", "resource_scene_unique_id", "resource_local_to_scene", "animate_physical_bones"]: continue
		var v: Variant = o.get(p.name)
		if v is Texture2D: r += "%s=%s;" % [p.name, pic(v)]
		elif v is Object:
			if deep and not v is Mesh: props(v, k + "." + p.name, false)
		elif v is Array and v.any(func(x): return x is Object): r += "%s=%d;" % [p.name, v.size()]
		elif v is Dictionary and v.values().any(func(x): return x is Object): r += "%s=%s;" % [p.name, h(v.keys())]
		else: r += "%s=%s;" % [p.name, h(v)]
	F.store_line("%s %s %s" % [k, o.get_class(), h(r)])
func mat(m: Material, k: String) -> void: if m != null: props(m, k)
func node(n: Node, k: String) -> void:
	props(n, k)
	if n is MeshInstance3D: mesh(n.mesh, k + " mesh"); if n.skin != null: props(n.skin, k + " skin")
	if n is Skeleton3D:
		for i in n.get_bone_count(): F.store_line("%s bone %d %s %d %s" % [k, i, n.get_bone_name(i), n.get_bone_parent(i), h(n.get_bone_rest(i))])
	if n is AnimationPlayer:
		for l in n.get_animation_library_list():
			for a in n.get_animation_library(l).get_animation_list(): anim(n.get_animation_library(l).get_animation(a), "%s anim %s" % [k, a])
	for c in n.get_children(): node(c, k + "/" + c.name)
func anim(a: Animation, k: String) -> void:
	var r := "%s %s %s " % [a.length, a.loop_mode, a.get_track_count()]
	for t in a.get_track_count():
		r += "%s %d %d %s " % [a.track_get_path(t), a.track_get_type(t), a.track_get_key_count(t), a.track_is_compressed(t)]
		if not a.track_is_compressed(t):
			for i in a.track_get_key_count(t): r += h([a.track_get_key_time(t, i), a.track_get_key_value(t, i), a.track_get_key_transition(t, i)])
			continue
		for i in 24:
			var x := a.length * i / 23.0
			match a.track_get_type(t):
				Animation.TYPE_POSITION_3D: r += h(a.position_track_interpolate(t, x))
				Animation.TYPE_ROTATION_3D: r += h(a.rotation_track_interpolate(t, x))
				Animation.TYPE_SCALE_3D: r += h(a.scale_track_interpolate(t, x))
	F.store_line("%s %s raw %s" % [k, h(r), h(a.get("_compression")) if a.get("_compression") != null else ""])
func all(d: String, e: String) -> Array:
	var o := Array(ResourceLoader.list_directory(d)).filter(func(f): return f.ends_with(e)); o.sort(); return o
func _ready():
	var part := str(main.auto.get("part", "all")); F = FileAccess.open(str(main.auto.out), FileAccess.WRITE); var t := Time.get_ticks_msec()
	if part in ["all", "pics"]:
		for n in ["stone_a", "stone_n", "grass_a", "grass_n", "dirt_a", "dirt_n", "rock_a", "rock_n", "snow_a", "snow_n", "ash_a", "ash_n", "cobble_a", "cobble_n", "bark_a", "bark_n", "leaf", "needle", "needle_snow", "planks_a", "planks_n", "plaster_a", "plaster_n", "thatch_a", "thatch_n", "shingle_a", "shingle_n", "marble_a", "marble_n", "metal_n", "bone_n", "cloth_n", "leather_n", "skin_n", "skin_m"]: var i: Image = Mats.image(n); F.store_line("tex %s %d %d %d %s %s" % [n, i.get_width(), i.get_height(), i.get_format(), i.has_mipmaps(), h(i.get_data())])
		F.store_line("tex noise " + pic(load("res://assets/tex/noise.webp")))
		for f in all("res://assets/icons", ".png"): F.store_line("icon %s %s" % [f, pic(load("res://assets/icons/" + f))])
		for f in ["biome", "map", "splat0", "splat1"]: F.store_line("map %s %s" % [f, pic(load("res://data/%s.webp" % f))])
		for f in ["height", "inst"]: F.store_line("data %s %s" % [f, h(FileAccess.get_file_as_bytes("res://data/%s.zst" % f))])
		for f in ["lines", "toil", "world"]: F.store_line("data %s %s" % [f, h(FileAccess.get_file_as_bytes("res://data/%s.json" % f))])
		for f in all("res://assets/fonts", ".ttf"): F.store_line("font %s %s" % [f, h((load("res://assets/fonts/" + f) as FontFile).data)])
	for d in ["props", "weapons", "chars"]:
		if not part in ["all", d]: continue
		for f in all("res://assets/" + d, ".glb"): var s: Node = load("res://assets/%s/%s" % [d, f]).instantiate(); node(s, d + "/" + f); s.free()
	if part in ["all", "chars"]:
		var o: Dictionary = load("res://assets/chars/shades.res").get_meta("shapes"); var ks := o.keys(); ks.sort()
		for k in ks:
			var v: Variant = o[k]; F.store_line("shade %s %s" % [k, v.get_class() if v is Object else h(v)])
			if v is Mesh: mesh(v, "shade " + str(k))
			elif v is Array:
				for i in v.size():
					if v[i] is Mesh: mesh(v[i], "shade %s %d" % [k, i])
	if part in ["all", "snd"]:
		var N: Array = FileAccess.get_file_as_string(str(main.auto.names)).split("\n", false)
		for n in N: var s: AudioStreamOggVorbis = Sfx.stream(n); var p := s.packet_sequence; F.store_line("snd %s %s %s %s len %s set %s %s %s %s %s" % [n, h(p.packet_data), h(p.granule_positions), p.sampling_rate, s.get_length(), s.loop, s.loop_offset, s.bpm, s.beat_count, s.bar_beats])
	F.close(); print("PROOF written in %d ms" % (Time.get_ticks_msec() - t)); get_tree().quit()
