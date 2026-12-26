extends Node
# what each view costs to draw: triangles, draw calls, video memory, and time on whatever renderer is present
var main: Node
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; var a: Dictionary = main.auto; if a.has("near"): Mats.near = float(a.near)
	if a.has("near"): for m in main.find_children("*", "GeometryInstance3D", true, false): if m.lod_bias > 1.0: m.lod_bias = Mats.near
	Settings.quality = int(a.get("q", "2")); Settings.grass = int(a.get("g", "2")); Settings.scale = 1.0; get_viewport().scaling_3d_scale = 1.0; get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR; main.atmos.quality(); main.world._grass(); main.atmos.env.sky.process_mode = Sky.PROCESS_MODE_QUALITY
	for k in ["w1", "w2", "w3", "w4", "w6"]: Game.put(k)
	if a.has("town"): for k in Parish.GROUNDS: Game.put("tw_deco_" + k)
	if a.has("town"): Game.put("tw_rank", 5); Game.put("tw_open"); for i in 30: main.town.beds().append({"kind": "skeleton", "src": "guard", "name": "N%d" % i, "epi": "", "lv": 0, "kills": 0, "id": 900 + i})
	Game.step = 8; for k in Data.WORKS: Game.put("nb_" + k, int(a.get("tier", "0")))
	await main.start(false); main.state = "play"; Game.level = 24; Game.put("cmd_bonus", 12); var p: Player = Game.player; main.hud.black.color.a = 0; p.control = true; p.invuln = 1e9; main.life.evt = 1e9
	var k := ["zombie", "skeleton", "skeleton_archer", "bone_hound", "skeleton", "wraith", "revenant"]; var i := 0
	while Game.used() + int(Data.UNITS[k[i % 7]].cost) <= mini(Game.command(), int(a.get("army", "20"))): Game.roster.append({"kind": k[i % 7], "src": "guard", "name": "x", "epi": "", "lv": 0, "kills": 0, "id": i}); i += 1
	var off: String = a.get("off", "")
	for s in (a.get("at", "dunmere,harrow,stones,college,plaza,bone1") as String).split(","):
		var c: Vector3 = main.where(s); p.global_position = main.world.ground(c + Vector3(0, 0, 26)); p.yaw = 0; p.facing = PI; p.pitch = -.12; p.dist = 6; Field.muster(p.global_position); main.atmos.update(p.global_position, 1, true)
		get_viewport().disable_3d = true
		for q in 30: await get_tree().process_frame
		get_viewport().disable_3d = false; if a.has("still"): get_tree().paused = true; Engine.time_scale = 0.0
		await shot(s, "")
		if a.has("vary"):
			var e: Environment = main.atmos.env
			for v in (a.vary as String).split(","):
				var hid := []
				match v:
					"shadow": main.atmos.sun.shadow_enabled = false
					"grass": hid = get_tree().get_nodes_in_group("grass")
					"chars": hid = main.find_children("*", "Puppet", true, false)
					"props": for q in main.world.nodes: hid.append_array(main.world.nodes[q])
					"wild": hid = [main.wild]
					"ssr": e.ssr_enabled = false
					"ssao": e.ssao_enabled = false
					"fog": e.volumetric_fog_enabled = false
					"glow": e.glow_enabled = false
				hid = hid.filter(func(q): return q.visible)
				for q in hid: q.visible = false
				await shot(s, "without " + v)
				for q in hid: q.visible = true
				main.atmos.sun.shadow_enabled = true; e.glow_enabled = true; main.atmos.quality()
		get_tree().paused = false; Engine.time_scale = 1.0
	get_tree().quit()
func shot(s: String, v: String):
	var g := []; var pr := 0; var dc := 0; await RenderingServer.frame_post_draw
	for q in int(main.auto.get("n", "2")): var t := Time.get_ticks_usec(); await RenderingServer.frame_post_draw; g.append((Time.get_ticks_usec() - t) / 1000.0); pr = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME); dc = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	g.sort(); print("DRAW %-9s %-15s tris %5.2f M  calls %5d  frame %6.0f ms  video memory %4d MB" % [s, v, pr / 1e6, dc, g[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])
	if main.auto.has("out"): get_viewport().get_texture().get_image().save_png("%s_%s%s.png" % [main.auto.out, s, v.replace("without ", "_no_")])
