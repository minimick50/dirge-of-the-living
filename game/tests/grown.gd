extends Node3D
# Morrow at each age, front and back: godot --path . res://tests/grown.tscn -- out=/path.png
func _ready():
	var a := {"out": "/tmp/g.png"}
	for s in OS.get_cmdline_user_args(): var p := s.split("="); a[p[0]] = p[1]
	RenderingServer.global_shader_parameter_set("world_noise", Mats.tex("noise")); var e := WorldEnvironment.new(); e.environment = Environment.new(); add_child(e); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(.09, .12, .17); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(.5, .6, .8); e.environment.ambient_light_energy = .9; e.environment.tonemap_mode = Environment.TONE_MAPPER_AGX; e.environment.tonemap_exposure = 1.4; e.environment.glow_enabled = true
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-32, 35, 0); l.light_energy = 2.6; l.light_color = Color(1, .93, .82); add_child(l); var c := Camera3D.new(); c.fov = 30; add_child(c); c.look_at_from_position(Vector3(0, 1.7, 9.4), Vector3(0, 1.25, 0))
	for i in 8: var q := Puppet.new(); add_child(q); q.setup("necromancer", "staff_bone"); q.adorn(i % 4); q.position = Vector3((i - 3.5) * 1.18, 0, 0); q.rotation.y = .3 if i < 4 else PI + .3; q.play("idle_staff", 1, 0)
	for i in 8: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(a["out"]); get_tree().quit()
