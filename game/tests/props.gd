extends Node3D
# models on a turntable: godot --path . res://tests/props.tscn -- out=/path.png set=a,b,c cols=4 yaw=30
func _ready():
	var a := {"out": "/tmp/p.png", "set": "well", "cols": "4", "yaw": "28", "pitch": "14"}
	for s in OS.get_cmdline_user_args(): var p := s.split("="); a[p[0]] = p[1]
	RenderingServer.global_shader_parameter_set("world_noise", Mats.tex("noise")); var im := Image.create(4, 4, false, Image.FORMAT_R8); RenderingServer.global_shader_parameter_set("corrupt_map", ImageTexture.create_from_image(im))
	var names: PackedStringArray = a["set"].split(","); var cols := mini(int(a["cols"]), names.size()); var rows := int(ceil(float(names.size()) / cols)); var W := get_viewport().get_visible_rect().size; var g := Control.new(); add_child(g)
	for i in names.size():
		var c := SubViewportContainer.new(); c.stretch = true; c.size = Vector2(W.x / cols, W.y / rows); c.position = Vector2((i % cols) * c.size.x, (i / cols) * c.size.y); g.add_child(c); var v := SubViewport.new(); v.own_world_3d = true; v.msaa_3d = Viewport.MSAA_4X; c.add_child(v)
		var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(.42, .47, .55); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(.6, .68, .85); e.environment.ambient_light_energy = .7; e.environment.tonemap_mode = Environment.TONE_MAPPER_AGX; e.environment.tonemap_exposure = 1.3; e.environment.glow_enabled = true; v.add_child(e)
		var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-38, 62, 0); l.light_energy = 2.2; l.shadow_enabled = true; l.light_color = Color(1, .92, .8); v.add_child(l)
		var m := Mats.prop(names[i]); v.add_child(m); var b := m.mesh.get_aabb(); var fl := MeshInstance3D.new(); var q := PlaneMesh.new(); q.size = Vector2(400, 400); fl.mesh = q; var fm := StandardMaterial3D.new(); fm.albedo_color = Color(.2, .21, .19); fl.material_override = fm; v.add_child(fl); m.rotation_degrees.y = 0; var cam := Camera3D.new(); cam.fov = 32; cam.far = 900; v.add_child(cam); var r := b.size.length() * .5; var o := b.get_center(); o.y = maxf(o.y, b.size.y * .3); var d := Vector3(0, 0, 1).rotated(Vector3.RIGHT, -deg_to_rad(float(a["pitch"]))).rotated(Vector3.UP, deg_to_rad(float(a["yaw"]))); cam.look_at_from_position(o + d * r / sin(deg_to_rad(15.0)) * .82 * float(a.get("far", "1")), o)
	for i in 5: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(a["out"]); get_tree().quit()
