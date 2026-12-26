class_name Atmos extends Node3D
## Sky, light and fog. Every region has its own mood; fallen regions sink into soul-lit night.

static var I: Atmos
var env := Environment.new(); var sky := ShaderMaterial.new(); var sun := DirectionalLight3D.new(); var fill := DirectionalLight3D.new(); var cam_attr := CameraAttributesPractical.new()
var cur := {}
var override := {}
var flash := 0.0; var haze := 1.0
# top, horizon, cloud, sun colour, energy, elevation, azimuth, ambient, amb energy, fog colour, density, cover, stars, aurora, sun disc
const KEY := ["top", "hor", "cloud", "sunc", "e", "el", "az", "amb", "ae", "fog", "fd", "cov", "st", "au", "di"]
const P := [
	[Color(.05, .085, .175), Color(.24, .31, .43), Color(.31, .35, .45), Color(.68, .79, 1.0), 1.6, 36, 205, Color(.33, .41, .60), .64, Color(.135, .185, .275), .0032, .46, 1.0, 0.0, .9],
	[Color(.2, .38, .66), Color(.97, .74, .5), Color(.99, .82, .66), Color(1.0, .76, .46), 2.35, 21, 285, Color(.5, .58, .82), .7, Color(.74, .66, .6), .0019, .42, 0.0, 0.0, 1.0],
	[Color(.13, .19, .21), Color(.42, .50, .47), Color(.44, .50, .50), Color(.78, .88, .74), 1.05, 42, 160, Color(.40, .50, .48), .66, Color(.33, .41, .39), .0085, .8, 0.0, 0.0, .4],
	[Color(.12, .24, .48), Color(.70, .78, .90), Color(.88, .90, .96), Color(.93, .95, 1.0), 1.75, 27, 130, Color(.52, .62, .82), .68, Color(.66, .75, .88), .0030, .42, .25, .25, 1.0],
	[Color(.16, .36, .70), Color(.86, .74, .56), Color(1.0, .94, .84), Color(1.0, .86, .62), 2.35, 38, 235, Color(.62, .66, .78), .62, Color(.72, .68, .60), .0013, .4, 0.0, 0.0, 1.0],
	[Color(.075, .08, .115), Color(.74, .34, .15), Color(.25, .215, .24), Color(1.0, .66, .44), 1.75, 24, 320, Color(.37, .41, .54), .86, Color(.25, .205, .215), .0040, .68, .15, 0.0, .9]]
# what else the sky does over each land. Each lists only what is different from its everyday face, and how much it rains, snows and blows
const MOODS := [
	[{},
		{"top": Color(.045, .075, .16), "hor": Color(.2, .27, .42), "cloud": Color(.34, .4, .52), "e": 1.55, "el": 48, "fd": .0018, "cov": .2, "st": 1.5, "di": 1.0},
		{"top": Color(.05, .065, .09), "hor": Color(.15, .18, .22), "cloud": Color(.17, .19, .23), "e": .85, "ae": .72, "fd": .0062, "cov": .95, "st": 0.0, "di": .1, "rain": 1.0, "gust": 1.9, "bolt": 1.0},
		{"top": Color(.15, .17, .29), "hor": Color(.62, .43, .44), "cloud": Color(.52, .42, .47), "sunc": Color(1.0, .74, .66), "e": 1.7, "ae": .85, "el": 13, "az": 118, "fog": Color(.46, .39, .43), "fd": .007, "cov": .35, "st": .25, "gust": .4}],
	[{},
		{"top": Color(.13, .17, .25), "hor": Color(1.0, .66, .3), "cloud": Color(.36, .34, .39), "sunc": Color(1.0, .66, .3), "e": 2.5, "el": 9, "az": 262, "fog": Color(.62, .47, .36), "fd": .0026, "cov": .82, "rain": .35, "gust": 1.5},
		{"top": Color(.06, .1, .25), "hor": Color(.62, .42, .47), "cloud": Color(.4, .36, .5), "sunc": Color(.72, .78, 1.0), "e": .95, "el": 24, "amb": Color(.42, .46, .68), "fog": Color(.3, .29, .42), "fd": .0032, "cov": .4, "st": .7, "di": .8, "gust": .5},
		{"top": Color(.24, .46, .8), "hor": Color(.9, .86, .72), "cloud": Color(1.0, .97, .9), "sunc": Color(1.0, .93, .76), "e": 2.5, "el": 52, "az": 220, "fog": Color(.8, .77, .66), "fd": .0014, "cov": .36, "gust": 1.3}],
	[{"rain": .45},
		{"top": Color(.2, .3, .34), "hor": Color(.78, .74, .52), "cloud": Color(.72, .72, .6), "sunc": Color(1.0, .87, .58), "e": 2.2, "el": 27, "az": 145, "fog": Color(.5, .53, .38), "fd": .0068, "cov": .42, "di": .9, "gust": .5},
		{"top": Color(.07, .1, .11), "hor": Color(.22, .27, .26), "cloud": Color(.24, .28, .28), "e": .8, "ae": .72, "fd": .0108, "cov": 1.0, "di": 0.0, "rain": 1.0, "gust": 2.2, "bolt": 1.0},
		{"top": Color(.03, .06, .1), "hor": Color(.11, .19, .22), "cloud": Color(.16, .22, .26), "sunc": Color(.6, .82, 1.0), "e": 2.1, "el": 50, "amb": Color(.36, .5, .58), "ae": 1.0, "fog": Color(.16, .25, .27), "fd": .0046, "cov": .3, "st": 1.0, "di": .9, "gust": .6}],
	[{"snow": 1.0},
		{"top": Color(.44, .5, .58), "hor": Color(.76, .8, .86), "cloud": Color(.78, .81, .86), "e": 1.0, "ae": .95, "fog": Color(.7, .75, .82), "fd": .013, "cov": .95, "st": 0.0, "au": 0.0, "di": 0.0, "snow": 2.0, "gust": 2.6},
		{"top": Color(.2, .22, .5), "hor": Color(1.0, .6, .52), "cloud": Color(1.0, .66, .62), "sunc": Color(1.0, .58, .44), "e": 2.0, "el": 10, "az": 268, "amb": Color(.56, .54, .8), "fog": Color(.76, .58, .64), "fd": .0024, "cov": .38, "st": .3, "au": 0.0, "snow": .25, "gust": .6},
		{"top": Color(.015, .035, .1), "hor": Color(.1, .19, .3), "cloud": Color(.16, .22, .34), "sunc": Color(.66, .8, 1.0), "e": 1.25, "el": 40, "amb": Color(.34, .44, .7), "fog": Color(.16, .24, .36), "fd": .0024, "cov": .16, "st": 1.6, "au": 1.7, "snow": .15, "gust": .5}],
	[{},
		{"top": Color(.42, .47, .54), "hor": Color(.78, .78, .77), "cloud": Color(.82, .83, .84), "sunc": Color(.95, .95, 1.0), "e": 1.35, "el": 55, "ae": .85, "fog": Color(.68, .69, .7), "fd": .0026, "cov": .92, "di": .1, "rain": .3, "gust": 1.4},
		{"top": Color(.17, .22, .46), "hor": Color(1.0, .56, .3), "cloud": Color(1.0, .6, .42), "sunc": Color(1.0, .62, .32), "e": 2.5, "el": 11, "az": 258, "fog": Color(.78, .5, .36), "fd": .0018, "cov": .5, "gust": .7},
		{"top": Color(.03, .05, .14), "hor": Color(.3, .27, .36), "cloud": Color(.26, .27, .4), "sunc": Color(.7, .8, 1.0), "e": 1.05, "el": 42, "amb": Color(.38, .44, .66), "fog": Color(.2, .21, .3), "fd": .002, "cov": .35, "st": 1.1, "di": .9, "gust": .6}],
	[{},
		{"top": Color(.13, .05, .04), "hor": Color(.78, .27, .1), "cloud": Color(.42, .17, .12), "sunc": Color(1.0, .45, .24), "e": 1.7, "el": 13, "fog": Color(.46, .19, .1), "fd": .0092, "cov": .9, "gust": 2.6, "ash": 1.0},
		{"top": Color(.32, .3, .24), "hor": Color(.74, .66, .42), "cloud": Color(.6, .55, .4), "sunc": Color(1.0, .88, .58), "e": 1.8, "el": 46, "amb": Color(.52, .48, .4), "fog": Color(.56, .5, .34), "fd": .0072, "cov": .7, "st": 0.0, "di": .5, "gust": .7},
		{"top": Color(.02, .015, .03), "hor": Color(.22, .07, .06), "cloud": Color(.14, .07, .08), "sunc": Color(.85, .5, .55), "e": .8, "el": 36, "amb": Color(.34, .26, .34), "fog": Color(.12, .06, .07), "fd": .0046, "cov": .5, "st": 1.0, "di": .7, "gust": .9}]]
const EXTRA := ["rain", "snow", "gust", "bolt", "ash"]; const SPELL := 330.0; const TURN := 45.0
static var sky_of := []  # every mood of every land, written out in full, once
var force := -1  # for looking at one of them
func figures(t: Texture2D, on_: bool) -> void: sky.set_shader_parameter("figures", t); sky.set_shader_parameter("figured", 1.0 if on_ else 0.0)  # whoever you have been put up there as
var held := {}  # a land that is being kept at one of them for a reason
var now := {"rain": 0.0, "snow": 0.0, "gust": 1.0, "bolt": 0.0, "ash": 0.0}; var wet := 0.0
const DEAD := [Color(.02, .032, .055), Color(.075, .15, .165), Color(.11, .16, .185), Color(.60, .92, .88), 1.2, 40, 200, Color(.33, .42, .46), 1.3, Color(.075, .13, .145), .0052, .5, 1.0, 1.0, .5]

const ISLE := [Color(.03, .055, .12), Color(.16, .2, .32), Color(.2, .23, .34), Color(.62, .74, 1.0), 1.05, 38, 180, Color(.3, .38, .56), .62, Color(.13, .17, .27), .0036, .42, 1.0, .35, .8]  # nobody has ever seen the middle of the lake by day

# each shore of the lake has a sky to itself: whose it starts from, what is different, and what falls out of it
const COAST := {
	"weir": [0, {"top": Color(.17, .22, .3), "hor": Color(.62, .66, .64), "cloud": Color(.52, .56, .58), "sunc": Color(.86, .9, .88), "e": 1.15, "el": 9, "az": 96, "amb": Color(.42, .5, .54), "ae": .82, "fog": Color(.44, .5, .52), "fd": .0105, "cov": .72, "st": .0, "di": .5}, {"gust": .3}],
	"fair": [1, {"top": Color(.1, .12, .3), "v": .4, "hor": Color(1.0, .56, .36), "cloud": Color(.6, .4, .5), "sunc": Color(1.0, .55, .34), "e": 1.35, "el": 5, "az": 250, "amb": Color(.5, .42, .6), "ae": .78, "fog": Color(.46, .35, .42), "fd": .0026, "cov": .4, "st": .9, "di": 1.0}, {"gust": .6}],
	"sawyer": [2, {"v": .3, "top": Color(.28, .3, .26), "hor": Color(.95, .66, .3), "cloud": Color(.7, .55, .36), "sunc": Color(1.0, .72, .38), "e": 2.7, "el": 17, "az": 140, "amb": Color(.52, .47, .4), "ae": .95, "fog": Color(.58, .47, .32), "fd": .0042, "cov": .55, "st": .0, "di": .8}, {"gust": .8}],
	"harbour": [3, {"top": Color(.012, .03, .085), "hor": Color(.09, .22, .3), "cloud": Color(.14, .22, .32), "sunc": Color(.62, .84, 1.0), "e": 1.15, "el": 34, "amb": Color(.32, .48, .66), "ae": .8, "fog": Color(.13, .24, .33), "fd": .003, "cov": .12, "st": 1.7, "au": 1.5, "di": .8}, {"gust": .4}],
	"kings": [4, {"v": .5, "top": Color(.26, .36, .62), "hor": Color(1.0, .74, .4), "cloud": Color(1.0, .8, .58), "sunc": Color(1.0, .76, .42), "e": 2.7, "el": 12, "az": 235, "amb": Color(.62, .56, .56), "ae": .8, "fog": Color(.86, .68, .46), "fd": .0021, "cov": .3, "st": .0, "di": 1.0}, {"gust": .3}],
	"engine": [5, {"v": .55, "top": Color(.05, .012, .03), "hor": Color(1.0, .3, .06), "cloud": Color(.3, .08, .07), "sunc": Color(1.0, .36, .14), "e": 1.5, "el": 7, "az": 300, "amb": Color(.46, .24, .22), "ae": .85, "fog": Color(.4, .12, .06), "fd": .0068, "cov": .7, "st": .3, "di": 1.0}, {"gust": 2.2, "ash": 1.0}]}
static func moods() -> Array:
	if sky_of.is_empty():
		for r in 6:
			sky_of.append([])
			for m: Dictionary in MOODS[r]:
				var o := []
				for i in KEY.size(): var v: Variant = m.get(KEY[i], P[r][i]); o.append(v if v is Color else float(v))
				for k: String in EXTRA: o.append(float(m.get(k, 1.0 if k == "gust" else 0.0)))
				sky_of[r].append(o)
	return sky_of
static func which(r: int, slot: int) -> int:
	## the first time you see a land it is wearing its own face. After that they take turns, in an order of its own, and never twice running
	if slot <= 0: return 0
	return (slot * [1, 3][absi(hash(r * 7 + slot / 4)) % 2] + r * int(slot > 3)) % 4
func mood(r: int) -> Array:
	## [the one it is leaving, the one it is coming to, how far along]
	if force >= 0: return [force, force, 1.0]
	if held.has(r): return [int(held[r]), int(held[r]), 1.0]
	var since := float(Game.flags.get("sky%d" % r, -1.0)); if since < 0: return [0, 0, 1.0]
	var t := maxf(Game.time - since, 0.0); var slot := int(t / SPELL); return [which(r, maxi(slot - 1, 0)), which(r, slot), smoothstep(0.0, 1.0, clampf((t - slot * SPELL) / TURN, 0, 1))]
static func dead(i: int) -> Variant:
	## a taken land leans toward the colour of whoever took it
	if not DEAD[i] is Color: return float(DEAD[i])
	var c: Color = DEAD[i]; var L := c.get_luminance() / maxf(Fx.SOUL.get_luminance(), .1); return c if Fx.SOUL == Fx.HUES[""] else c.lerp(Fx.SOUL * L, .5)
func _init() -> void: I = self
func _ready() -> void:
	var we := WorldEnvironment.new(); we.environment = env; we.camera_attributes = cam_attr; add_child(we)
	sky.shader = load("res://shaders/sky.gdshader"); sky.set_shader_parameter("noise_t", Mats.tex("noise"))
	var s := Sky.new(); s.sky_material = sky; s.radiance_size = Sky.RADIANCE_SIZE_128; s.process_mode = Sky.PROCESS_MODE_INCREMENTAL; env.sky = s
	env.background_mode = Environment.BG_SKY; env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.3
	env.glow_enabled = true; env.glow_intensity = 0.75; env.glow_bloom = 0.04; env.glow_hdr_threshold = 1.0; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true; env.fog_aerial_perspective = 0.35; env.fog_sky_affect = 0.25; env.fog_sun_scatter = 0.12; env.fog_height = 6.0; env.fog_height_density = 0.012
	env.adjustment_enabled = true; env.adjustment_contrast = 1.07; env.adjustment_saturation = 1.08
	sun.shadow_enabled = true; sun.directional_shadow_max_distance = 130; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS; sun.directional_shadow_fade_start = 0.85; sun.shadow_bias = 0.04; sun.shadow_normal_bias = 1.6; sun.directional_shadow_blend_splits = true; sun.light_angular_distance = 0.6; add_child(sun)
	fill.shadow_enabled = false; fill.light_specular = 0.2; fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY; add_child(fill); quality()

func quality() -> void:
	var q: int = Settings.quality; sky.set_shader_parameter("folds", [8, 12, 18, 24][q])
	env.volumetric_fog_enabled = q >= 2; env.volumetric_fog_density = 0.012; env.volumetric_fog_length = 90; env.volumetric_fog_anisotropy = 0.55; env.volumetric_fog_gi_inject = 0.0; env.volumetric_fog_ambient_inject = 0.35
	env.ssao_enabled = q >= 1; env.ssao_radius = 1.4; env.ssao_intensity = 2.2; env.ssil_enabled = q >= 3; env.ssr_enabled = q >= 2; env.ssr_max_steps = 48
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q >= 1 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; sun.directional_shadow_max_distance = [70, 110, 130, 170][q]
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096, 8192][q], true)
	if is_inside_tree(): get_viewport().msaa_3d = Viewport.MSAA_2X if q >= 3 else Viewport.MSAA_DISABLED; get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA

func want(p: Vector3) -> Dictionary:
	if not override.is_empty(): return override
	var o := {}; var w := World.I.region_weights(p.x, p.z); var c := World.I.corrupt(p.x, p.z); var far := clampf((165.0 - Vector2(p.x, p.z).length()) / 75.0, 0, 1)
	var S := moods(); var M := []; for r in 6: M.append(mood(r) if w[r] > .001 else [])
	for j in EXTRA.size():
		var v := 0.0; for r in 6: if w[r] > .001: v += lerpf(S[r][M[r][0]][KEY.size() + j], S[r][M[r][1]][KEY.size() + j], M[r][2]) * w[r]
		now[EXTRA[j]] = v * (1.0 - far) if j != 2 else lerpf(v, .7, far)
	o["v"] = lerpf(1.0, .3, far)
	for i in KEY.size():
		var v: Variant = null
		for r in 6:
			if w[r] <= 0.001: continue
			var q: Variant = S[r][M[r][1]][i]; if M[r][2] < 1.0: q = lerp(S[r][M[r][0]][i], q, M[r][2])
			if q is Color: v = (v if v != null else Color(0, 0, 0)) + (q as Color) * w[r]
			else: v = (v if v != null else 0.0) + float(q) * w[r]
		o[KEY[i]] = lerp(lerp(v, ISLE[i] if ISLE[i] is Color else float(ISLE[i]), far), dead(i), c)
	for k: String in COAST:
		var at: Vector3 = Game.main.where(k) if Game.main else Vector3.INF; var d := Vector2(p.x - at.x, p.z - at.z).length(); if d > 64.0: continue
		var s := smoothstep(64.0, 34.0, d) * (1.0 - .45 * c); var q := profile(COAST[k][0], COAST[k][1])
		for n in KEY: o[n] = lerp(o[n], float(q[n]) if not q[n] is Color else q[n], s)
		o["v"] = lerpf(o.v, float(q.get("v", 1.0)), s)
		for n in EXTRA: now[n] = lerpf(now[n], float(COAST[k][2].get(n, 0.0)), s)
	return o
static func profile(i: int, mod := {}) -> Dictionary:
	var o := {}; var s: Array = DEAD if i < 0 else (ISLE if i == 6 else P[i]); for k in KEY.size(): o[KEY[k]] = dead(k) if i < 0 else (s[k] if s[k] is Color else float(s[k]))
	o.merge(mod, true); return o

var dusk := 0.0; var lift := 0.0  # there is less of it, higher up
func out(k: float) -> Dictionary:
	## the sun, gone in
	var c := cur.duplicate(); for q in ["top", "hor", "cloud", "sunc", "amb", "fog"]: c[q] = (c[q] as Color).lerp({"top": Color(.006, .009, .004), "hor": Color(.07, .1, .015), "cloud": Color(.02, .028, .012), "sunc": Color(.5, .62, .16), "amb": Color(.34, .42, .2), "fog": Color(.045, .062, .018)}[q], k * .9)
	c.e = c.e * (1.0 - .75 * k); c.ae = lerpf(c.ae, minf(c.ae, 1.1), k); c.fd = lerpf(c.fd, maxf(c.fd, .012), k); c.cov = lerpf(c.cov, .95, k); return c
func update(p: Vector3, dt: float, snap := false) -> void:
	var w := want(p); var k := 1.0 if snap or cur.is_empty() else 1.0 - exp(-dt * 1.1)
	lift = 1.0 if snap and Game.main.wyrm.on else move_toward(lift, float(Game.main.wyrm.on), dt * .3); haze = lerpf(haze, float(w.get("v", 1.0)), k)  # how much of the air can be seen
	for n in KEY: cur[n] = w[n] if cur.is_empty() or snap else lerp(cur[n], w[n], k)
	flash = maxf(0.0, flash - dt * 2.5); dusk = move_toward(dusk, 1.0 if Field.black > 0 else 0.0, dt * .7); var c := cur if dusk <= 0 else out(dusk); var soak: float = clampf(now.rain * 1.4, 0, 1) if override.is_empty() else 0.0; wet = soak if snap else move_toward(wet, soak, dt * (.06 if soak > wet else .02)); RenderingServer.global_shader_parameter_set("wet", wet); RenderingServer.global_shader_parameter_set("wind", lerpf(1.0, now.gust, .8) if override.is_empty() else 1.0); var wet: bool = Settings.quality >= 2 and Vector2(p.x, p.z).length() < 345.0  # only the lake is worth mirroring
	if env.ssr_enabled != wet: env.ssr_enabled = wet
	sky.set_shader_parameter("top", c.top); sky.set_shader_parameter("horizon", c.hor); sky.set_shader_parameter("cloud", c.cloud); sky.set_shader_parameter("sunc", c.sunc); sky.set_shader_parameter("cover", c.cov); sky.set_shader_parameter("stars", c.st); sky.set_shader_parameter("aurora", c.au); sky.set_shader_parameter("disc", c.di); sky.set_shader_parameter("soul", Fx.HUES[""].lerp(Fx.SOUL, World.I.corrupt(p.x, p.z)))
	sun.light_color = c.sunc; sun.light_energy = c.e * (1.0 + flash * 2.0); sun.rotation = Vector3(-deg_to_rad(c.el), deg_to_rad(c.az), 0); fill.rotation = Vector3(-0.5, sun.rotation.y + PI * 0.85, 0); fill.light_color = c.amb; fill.light_energy = c.ae * 0.42
	env.ambient_light_color = c.amb; env.ambient_light_energy = c.ae * 0.95 + flash; env.fog_light_color = c.fog; env.fog_light_energy = 1.0; env.fog_density = c.fd * (1.0 - .55 * lift); RenderingServer.global_shader_parameter_set("haze", env.fog_density); env.volumetric_fog_density = .012 * haze * (1.0 - .6 * lift); env.volumetric_fog_albedo = (c.fog as Color).lerp(Color(1, 1, 1), 0.35)
