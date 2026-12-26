extends Node
## Takes the photographs that the small pictures of servants are made of (tools/icons.py does the rest). out=FOLDER, only=a,b
## how far it is turned, how much is in the picture (metres), what it is doing. icons.py cuts the picture out so that the top of the head is where it should be
const HOW := {"bone_hound": [-38, 1.0, "idle"], "gravebear": [-40, 1.0, "idle"], "palerider": [-38, 1.0, "ride"], "abomination": [22, 1.25, "idle"], "gravewarden": [26, 1.75, "idle"], "wraith": [24, .92, "idle"], "bulwark": [30, 1.05, "idle"], "skeleton": [24, .62, "idle"], "skeleton_archer": [22, .6, "idle"], "dirge": [20, .62, "idle"], "b_aldric": [30, .9, "idle"], "b_crane": [30, .9, "idle"], "b_ned": [30, .62, "idle"], "d_cassian": [20, .74, "idle"], "d_bram": [18, .92, "idle"], "d_elowen": [22, .74, "idle"], "gloam": [26, .72, "idle"], "undertaker": [20, .66, "idle"], "piper": [20, .66, "idle"], "crower": [22, .7, "idle"], "gatereaper": [20, .7, "idle"], "revenant": [22, .66, "idle"], "cinder": [28, .8, "idle"], "marrowbolt": [24, .8, "idle"]}
const WHOLE := ["bone_hound", "gravebear", "palerider"]
var a := {"out": "/tmp", "only": ""}
func light(v: Node, r: Vector3, e: float, c: Color, s := false) -> void: var l := DirectionalLight3D.new(); l.rotation_degrees = r; l.light_energy = e; l.light_color = c; l.shadow_enabled = s; l.directional_shadow_max_distance = 12.0; v.add_child(l)
func _ready():
	for s in OS.get_cmdline_user_args(): var p := s.split("="); a[p[0]] = p[1]
	RenderingServer.global_shader_parameter_set("world_noise", Mats.tex("noise")); var im := Image.create(4, 4, false, Image.FORMAT_R8); RenderingServer.global_shader_parameter_set("corrupt_map", ImageTexture.create_from_image(im)); DirAccess.make_dir_recursive_absolute(a.out)
	var L: Array = a.only.split(",") if a.only != "" else []
	if L.is_empty():
		for f in DirAccess.get_files_at("res://assets/icons"): if f.begins_with("un_") and f.ends_with(".png"): L.append(f.substr(3).get_basename())
	for k in L: await shoot(k)
	get_tree().quit()
func shoot(k: String) -> void:
	var v := SubViewport.new(); v.size = Vector2i(768, 768); v.own_world_3d = true; v.transparent_bg = true; v.msaa_3d = Viewport.MSAA_4X; v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(v); var def: Dictionary = Data.UNITS[k]
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_CLEAR_COLOR; e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(.5, .6, .72); e.environment.ambient_light_energy = .42; e.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC; v.add_child(e)
	var soul := Color(.72, .4, 1.0) if k in ["d_ysolde", "d_cassian"] else (Color(.4, .85, 1.0) if k == "wraith" else Fx.SOUL); light(v, Vector3(-32, -38, 0), 2.1, Color(1, .93, .82), true); light(v, Vector3(-14, 150, 0), 1.25, soul.lerp(Color.WHITE, .3)); light(v, Vector3(-8, -140, 0), .9, Color(.6, .75, 1))
	var h: Array = HOW.get(k, [24, .58, "idle"]); var p := Puppet.new(); v.add_child(p); var m: String = def.m if def.m != "" else {"plague": "peasant2", "neighbour": "smith", "drowned": "stout"}.get(k, "peasant"); p.setup(m, def.get("w", ""), def.get("off", "")); p.param("seed", .37)
	p.param("undeath", 1.0 if def.get("keepbody", false) else 0.0); p.param("rim", Fx.rim(.17)); p.param("soul", soul)
	if def.has("dye"): p.param("dye", def.dye)
	var B: Array = [p]
	if k == "palerider": var q := Puppet.new(); v.add_child(q); q.setup("steed"); B.append(q); q.param("soul", soul); q.play("idle", 1.0, 0.0); if q.anim: q.anim.seek(.2, true); q.anim.speed_scale = 0
	p.play(h[2] if p.anim.has_animation(h[2]) else p.anim.get_animation_list()[0], 1.0, 0.0); p.anim.seek(.4, true); p.anim.speed_scale = 0
	for i in 3: await get_tree().process_frame
	var hb: int = p.skel.find_bone("Head"); var at: Vector3 = p.skel.global_transform * p.skel.get_bone_global_pose(hb).origin + Vector3(0, .06, 0); var span: float = h[1]; at.y -= span * .2
	if k in WHOLE:
		var box := AABB()
		for b in B: for q in b.find_children("*", "MeshInstance3D", true, false): var z: AABB = q.global_transform * q.get_aabb(); box = z if box.size == Vector3.ZERO else box.merge(z)
		at = box.get_center(); span = maxf(box.size.y, box.size.z * .92) * float(h[1])
	var cam := Camera3D.new(); cam.fov = 14; v.add_child(cam); cam.current = true; var d := span * .75 / tan(deg_to_rad(7.0)); cam.look_at_from_position(at + Vector3(sin(deg_to_rad(float(h[0]))) * d, d * .05, cos(deg_to_rad(float(h[0]))) * d), at)
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw; v.get_texture().get_image().save_png("%s/un_%s.png" % [a.out, k]); v.queue_free(); await get_tree().process_frame
