extends Node
## Visual effects: particles, rings, beams, lights, numbers.

const HUES := {"": Color(.2, 1.0, .6), "bone": Color(.92, .84, .24), "grave": Color(.2, 1.0, .6), "soul": Color(.56, .32, 1.0), "plague": Color(.66, .92, .1)}
const ROT := Color(.62, .86, .14)
var SOUL: Color = HUES[""]  # the colour of your magic, which is the colour of what you have taken
const HOLY := Color(1.0, .76, .34); const BLOOD := Color(.42, .02, .02); const VOID := Color(.66, .32, 1.0); const ARC := Color(.42, .68, 1.0)
var root: Node3D
var soft: GradientTexture2D; var pmats := {}; var quad := {}
var rings := {}; var live := 0
var shake_amt := 0.0

func _ready() -> void:
	var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0)); g.add_point(.35, Color(1, 1, 1, .55)); soft = GradientTexture2D.new(); soft.gradient = g; soft.fill = GradientTexture2D.FILL_RADIAL; soft.fill_from = Vector2(.5, .5); soft.fill_to = Vector2(1, .5); soft.width = 64; soft.height = 64
func rim(a: float) -> Color: return Color(SOUL.r * .7, SOUL.g * .9, SOUL.b * .85, a)
func tune() -> void:
	## each path has a colour of its own, and so does the land it takes
	SOUL = HUES[Game.flags.get("path", "")]; RenderingServer.global_shader_parameter_set("soul_color", SOUL); if Wild.I: Wild.I.souls()
	if Game.hud: Game.hud.essence()
	for u in Field.allies(): u.colour()
func where() -> Node3D:
	if root == null or not is_instance_valid(root): root = Node3D.new(); get_tree().root.add_child(root)
	return root

func _quad(size: float, add: bool, chunk: bool, pic: String) -> Mesh:
	var k := "%.2f%s%s%s" % [size, add, chunk, pic]
	if quad.has(k): return quad[k]
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true
	if chunk: m.roughness = .9; var b := BoxMesh.new(); b.size = Vector3(size, size * .5, size * .7); b.material = m; quad[k] = b; return b
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX; m.albedo_texture = soft if pic == "" else Mats.tex("fx_" + pic); m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true; m.no_depth_test = false; m.disable_receive_shadows = true; m.proximity_fade_enabled = not add; m.proximity_fade_distance = .4
	if add: m.albedo_color = Color(1.7, 1.7, 1.7)
	if pic != "": m.particles_anim_h_frames = 2; m.particles_anim_v_frames = 2; m.particles_anim_loop = false
	var q := QuadMesh.new(); q.size = Vector2(size, size); q.material = m; quad[k] = q; return q

func emitter(o: Dictionary) -> GPUParticles3D:
	## n count, life, col, col2, speed, size, grav, spread, dir, r radius, add, chunk, damp, loop, pic (wisp, flame, smoke), mesh (a prop, thrown point first)
	var p := GPUParticles3D.new(); p.amount = int(o.get("n", 16)); p.lifetime = o.get("life", .8); p.one_shot = not o.get("loop", false); p.explosiveness = 0.0 if o.get("loop", false) else o.get("ex", .92); p.fixed_fps = 30; p.visibility_aabb = AABB(Vector3(-6, -4, -6), Vector3(12, 14, 12)); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.draw_pass_1 = Mats.prop_mesh(o.mesh) if o.has("mesh") else _quad(o.get("size", .3), o.get("add", true), o.get("chunk", false), o.get("pic", "")); var key := str(o)
	if not pmats.has(key):
		var m := ParticleProcessMaterial.new(); m.direction = o.get("dir", Vector3.UP); m.spread = o.get("spread", 180.0); var s: float = o.get("speed", 3.0); m.initial_velocity_min = s * .35; m.initial_velocity_max = s; m.gravity = Vector3(0, o.get("grav", -4.0), 0); m.damping_min = o.get("damp", 1.0); m.damping_max = o.get("damp", 1.0) * 2.0; m.scale_min = .5; m.scale_max = 1.25; if o.has("mesh"): m.scale_min = o.size * .6; m.scale_max = o.size * 1.4; m.particle_flag_align_y = true
		if o.has("pic"): m.anim_offset_min = 0.0; m.anim_offset_max = 1.0
		if o.get("r", 0.0) > 0: m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; m.emission_sphere_radius = o.r
		if o.get("disc", 0.0) > 0: m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING; m.emission_ring_radius = o.disc; m.emission_ring_inner_radius = o.get("disc_in", 0.0); m.emission_ring_height = .1; m.emission_ring_axis = Vector3.UP
		if o.get("orbit", 0.0) != 0: m.orbit_velocity_min = o.orbit; m.orbit_velocity_max = o.orbit * 1.3
		if o.get("chunk", false): m.angular_velocity_min = -400; m.angular_velocity_max = 400; m.particle_flag_rotate_y = true; m.angle_min = 0; m.angle_max = 360
		if o.get("turb", 0.0) > 0: m.turbulence_enabled = true; m.turbulence_noise_strength = o.turb; m.turbulence_noise_scale = 3.0
		var g := Gradient.new(); var c: Color = o.get("col", SOUL); var c2: Color = o.get("col2", c); g.set_color(0, Color(c.r, c.g, c.b, 0.0 if o.get("loop", false) else c.a)); g.add_point(.18, c); g.set_color(g.get_point_count() - 1, Color(c2.r, c2.g, c2.b, 0)); var gt := GradientTexture1D.new(); gt.gradient = g; m.color_ramp = gt
		var cv := Curve.new(); cv.add_point(Vector2(0, .5 if o.get("grow", false) else 1.0)); cv.add_point(Vector2(1, 1.0 if o.get("grow", false) or o.get("chunk", false) else .15)); var ct := CurveTexture.new(); ct.curve = cv; m.scale_curve = ct; pmats[key] = m
	p.process_material = pmats[key]; return p

func burst(pos: Vector3, o: Dictionary) -> void:
	if live > 70: return
	var p := emitter(o); where().add_child(p); p.global_position = pos; p.emitting = true; live += 1
	p.tree_exited.connect(_gone); var tw := p.create_tween(); tw.tween_interval(p.lifetime * 1.7 + .2); tw.tween_callback(p.queue_free)
func _gone() -> void: live -= 1

func light(pos: Vector3, col: Color, e := 4.0, t := .4, r := 8.0) -> void:
	var l := OmniLight3D.new(); l.light_color = col; l.light_energy = e; l.omni_range = r; l.shadow_enabled = false; where().add_child(l); l.global_position = pos; var tw := l.create_tween(); tw.tween_property(l, "light_energy", 0.0, t).set_ease(Tween.EASE_IN); tw.tween_callback(l.queue_free)

func _ringmat(mode: int, col: Color) -> ShaderMaterial:
	var k := "%d%s" % [mode, col.to_html()]
	if not rings.has(k): var m := ShaderMaterial.new(); m.shader = load("res://shaders/ring.gdshader"); m.set_shader_parameter("mode", mode); m.set_shader_parameter("col", col); m.set_shader_parameter("noise_t", Mats.tex("noise")); rings[k] = m
	return rings[k]
func disc(pos: Vector3, r: float) -> ArrayMesh:
	var n := clampi(int(r * 1.6), 6, 18); var v := PackedVector3Array(); var u := PackedVector2Array(); var ix := PackedInt32Array(); var w := World.I
	for i in n + 1:
		for j in n + 1: var a := Vector2(float(j) / n, float(i) / n); var q := (a * 2.0 - Vector2.ONE) * r; v.append(Vector3(q.x, (maxf(w.h(pos.x + q.x, pos.z + q.y), 0.0) - pos.y + .09) if w else .05, q.y)); u.append(a)
	for i in n:
		for j in n: var k := i * (n + 1) + j; ix.append_array([k, k + 1, k + n + 1, k + 1, k + n + 2, k + n + 1])
	var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_TEX_UV] = u; ar[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar); return m
func ring(pos: Vector3, r: float, col := SOUL, t := .6, mode := 0, hold := 0.0) -> MeshInstance3D:
	if World.I: pos.y = maxf(World.I.h(pos.x, pos.z), 0.0)
	var m := MeshInstance3D.new(); m.mesh = disc(pos, r); m.material_override = _ringmat(mode, col); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; where().add_child(m); m.global_position = pos; m.set_instance_shader_parameter("k", 0.0); m.set_instance_shader_parameter("a", 1.0)
	var tw := m.create_tween(); tw.tween_method(func(k: float): m.set_instance_shader_parameter("k", k), 0.0, 1.0, t)
	if hold > 0: tw.tween_interval(hold)
	if mode > 0: tw.tween_method(func(k: float): m.set_instance_shader_parameter("a", k), 1.0, 0.0, .25)
	tw.tween_callback(m.queue_free); return m
func telegraph(pos: Vector3, r: float, t: float, col := Color(1.0, .3, .12)) -> void: ring(pos, r, col, t, 1)
func sigil(pos: Vector3, r: float, t := 1.0, hold := 1.0, col := SOUL) -> void: ring(pos, r, col, t, 2, hold)

func beam(a: Vector3, b: Vector3, col := SOUL, w := .16, t := .25) -> MeshInstance3D:
	var L := maxf(a.distance_to(b), .05); var c := CylinderMesh.new(); c.top_radius = w; c.bottom_radius = w; c.height = L; c.radial_segments = 10; c.rings = 1; c.cap_top = false; c.cap_bottom = false; var m := MeshInstance3D.new(); m.mesh = c; var mt := ShaderMaterial.new(); mt.shader = load("res://shaders/beam.gdshader"); mt.set_shader_parameter("noise_t", Mats.tex("noise")); mt.set_shader_parameter("col", col); mt.set_shader_parameter("len", L); m.material_override = mt; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; where().add_child(m)
	aim_beam(m, a, b)
	if t > 0: var tw := m.create_tween(); tw.tween_method(func(k: float): m.set_instance_shader_parameter("a", k), 1.0, 0.0, t); tw.tween_callback(m.queue_free)
	return m
func aim_beam(m: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b - a; var L := maxf(d.length(), .05); (m.mesh as CylinderMesh).height = L; (m.material_override as ShaderMaterial).set_shader_parameter("len", L); var y := d / L; var x := y.cross(Vector3.FORWARD if absf(y.z) < .9 else Vector3.RIGHT).normalized(); m.global_transform = Transform3D(Basis(x, y, x.cross(y)), a + d * .5)
func pillar(pos: Vector3, col := SOUL, h := 7.0, w := .7, t := 1.0) -> void:
	var m := beam(pos + Vector3(0, -.3, 0), pos + Vector3(0, h, 0), col, w, t); (m.material_override as ShaderMaterial).set_shader_parameter("up", 1.0)

func number(pos: Vector3, txt: String, col: Color, s := 1.0) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(pos) > 45: return
	var l := Label3D.new(); l.text = txt; l.font = load("res://assets/fonts/Cinzel.ttf"); l.font_size = 52; l.outline_size = 14; l.pixel_size = .0052 * s; l.modulate = col; l.outline_modulate = Color(0, 0, 0, .8); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.fixed_size = false; where().add_child(l); l.global_position = pos + Vector3(randf_range(-.3, .3), randf_range(0, .3), 0)
	var tw := l.create_tween().set_parallel(); tw.tween_property(l, "position:y", l.position.y + 1.1, .8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC); tw.tween_property(l, "modulate:a", 0.0, .35).set_delay(.5); tw.tween_property(l, "outline_modulate:a", 0.0, .35).set_delay(.5); tw.chain().tween_callback(l.queue_free)

var tallies := {}
const SAYS := {"own": [Color(1, 1, 1), 1.0, Vector3(0, .95, 0), .4], "crit": [Color(1, .82, .3), 1.35, Vector3(0, .95, 0), .4], "ally": [Color(.6, .93, .74), .66, Vector3(.55, .35, 0), .7], "sick": [Color(.72, .85, .3), .66, Vector3(-.55, .35, 0), .9]}
func tally(u: Node3D, eye: Vector3, a: float, how: String) -> void:
	## one number over each head for you, and a smaller one beside it for your dead. Blows that follow each other close are added up in it
	var cam := get_viewport().get_camera_3d(); if cam == null or cam.global_position.distance_to(eye) > (45.0 if how in ["own", "crit"] else 28.0) or cam.is_position_behind(eye): return
	var key := "%d%s" % [u.get_instance_id(), "own" if how == "crit" else how]; var k: Array = SAYS[how]; var t: Dictionary = tallies.get(key, {})
	if t.is_empty() or not is_instance_valid(t.l) or Game.time > t.until or Game.time > t.born + 2.2:
		var l := Label3D.new(); l.font = load("res://assets/fonts/Cinzel.ttf"); l.font_size = 52; l.outline_size = 14; l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; where().add_child(l)
		t = {"l": l, "sum": 0.0, "born": Game.time, "until": 0.0, "tw": null, "at": eye + cam.global_basis * k[2]}; tallies[key] = t; var mine := cam.unproject_position(t.at)
		for i in 5:  # not on top of one that is there already
			var hit := false
			for q in tallies.values(): if is_instance_valid(q.l) and q.l != l and Game.time < q.until + .5: var v := cam.unproject_position(q.l.global_position) - mine; if absf(v.x) < 44.0 and absf(v.y) < 24.0: hit = true
			if not hit: break
			t.at += Vector3(0, .34, 0); mine = cam.unproject_position(t.at)
		l.global_position = t.at
	t.sum += a; t.until = Game.time + k[3]; var L: Label3D = t.l; L.text = str(maxi(1, int(t.sum))); if how == "crit" or L.text.length() < 2 or t.born == Game.time: L.modulate = k[0]
	if t.tw: t.tw.kill()
	L.modulate.a = 1.0; L.outline_modulate = Color(0, 0, 0, .8); L.pixel_size = .0052 * k[1] * 1.28; var tw := L.create_tween().set_parallel(); t.tw = tw; tw.tween_property(L, "pixel_size", .0052 * k[1], .16).set_ease(Tween.EASE_OUT); tw.tween_property(L, "global_position:y", L.global_position.y + .5, k[3] + .4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(L, "modulate:a", 0.0, .3).set_delay(k[3] + .1); tw.tween_property(L, "outline_modulate:a", 0.0, .3).set_delay(k[3] + .1); tw.chain().tween_callback(func(): L.queue_free(); tallies.erase(key))

var stop_at := 0
func stop(t := .05) -> void:
	## the world catches its breath on a heavy blow
	var now := Time.get_ticks_msec(); if now < stop_at or Engine.time_scale < .99 or get_tree().paused: return
	stop_at = now + 260; Engine.time_scale = .12; get_tree().create_timer(t, true, false, true).timeout.connect(func(): if Engine.time_scale < .2: Engine.time_scale = 1.0)
func slow(k: float, t: float) -> void:
	## the world waits for something. t is in real seconds
	var was := Engine.time_scale; if was < .99 or get_tree().paused: return
	Engine.time_scale = k * was; get_tree().create_timer(t, true, false, true).timeout.connect(func(): if absf(Engine.time_scale - k * was) < .001: Engine.time_scale = was)
func shake(a: float) -> void: shake_amt = minf(1.0, maxf(shake_amt, a) * float(Settings.shake))

# ---- recipes
func blood(p: Vector3, d := Vector3.UP) -> void: burst(p, {"n": 14, "col": Color(.35, .015, .01, .95), "col2": Color(.12, 0, 0), "speed": 4.2, "size": .13, "grav": -11.0, "add": false, "life": .6, "spread": 70.0})
func bone(p: Vector3, n := 12) -> void: burst(p, {"n": n, "mesh": "fx_bone", "speed": 6.0, "size": .26, "grav": -13.0, "life": .9, "damp": .4})
func dust(p: Vector3, r := .6, n := 12) -> void: burst(p, {"n": n, "pic": "smoke", "col": Color(.4, .36, .32, .6), "speed": 1.7, "size": 1.3, "grav": .5, "add": false, "life": 1.1, "r": r, "grow": true})
func soul(p: Vector3, n := 18, col := SOUL) -> void: burst(p, {"n": maxi(3, n * 2 / 3), "pic": "wisp", "col": Color(col, .85), "speed": 2.6, "size": .42, "grav": 2.6, "life": 1.2, "turb": 1.2, "r": .3}); if n > 9: burst(p, {"n": n / 2, "col": col, "speed": 3.6, "size": .07, "grav": 1.5, "life": .9, "turb": 1.6, "r": .3})
func holy(p: Vector3, n := 16) -> void: burst(p, {"n": n, "col": HOLY, "col2": Color(1, .4, .1), "speed": 4.0, "size": .18, "grav": -1.0, "life": .6})
func rise(p: Vector3) -> void:
	burst(p, {"n": 26, "col": Color(.2, .16, .13), "col2": Color(.1, .08, .07), "speed": 4.4, "size": .12, "grav": -12.0, "add": false, "chunk": true, "life": 1.0, "disc": .7, "spread": 35.0}); burst(p, {"n": 16, "pic": "wisp", "col": Color(SOUL, .8), "speed": 2.4, "size": .5, "grav": 2.4, "life": 1.4, "disc": .6, "spread": 20.0, "turb": .8, "ex": .4}); burst(p, {"n": 14, "pic": "flame", "col": Color(SOUL, .5), "speed": 1.6, "size": 1.0, "grav": 2.0, "life": .8, "disc": .7, "spread": 12.0, "ex": .5}); sigil(p, 1.5, .5, .7); light(p + Vector3.UP, SOUL, 3.5, 1.3, 7.0)
func _light(n: String, pos: Vector3, col: Color, body := .25) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = Mats.prop_mesh(n) if n != "" else SphereMesh.new(); var mt := ShaderMaterial.new(); mt.shader = load("res://shaders/ghost.gdshader"); mt.set_shader_parameter("col", col); mt.set_shader_parameter("body", body); mt.set_shader_parameter("noise_t", Mats.tex("noise")); m.material_override = mt; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; where().add_child(m); m.global_position = pos; return m
func dome(p: Vector3, r: float, col := SOUL, t := .42) -> void:
	## the air, pushed
	var m := _light("", p, col, .05); var tw := m.create_tween().set_parallel(); tw.tween_method(func(k: float): m.scale = Vector3.ONE * r * 2.0 * k, .15, 1.0, t).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART); tw.tween_method(func(k: float): m.set_instance_shader_parameter("a", k), 1.0, 0.0, t); tw.chain().tween_callback(m.queue_free)
func apparition(p: Vector3, yaw: float, size: float, col := VOID, t := 1.25) -> void:
	## a face, the size of a house, and only for a moment
	var m := _light("fx_skull", p, col, .3); m.material_override.set_shader_parameter("face", 1.0); m.rotation = Vector3(.22, yaw, 0); var f := Vector3(sin(yaw), 0, cos(yaw)); var tw := m.create_tween().set_parallel(); tw.tween_method(func(k: float): m.scale = Vector3.ONE * size * k, .3, 1.0, t * .45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK); tw.tween_property(m, "global_position", p + f * size * .55 - Vector3.UP * size * .12, t).set_ease(Tween.EASE_OUT); tw.tween_method(func(k: float): m.set_instance_shader_parameter("a", k), 1.0, 0.0, t * .55).set_delay(t * .45); tw.chain().tween_callback(m.queue_free)
	burst(p, {"n": 34, "pic": "wisp", "col": Color(col, .8), "speed": 9.0, "size": .8, "grav": 1.0, "life": 1.3, "damp": 3.0, "r": 1.2, "turb": 1.4}); light(p, col, 6.0, t, 16.0)
func flare(p: Vector3, col := SOUL) -> void: burst(p, {"n": 9, "pic": "flame", "col": Color(col, .8), "speed": 2.2, "size": .5, "grav": 1.2, "life": .4, "damp": 3.0}); light(p, col, 2.6, .25, 6.0)
func mark(u: Node3D, h: float, col: Color, t: float) -> void:
	## something has been done to this one, and it shows
	var e := emitter({"n": 7, "loop": true, "pic": "wisp", "col": Color(col, .8), "speed": .5, "size": .34, "grav": .7, "life": 1.1, "r": .3}); u.add_child(e); e.position.y = h; e.emitting = true; var tw := e.create_tween(); tw.tween_interval(t); tw.tween_callback(e.queue_free)
func explode(p: Vector3, r: float) -> void:
	burst(p + Vector3(0, .5, 0), {"n": 46, "col": Color(.4, .02, .01, .95), "col2": Color(.1, 0, 0), "speed": 10.0, "size": .24, "grav": -13.0, "add": false, "life": .8, "damp": 1.5}); bone(p + Vector3(0, .6, 0), 26); burst(p + Vector3(0, .7, 0), {"n": 26, "pic": "flame", "col": Color(SOUL, .8), "col2": Color(SOUL.darkened(.6), .4), "speed": 7.0, "size": 1.3, "grav": 1.0, "life": .55, "damp": 6.0}); burst(p + Vector3(0, .6, 0), {"n": 12, "pic": "wisp", "col": SOUL, "speed": 5.0, "size": .6, "grav": 3.0, "life": 1.3, "damp": 3.0, "turb": 1.0}); burst(p + Vector3(0, .5, 0), {"n": 16, "pic": "smoke", "col": Color(.1, .09, .1, .75), "speed": 3.4, "size": 2.2, "grav": 1.2, "add": false, "life": 1.5, "damp": 2.5, "grow": true}); dome(p, r * .8); ring(p, r, SOUL, .55); light(p + Vector3.UP, SOUL, 8.0, .45, r * 2.4); shake(.35)

func flame(p: Vector3, r: float, par: Node = null, group := "") -> Node3D:
	## layered fire: a bright core, licking tongues, embers and smoke
	var n := Node3D.new(); (par if par else where()).add_child(n); n.global_position = p; n.set_meta("hum", "flame"); n.add_to_group("hum"); if group != "": n.add_to_group(group)
	for o in [{"n": 46, "pic": "flame", "col": Color(1, .42, .1, .55), "col2": Color(.7, .06, .0), "speed": 1.7, "size": 1.05 * r, "grav": 3.4, "life": .85, "disc": r * .75, "spread": 14.0, "turb": .8}, {"n": 26, "pic": "flame", "col": Color(1, .72, .3, .5), "col2": Color(1, .2, .02), "speed": 1.0, "size": .7 * r, "grav": 2.4, "life": .5, "disc": r * .5, "spread": 10.0}, {"n": 18, "col": Color(1, .5, .15, 1), "col2": Color(1, .1, 0), "speed": 2.6, "size": .05, "grav": 1.4, "life": 2.2, "disc": r * .8, "spread": 30.0, "turb": 2.0}]: var q: Dictionary = o; q["loop"] = true; var e := emitter(q); n.add_child(e); e.position.y = r * .2; e.emitting = true
	var s := emitter({"n": 16, "loop": true, "col": Color(.05, .045, .045, .3), "col2": Color(.02, .02, .02), "speed": 1.4, "size": 1.6 * r, "grav": 1.2, "life": 3.0, "disc": r * .5, "spread": 14.0, "add": false, "grow": true}); n.add_child(s); s.position.y = r * 1.7; s.emitting = true; return n
