extends Node3D
# contact sheet: godot --path . res://tests/view.tscn -- out=/path.png set=a,b,c anim=x t=.5 ud=0 yaw=.4 cols=6 dist=3
func _ready():
	var a := {"out": "/tmp/v.png", "set": "necromancer", "anim": "idle", "t": "0.5", "ud": "0", "yaw": "0.4", "h": "1.0", "fov": "30", "gap": "1.5", "w": "", "off": ""}
	for s in OS.get_cmdline_user_args():
		var p := s.split("="); a[p[0]] = p[1]
	var e := WorldEnvironment.new(); e.environment = Environment.new(); add_child(e)
	e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(.05, .06, .08); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(.5, .55, .7); e.environment.ambient_light_energy = .55; e.environment.tonemap_mode = Environment.TONE_MAPPER_AGX; e.environment.glow_enabled = true
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-38, 40, 0); l.light_energy = 2.2; l.shadow_enabled = true; l.light_color = Color(1, .93, .82); add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-15, 200, 0); l2.light_energy = 1.2; l2.light_color = Color(.5, .7, 1); add_child(l2)
	var fl := MeshInstance3D.new(); fl.mesh = PlaneMesh.new(); fl.mesh.size = Vector2(40, 40); add_child(fl)
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(.12, .12, .13); fl.material_override = fm
	var names: PackedStringArray = a["set"].split(","); var an: PackedStringArray = a["anim"].split(","); var ws: PackedStringArray = a["w"].split(","); var ofs: PackedStringArray = a["off"].split(","); var uds: PackedStringArray = a["ud"].split(","); var ts: PackedStringArray = a["t"].split(",")
	var n := maxi(names.size(), an.size()); var g := float(a["gap"])
	for i in n:
		var p := Puppet.new(); add_child(p); p.setup(names[i % names.size()], ws[i % ws.size()], ofs[i % ofs.size()]); p.position.x = (i - (n - 1) * .5) * g; p.rotation.y = float(a["yaw"])
		p.play(an[i % an.size()], 1.0, 0.0); p.anim.seek(float(ts[i % ts.size()]), true); p.anim.speed_scale = 0; p.param("undeath", float(uds[i % uds.size()]))
	var c := Camera3D.new(); add_child(c); c.fov = float(a["fov"]); var asp: float = float(get_viewport().size.x) / get_viewport().size.y; var span: float = maxf(n * g, 2.2 * asp) if not a.has("span") else float(a["span"]) * asp
	c.position = Vector3(0, float(a["h"]), span / asp * .5 / tan(deg_to_rad(c.fov * .5)) + .4)
	for i in 6: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a["out"]); get_tree().quit()
