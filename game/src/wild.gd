class_name Wild extends Node3D
## Weather and small life around the player: snow, ash, rain, pollen, crows, bats, drifting souls.

static var I: Wild
var sets := {}; var mist: FogVolume; var flocks: Array = []; var ft := 6.0; var bird: ArrayMesh; var bmat: ShaderMaterial; var bolt_t := 0.0

func _init() -> void: I = self
func _ready() -> void:
	var B := Vector3(26, 9, 26)
	sets["snow"] = _air({"n": 2000, "life": 6.0, "col": Color(.97, .98, 1, .95), "size": .1, "vel": Vector3(-.8, -1.7, .4), "sp": .7, "turb": .5}, Vector3(18, 8, 18))
	sets["ash"] = _air({"n": 900, "life": 7.0, "col": Color(.5, .46, .44, .9), "size": .1, "vel": Vector3(1.2, -.5, .3), "sp": .8, "turb": 1.0, "mix": true}, B)
	sets["ember"] = _air({"n": 130, "life": 5.0, "col": Color(1, .42, .1, 1), "size": .055, "vel": Vector3(1.0, .7, .2), "sp": .8, "turb": 1.6}, B)
	sets["pollen"] = _air({"n": 260, "life": 9.0, "col": Color(1, .86, .5, .8), "size": .055, "vel": Vector3(.5, .05, .2), "sp": .3, "turb": .8}, B)
	sets["petal"] = _air({"n": 200, "life": 9.0, "col": Color(1, .9, .74, .9), "size": .06, "vel": Vector3(.7, -.5, .3), "sp": .4, "turb": .9, "mix": true}, B)
	sets["fly"] = _air({"n": 70, "life": 7.0, "col": Color(.75, 1, .45, 1), "size": .045, "vel": Vector3(0, .05, 0), "sp": .4, "turb": 1.4}, Vector3(24, 2.4, 24))
	souls()
	sets["rain"] = _air({"n": 2200, "life": .9, "col": Color(.72, .8, .88, .5), "size": .017, "long": .8, "vel": Vector3(-1.4, -17, .6), "sp": .6, "turb": 0.0}, Vector3(14, 8, 14))
	mist = FogVolume.new(); mist.size = Vector3(150, 7, 150); mist.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX; var fm := FogMaterial.new(); fm.density = 0.0; fm.height_falloff = .55; fm.edge_fade = .35; fm.albedo = Color(.75, .82, .85); var nt := NoiseTexture3D.new(); nt.width = 48; nt.height = 16; nt.depth = 48; nt.seamless = true; var fn := FastNoiseLite.new(); fn.frequency = .045; nt.noise = fn; fm.density_texture = nt; mist.material = fm; add_child(mist)
	bmat = ShaderMaterial.new(); bmat.shader = load("res://shaders/bird.gdshader"); bird = _bird()

func souls() -> void:
	if sets.has("souls"): sets["souls"].queue_free()
	sets["souls"] = _air({"n": 170, "life": 7.0, "col": Color(Fx.SOUL, .8), "size": .06, "vel": Vector3(0, .55, 0), "sp": .3, "turb": 1.0}, Vector3(26, 5, 26))
func _air(o: Dictionary, box: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new(); p.amount = o.n; p.lifetime = o.life; p.preprocess = o.life * .7; p.fixed_fps = 0; p.visibility_aabb = AABB(-box * 1.6, box * 3.2); p.local_coords = false; p.emitting = false; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new(); m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; m.emission_box_extents = box; var v: Vector3 = o.vel; m.direction = v.normalized(); m.spread = 12.0; m.initial_velocity_min = v.length() * .75; m.initial_velocity_max = v.length() * 1.25; m.gravity = Vector3.ZERO; m.scale_min = .5; m.scale_max = 1.5
	if o.turb > 0: m.turbulence_enabled = true; m.turbulence_noise_strength = o.turb; m.turbulence_noise_scale = 4.0; m.turbulence_influence_min = .05; m.turbulence_influence_max = .16
	var g := Gradient.new(); var c: Color = o.col; g.set_color(0, Color(c.r, c.g, c.b, 0)); g.add_point(.15, c); g.add_point(.8, c); g.set_color(g.get_point_count() - 1, Color(c.r, c.g, c.b, 0)); var gt := GradientTexture1D.new(); gt.gradient = g; m.color_ramp = gt; p.process_material = m
	var q := QuadMesh.new(); q.size = Vector2(o.size, o.get("long", o.size)); var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.vertex_color_use_as_albedo = true; s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.albedo_texture = Fx.soft; s.blend_mode = BaseMaterial3D.BLEND_MODE_MIX if o.get("mix", false) or o.has("long") else BaseMaterial3D.BLEND_MODE_ADD; s.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y if o.has("long") else BaseMaterial3D.BILLBOARD_PARTICLES; s.billboard_keep_scale = true; s.disable_receive_shadows = true; s.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA; s.distance_fade_min_distance = 1.0; s.distance_fade_max_distance = 3.2; q.material = s; p.draw_pass_1 = q; add_child(p); return p

func _bird() -> ArrayMesh:
	var v := PackedVector3Array([Vector3(0, 0, .2), Vector3(-.045, .02, 0), Vector3(.045, .02, 0), Vector3(0, .05, 0), Vector3(0, 0, -.24), Vector3(-.36, .03, -.02), Vector3(.36, .03, -.02), Vector3(-.2, .02, -.13), Vector3(.2, .02, -.13), Vector3(-.2, .03, .07), Vector3(.2, .03, .07), Vector3(0, .055, .16), Vector3(0, .02, .29), Vector3(-.06, .01, -.3), Vector3(.06, .01, -.3)])
	var ix := PackedInt32Array([1, 0, 3, 0, 2, 3, 3, 4, 1, 3, 2, 4, 1, 9, 7, 9, 5, 7, 2, 8, 10, 10, 8, 6, 0, 11, 3, 11, 12, 0, 4, 13, 14]); var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_INDEX] = ix; var n := PackedVector3Array(); n.resize(v.size()); n.fill(Vector3.UP); ar[Mesh.ARRAY_NORMAL] = n; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar); return m

func set_air(n: String, k: float) -> void: var p: GPUParticles3D = sets[n]; p.emitting = k > .03; p.amount_ratio = clampf(k, .02, 1.0)
func update(p: Vector3, dt: float) -> void:
	if not visible: Sfx.ambience("rain", false); return  # there is none of this underground
	var w := World.I.region_weights(p.x, p.z); var c := World.I.corrupt(p.x, p.z); if Vector2(p.x, p.z).length() < 115.0: w = PackedFloat32Array([.3, 0, 0, 0, 0, 0])
	var q: float = [.35, .6, 1.0, 1.0][Settings.quality]; global_position = Vector3(p.x, World.I.h(p.x, p.z) + 4.0, p.z)
	var N: Dictionary = Atmos.I.now; var rain: float = N.rain * (1.0 - w[3]); var dry := clampf(1.0 - rain * 1.6, 0, 1)
	var live := 1.0 - c; set_air("snow", w[3] * minf(N.snow, 2.0) * .5 * q * 1.6); set_air("ash", maxf(w[5] * (.55 + .45 * N.ash), c * .35) * q); set_air("ember", w[5] * (.6 + .4 * N.ash) * q); set_air("pollen", w[1] * live * dry * q); set_air("petal", w[4] * live * dry * q); set_air("fly", maxf(w[0], w[2] * clampf(1.0 - Atmos.I.cur.get("st", 0.0) * -1.0, 0, 1) * float(Atmos.I.cur.get("st", 0.0) > .5)) * live * dry * q); set_air("souls", c * q); set_air("rain", rain * live * q)
	for k in ["snow", "rain", "ash"]: sets[k].speed_scale = 1.0 + maxf(N.gust - 1.0, 0.0) * (.5 if k != "rain" else .12)
	var fm := mist.material as FogMaterial; fm.density = lerpf(fm.density, (w[0] * .016 + w[2] * .02 + w[3] * .005 + c * .008) * (1.0 if Settings.quality >= 2 else 0.0), 1.0 - exp(-dt)); mist.global_position = Vector3(p.x, World.I.h(p.x, p.z) + 1.6, p.z); fm.albedo = Color(.75, .82, .85).lerp(Color(.35, .9, .65), c)
	Sfx.ambience("rain", rain * live > .25)
	if N.bolt * live > .5 and Atmos.I.override.is_empty():
		bolt_t -= dt
		if bolt_t <= 0: bolt_t = randf_range(9, 24); Atmos.I.flash = 1.0; get_tree().create_timer(randf_range(.6, 2.2), false).timeout.connect(func(): Sfx.ui("thunder", randf_range(-12, -5), randf_range(.8, 1.1)))
	ft -= dt
	if ft <= 0:
		ft = randf_range(9, 20)
		if flocks.size() < 3: _flock(p, c)
	for f in flocks.duplicate(): _birds(f, p, dt)

func _flock(p: Vector3, c: float) -> void:
	var a := randf() * TAU; var o := World.I.ground(p + Vector3(sin(a), 0, cos(a)) * randf_range(24, 40)); if World.I.h(o.x, o.z) < 1.0 or World.I.grad(o.x, o.z).length() > .5: return
	var night := c > .5; var f := {"at": o, "up": night, "t": 0.0, "b": [], "dir": Vector3(sin(a + 1.4), .55, cos(a + 1.4)).normalized(), "night": night}
	for i in randi_range(4, 9): var m := MeshInstance3D.new(); m.mesh = bird; m.material_override = bmat; add_child(m); m.top_level = true; var q := o + Vector3(randf_range(-2.4, 2.4), 0, randf_range(-2.4, 2.4)); m.global_position = World.I.ground(q) + Vector3(0, .07 if not night else randf_range(5, 9), 0); m.rotation.y = randf() * TAU; m.scale = Vector3.ONE * randf_range(.85, 1.15) * (1.0 if not night else .8); m.set_instance_shader_parameter("flap", 1.0 if night else 0.0); m.set_instance_shader_parameter("ph", randf()); f.b.append([m, randf_range(.8, 1.25), randf() * TAU])
	flocks.append(f)
func _birds(f: Dictionary, p: Vector3, dt: float) -> void:
	f.t += dt; var d: float = (f.at as Vector3).distance_to(p)
	if not f.up and (d < 13.0 or f.t > 45):
		f.up = true; f.t = 0.0; Sfx.at("crows", f.at, -2)
		for b in f.b: b[0].set_instance_shader_parameter("flap", 1.0)
	if f.up:
		for b in f.b:
			var m: MeshInstance3D = b[0]
			if f.night: var a: float = b[2] + f.t * 1.3 * b[1]; var t: Vector3 = f.at + Vector3(sin(a) * 9 * b[1], 6.0 + sin(a * 2.3) * 2.0, cos(a) * 9); m.look_at(t + Vector3(cos(a), 0, -sin(a)) * -2.0, Vector3.UP); m.global_position = t
			else: var v: Vector3 = (f.dir + Vector3(sin(f.t * 2.0 + b[2]) * .3, 0, cos(f.t * 1.7 + b[2]) * .3)).normalized() * 9.0 * b[1] * minf(1.0, f.t * 1.5 + .2); m.global_position += v * dt; m.look_at(m.global_position - v, Vector3.UP)
	elif randf() < dt * .8: var b: Array = f.b.pick_random(); b[0].rotation.y += randf_range(-1, 1)
	if (f.up and f.t > (14.0 if not f.night else 26.0)) or d > 90:
		for b in f.b: b[0].queue_free()
		flocks.erase(f)
