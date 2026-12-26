extends Node
# test=same out=prefix only=a,b | cast=FROM-TO : the same scenes, stopped at the same moment, for comparing two builds
var main: Node; var cam := Camera3D.new()
func shot(n: String, at: Vector3, to: Vector3, fov := 55.0) -> void:
	var o := str(main.auto.get("only", "")); if o != "" and not n in o.split(","): return
	cam.look_at_from_position(at, to); cam.fov = fov; main.atmos.update(to, 1, true); main.world._t = 0; main.world._process(.01); get_viewport().disable_3d = false
	for i in 2: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [main.auto.out, n]); print("SAME ", n); get_viewport().disable_3d = true
var folk: Array = []
func row(L: Array, o: Vector3, gap: float, poses: Array) -> void:
	for i in L.size():
		seed(100 + i); var p := Puppet.new(); add_child(p); folk.append(p); p.setup(L[i][0], L[i][1], ""); var q := o + Vector3((i - (L.size() - 1) / 2.0) * gap, 0, absf(i - (L.size() - 1) / 2.0) * .18); q = main.world.ground(q); p.global_position = q; p.rotation.y = 0.0
		var a: String = poses[i % poses.size()]; if not p.anim.has_animation(a): a = p.anim.get_animation_list()[0]
		p.anim.play(a); p.anim.seek(.7, true); p.anim.pause()
func _ready():
	if main.auto.has("near"): for m in main.find_children("*", "GeometryInstance3D", true, false): if m.lod_bias > 1.0: m.lod_bias = float(main.auto.near)
	process_mode = Node.PROCESS_MODE_ALWAYS; get_viewport().disable_3d = true; get_tree().paused = true; Settings.quality = 2; Settings.grass = 2; add_child(cam); cam.current = true; cam.far = 900; main.hud.visible = false
	for q in ["life", "wild"]: if main.get(q) is Node3D: main.get(q).visible = false
	var g: Vector3 = main.where("start"); var o: Vector3 = main.world.ground(g + Vector3(0, 0, -6))
	if main.auto.has("cast"): await cast(o); return
	row([["granny", ""], ["guard", "sword"], ["priest", ""], ["knight", "greatsword"], ["skeleton", "rusty_sword"], ["skeleton_archer", "bow"], ["wraith", ""]].filter(func(k): return ResourceLoader.exists("res://assets/chars/%s.glb" % k[0])), o, 1.15, ["idle", "idle_guard", "idle_zombie"])
	while Engine.get_process_frames() < 90: await get_tree().process_frame
	Engine.time_scale = 0
	await shot("people", o + Vector3(0, 1.5, 4.6), o + Vector3(0, 1.0, 0), 50); var hd: Vector3 = folk[3].bone_pos("Head") + Vector3(0, .06, 0); var f2: Vector3 = folk[1].bone_pos("Head") + Vector3(0, .06, 0); await shot("face", hd + Vector3(.15, .05, 1.0), hd, 32); await shot("face2", f2 + Vector3(.15, .05, 1.0), f2, 32)
	for k in [["yard", "start", Vector3(9, 3.5, 11)], ["village", "harrow", Vector3(14, 4, 16)], ["city", "gate", Vector3(10, 5, 22)], ["wood", "trapper", Vector3(9, 3, 12)], ["college", "college", Vector3(14, 5, 20)]]:
		if not main.places.has(k[1]): print("SAME no ", k[1]); continue
		var c: Vector3 = main.world.ground(main.where(k[1])); var e: Vector3 = main.world.ground(c + k[2]); e.y += 3.0; await shot(k[0], e, c + Vector3(0, 2, 0))
	var d: Vector3 = main.world.ground(main.where("dunmere")); main.world.blight(d.x, d.z, 70, 1, 70); main.world._bt = 0; main.world._process(.01); await shot("taken", main.world.ground(d + Vector3(2, 0, 21)) + Vector3.UP * 7.5, d + Vector3(-2, .5, 2))
	var s: Vector3 = (main.world.spots.fountain[0] as Transform3D).origin; for t: Transform3D in main.world.spots.fountain: if t.origin.distance_to(main.where("plaza")) < s.distance_to(main.where("plaza")): s = t.origin
	await shot("square", s + Vector3(7, 3.4, 9), s + Vector3(0, 2.0, 0)); var w: Dictionary = main.world.info.wards[0]; var v: Vector3 = main.world.at(w.x, w.z); var n := Vector3(sin(w.yaw), 0, cos(w.yaw)); if main.world.region_at(v.x + n.x * 20, v.z + n.z * 20) == 1: n = -n
	main._ward(w)
	await shot("ward", main.world.ground(v + n * 22) + Vector3.UP * 2.4, v + Vector3.UP * 6.5); print("SAME done"); get_tree().quit()

const CAST := "abel abomination alto arbalest archer archer_b bear bear_dead bone_hound boy bram bray captain carter cassian cat clerk colossus cordon cow dame doctor elowen falconer fencer flagel golem granny guard guard_b guard_c guard_d halberdier hale hart hester hound knight knight_b lad limer logger mage maid marshal maud minstrel mother nan necromancer nock odile peasant peasant2 peasant3 pig porter posy priest queen quill rat ratter sheep skeleton skeleton_arbalest skeleton_archer smith sorrel steed stoker stout stranger surgeon tamsin tenor tobias vesper warhorse wenna woman woman2 woman3 wraith wren ysolde"
func cast(o: Vector3) -> void:
	## everybody that there is, four at a time, from as near as anybody ever stands
	var L: Array = []
	for f in ResourceLoader.list_directory("res://assets/chars"): var n: String = f.get_basename(); if f.ends_with(".glb") and n != "anims": L.append(n)
	var K := Array(CAST.split(" ")); var G := []; for i in range(0, K.size(), 4): G.append(K.slice(i, i + 4))
	G.append(["wyrm"]); for n in L: if not n in K and n != "wyrm": G.append([n])  # whoever came later has a picture of their own
	if "+" in str(main.auto.cast): G = [Array(str(main.auto.cast).split("+"))]; main.auto.cast = "0-0"  # cast=bear+hound : those, and nobody else
	var r: PackedStringArray = str(main.auto.cast).split("-"); while Engine.get_process_frames() < 90: await get_tree().process_frame
	Engine.time_scale = 0; var e: Environment = main.atmos.env; main.atmos.update(o, 1, true); main.world.visible = false; for q in get_tree().get_nodes_in_group("state"): if q is Node3D: q.visible = false
	for q in main.get_children(): if q is Node3D and q != self and not q is Light3D: q.visible = false
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(.16, .17, .2); e.volumetric_fog_enabled = false; e.fog_enabled = false; e.ssr_enabled = false; e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(.75, .78, .9); e.ambient_light_energy = .55
	var key := DirectionalLight3D.new(); key.rotation = Vector3(-.7, .6, 0); key.light_energy = 1.5; key.light_color = Color(1, .95, .86); key.shadow_enabled = true; add_child(key)
	for g in range(int(r[0]), mini(int(r[1]), G.size() - 1) + 1):
		var P: Array = []; var H := 1.5; var W := .8
		for n in G[g]:
			seed(g); var p := Puppet.new(); add_child(p); p.setup(n); var a: String = "idle" if p.anim.has_animation("idle") else p.anim.get_animation_list()[0]; p.anim.play(a); p.anim.seek(.7, true); p.anim.pause(); P.append(p)
			var b := AABB(); for m in p.meshes: b = b.merge(m.get_aabb())
			H = maxf(H, b.size.y); W = maxf(W, b.size.x * .55)
		for i in P.size(): P[i].global_position = main.world.ground(o + Vector3((i - (P.size() - 1) / 2.0) * W, 0, 0)) + Vector3(0, .0, 0)
		for i in 3: await get_tree().process_frame
		var d := maxf(H * 1.15, W * 2.6) if P.size() > 1 else H * 2.1; cam.look_at_from_position(o + Vector3(0, H * .78, d), o + Vector3(0, H * .62, 0)); cam.fov = 46; get_viewport().disable_3d = false
		for i in 2: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_cast%02d.png" % [main.auto.out, g]); print("SAME cast ", g, " ", G[g]); get_viewport().disable_3d = true
		for p in P: p.queue_free()
	print("SAME done"); get_tree().quit()
