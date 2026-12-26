class_name Hall extends Node
## The place a great one fights in, and what they do to it. Three acts: as you find it, as they make it, and as it ends

const FOUR := ["hale", "elowen", "bram", "ysolde"]
var main: Node; var on := false; var b: Boss = null; var c := Vector3.ZERO; var bits: Array = []; var t := 0.0; var beat := 0.0; var R := 15.0; var mode := ""; var idols: Array = []; var cands: Array = []; var ice: Array = []; var shafts: Array = []; var fires: Array = []; var lamps: Array = []; var lamp_i := 0; var out_t := 0.0; var aired := false; var turn_i := 0; var fives: Array = []; var rn := RandomNumberGenerator.new()

func begin(u: Boss) -> void:
	clear(); on = true; b = u; c = u.home; R = 12.0 if World.I.under >= 0 else 15.0; rn.randomize(); name_()
func name_() -> void: if main.hud.boss == b: main.hud.boss_t.text = "%s%s" % [b.def.get("t", b.def.get("sub", "")), "      %s" % b.act_name() if b.act_name() != "" else ""]
func live() -> bool: return is_instance_valid(b) and b.here()
func at(a: float, r: float) -> Vector3: var q := World.I.push(Vector2(c.x + sin(a) * r, c.z + cos(a) * r), .8); return World.I.at(q.x, q.y)
func keep_(n: Node) -> Node: bits.append(n); return n
func put(prop: String, p: Vector3, yaw := 0.0, s := 1.0) -> MeshInstance3D: var n := Mats.prop(prop); main.add_child(n); n.global_position = p; n.rotation.y = yaw; n.scale = Vector3.ONE * s; keep_(n); return n
func glow(p: Vector3, col: Color, e: float, r: float) -> OmniLight3D: var l := OmniLight3D.new(); l.light_color = col; l.light_energy = e; l.omni_range = r; main.add_child(l); l.global_position = p; keep_(l); return l
func fire(p: Vector3, r := 1.0) -> Node3D:
	var e := Fx.emitter({"n": 26, "loop": true, "pic": "flame", "col": Color(1, .45, .12, .6), "col2": Color(.7, .06, .0), "speed": 1.9, "size": 1.15 * r, "grav": 3.4, "life": .8, "disc": r * .8, "spread": 14.0, "turb": .8}); main.add_child(e); e.global_position = p + Vector3.UP * .2; e.emitting = true; keep_(e); return e
func idol(n: String, prop: String, p: Vector3, share: float, h := 1.6, who := "") -> Idol:
	var u: Idol = Field.spawn("idol", p, Data.HUMAN, b.lv, {"name": n, "body": Data.UNITS[who].m if who != "" else "guard"}); u.stand(prop, b.mhp * share, h); u.temp = true; idols.append(u); return u
func up_() -> Array: return idols.filter(func(u): return is_instance_valid(u) and not u.dead)
func air(mod: Dictionary) -> void:
	## the sky, or what there is instead of one
	aired = true; main.atmos.override = Atmos.profile(-1 if World.I.under >= 0 else World.I.region_at(c.x, c.z), mod)
func clear() -> void:
	for u in idols: if is_instance_valid(u) and not u.gone: u.remove()
	for n in bits: if is_instance_valid(n): n.queue_free()
	for m in fives: if is_instance_valid(m) and not m.gone: m.remove()
	idols = []; bits = []; cands = []; ice = []; shafts = []; fires = []; lamps = []; fives = []; mode = ""; t = 0.0; beat = 0.0; out_t = 0.0; turn_i = 0
	if main.world: main.world.remove("hall"); main.world.open.erase("hall")
	if aired and not main.director.on: main.atmos.override = {}; if main.deep.on: main.deep.air_again()
	aired = false
func let_go() -> void: main.things = main.things.filter(func(q): return not q.has("first"))
func in_reach() -> bool: return live() and b.reel > .4 and not b.seized
func hold_() -> void: if in_reach(): b.seize()
func over() -> void: let_go(); clear(); b = null; on = false

# ------------------------------------------------------------------ the acts
func turn_(u: Boss, n: int) -> void:
	if b != u: begin(u)
	clear(); name_(); if u.act_name() != "" and main.hud.boss == u: main.hud.banner(u.act_name(), "", "", 1.6)
	if n == 2 and main.boss_live != "cassian": Sfx.play_music("late", .8)
	match [u.kind, n]:
		["hale", 1]: mode = "line"; _line()
		["hale", 2]: mode = "man"; _man()
		["elowen", 1]: mode = "vigil"; _vigil()
		["elowen", 2]: mode = "daylight"; _daylight()
		["bram", 1]: mode = "fog"; air({"fd": .042, "v": 2.4, "fog": Color(.17, .23, .22), "e": .35, "st": 0.0, "au": 0.0}); b.move_t = .1
		["bram", 2]: mode = "fire"; _burn()
		["ysolde", 1]: mode = "winter"; _winter_in()
		["ysolde", 2]: mode = "lesson"; _winter_in(); _rings_in()
		["cassian", 1]: mode = "four"; _four()
		["cassian", 2]: mode = "dawn"; _dawn_in()
		["mother", 1]: mode = "dark"; _dark()
		["mother", 2]: mode = "five"; air({"top": Color(.06, .01, .1), "hor": Color(.34, .12, .5), "cloud": Color(.16, .05, .24), "sunc": Color(.7, .5, 1), "e": 1.2, "el": 40.0, "az": 200.0, "amb": Color(.42, .3, .6), "ae": 1.3, "fog": Color(.14, .06, .22), "fd": .006, "v": .6, "cov": .6})
		["nan", 1], ["nan", 2]: mode = "crowd"; beat = 2.0; for k in 5: Sfx.at("roar", at(k * 1.26, R), -14, 1.4)
		["captain", 1], ["captain", 2]: mode = "ship"
func moves(u: Boss) -> Array:
	## what the act has added to what they know
	match u.kind:
		"bram": return ["stalk"] if u.phase == 1 else []
		"ysolde": return [[], ["winter"], ["lesson", "winter"]][u.phase]
		"nan": return ["flurry"] if u.phase == 2 else []
		"sorrel": return ["vials", "cure"] if u.phase == 2 else ["vials"]
		"captain": return [["hook"], ["hook", "broadside"], ["hook", "broadside", "tide"]][u.phase]
		"mother": return ["five"] if u.phase == 2 and up_().is_empty() else []
	return []
func fell(u: Boss) -> void:
	let_go(); if b == u: var q: Dictionary = main.thing(u.global_position, 5.0, "Take hold of them", hold_, in_reach, Color(1, .8, .4)); q["first"] = true
	if mode == "five": _false()
	if u.falls == 1 and Sfx.lines.has(u.kind + "_f"): main.director.voice(u.kind + "_f")
func play(u: Boss, m: String) -> void:
	match m:
		"stalk": await _stalk(u)
		"winter": await _winter(u)
		"lesson": await _lesson(u)
		"flurry": await _flurry(u)
		"hook": await _hook(u)
		"broadside": await _broadside(u)
		"tide": await _tide(u)
		"five": await _five(u)
		"vials": await main.tallow.vials(u)
		"cure": await main.tallow.cure(u)

# ------------------------------------------------------------------ Hale: a line, and then a man
func _line() -> void:
	b.shell = .2; var a0 := rn.randf() * TAU
	for i in 3:
		var p := at(a0 + i * TAU / 3.0, R * .62); Fx.telegraph(p, 1.8, .7); var u := idol("The standard of Dunmere", "hall_standard", p, .034, 1.9); u.body.position.y = 14.0; u.rotation.y = atan2(c.x - p.x, c.z - p.z); u.invuln = .7; var tw := u.body.create_tween(); tw.tween_property(u.body, "position:y", 0.0, .55).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD).set_delay(.12 * i); tw.tween_callback(func(): Fx.dust(p, 1.6, 18); Fx.shake(.3); Sfx.at("slam", p, 0, 1.2)); u.felled.connect(_flag_down)
	_links(); b.call_help(["guard"] if Game.level < 9 else ["guard", "guard"], 6.0); if main.wants_tips("tip_line"): main.hud.hint("While his standards are up, almost nothing hurts him. Knock them down.", 10)
func _links() -> void:
	for u in up_(): var m := Fx.beam(u.global_position + Vector3.UP * 3.6, b.eye(), Fx.HOLY, .05, 0); m.reparent(main); keep_(m); u.set_meta("ray", m)
func _flag_down() -> void:
	for u in idols: if is_instance_valid(u) and u.dead and u.has_meta("ray") and is_instance_valid(u.get_meta("ray")): u.get_meta("ray").queue_free()
	var n := up_().size(); if n > 0: Game.toast.emit("%d left" % n, "quest"); return
	if live(): b.shell = 1.0; Game.toast.emit("There is nobody behind him now", "soul"); answered(); b.fell(true)
func _man() -> void:
	b.def.spd *= 1.22; b.def.as *= 1.18; var w: Node3D = b.puppet.held.get("R", b)
	var e := Fx.emitter({"n": 30, "loop": true, "pic": "flame", "col": Color(1, .6, .2, .7), "col2": Color(1, .15, .02), "speed": .9, "size": .42, "grav": 2.6, "life": .5, "r": .5}); w.add_child(e); e.position = Vector3(0, .9, 0); e.emitting = true; keep_(e)
	for i in 16: var p := at(i * TAU / 16.0, R); fires.append(p); fire(p, 1.5)
	for i in 4: glow(at(i * TAU / 4.0, R - 1.0) + Vector3.UP * 1.6, Color(1, .5, .2), 2.4, 13)
func answered() -> void: Game.flags["answers"] = int(Game.flags.get("answers", 0)) + 1; Game.gain(10 + 4 * Game.level)

# ------------------------------------------------------------------ Elowen: six candles, and then the sun
func _vigil() -> void:
	for i in 6:
		var p := at(i * TAU / 6.0 + .3, R * .68); var n := put("hall_candle", p, i * 1.1); var l := glow(p + Vector3.UP * 2.7, Color(1, .78, .42), 2.2, 9); var f := Fx.emitter({"n": 10, "loop": true, "pic": "flame", "col": Color(1, .75, .3, .8), "col2": Color(1, .3, .05), "speed": .5, "size": .34, "grav": 1.2, "life": .45, "r": .05}); n.add_child(f); f.position.y = 2.36; f.emitting = true
		cands.append({"p": p, "n": n, "l": l, "f": f, "lit": true, "t": 0.0}); Fx.pillar(p, Fx.HOLY, 6, .5, .7)
	beat = 11.0; if main.wants_tips("tip_vigil"): main.hud.hint("Every candle that is lit gives her back a little life. Go up to them, or send your dead: they put them out.", 10)
func _candle(q: Dictionary, on: bool) -> void:
	q.lit = on; q.t = 0.0; q.f.emitting = on; q.l.create_tween().tween_property(q.l, "light_energy", 2.2 if on else 0.0, .3); Sfx.at("holy_small" if on else "whisper", q.p, -4, 1.0 if on else 1.6); if not on: Fx.burst(q.p + Vector3.UP * 2.4, {"n": 8, "pic": "smoke", "col": Color(.4, .4, .45, .5), "speed": .6, "size": .7, "grav": 1.0, "add": false, "life": 1.2})
func _vigil_tick(dt: float) -> void:
	var n := 0; var own := Field.allies()
	for q in cands:
		if not q.lit: continue
		n += 1; var by: bool = main.player.global_position.distance_to(q.p) < 2.0 or own.any(func(u): return u.global_position.distance_squared_to(q.p) < 2.4); q.t = q.t + dt if by else maxf(0.0, q.t - dt); if q.t > .4: _candle(q, false); n -= 1; if n == 0: Game.toast.emit("It is dark, and she has noticed", "soul"); answered(); b.fell(true); beat = 15.0
	if b.reel <= 0 and b.hp < b.mhp * Boss.GATE[0]: b.hp += b.mhp * .0011 * n * dt
	beat -= dt; if beat <= 0 and b.reel <= 0:
		beat = 7.5; var L := cands.filter(func(q): return not q.lit); if L.is_empty(): return
		L.sort_custom(func(x, y): return x.p.distance_to(main.player.global_position) > y.p.distance_to(main.player.global_position)); Fx.beam(b.eye(), L[0].p + Vector3.UP * 2.4, Fx.HOLY, .08, .6); _candle(L[0], true)
func _daylight() -> void:
	air({"v": .5, "top": Color(.28, .4, .62), "hor": Color(1.0, .82, .56), "cloud": Color(1, .86, .68), "sunc": Color(1, .84, .58), "e": 2.4, "el": 38.0, "amb": Color(.66, .6, .52), "ae": 1.0, "fog": Color(.7, .6, .44), "fd": .004, "st": 0.0, "au": 0.0})
	for i in 3:
		var h := Fx.beam(c, c + Vector3.UP * 16.0, Color(1, .8, .46), 2.7, 0); h.reparent(main); keep_(h); (h.material_override as ShaderMaterial).set_shader_parameter("up", 1.0); h.set_instance_shader_parameter("a", .2); var l := SpotLight3D.new(); l.light_color = Color(1, .84, .55); l.light_energy = 14.0; l.spot_range = 22.0; l.spot_angle = 11.5; l.spot_attenuation = .4; main.add_child(l); keep_(l); l.rotation.x = -PI / 2
		shafts.append({"n": h, "l": l, "p": at(i * TAU / 3.0, R * .7), "a": i * TAU / 3.0, "t": 0.0, "r": 0.0})
	if main.wants_tips("tip_day"): main.hud.hint("She has let the day in. It comes down in three places, and one of them is looking for you.", 9)
func _daylight_tick(dt: float) -> void:
	for i in 3:
		var q: Dictionary = shafts[i]; var to: Vector3 = main.player.global_position
		if i > 0: q.a += dt * (.42 if i == 1 else -.3); to = c + Vector3(sin(q.a), 0, cos(q.a)) * R * (.55 + .3 * sin(t * .3 + i * 2.0))
		var v: Vector3 = to - q.p; v.y = 0; q.p = World.I.ground(q.p + v.limit_length(1.0) * dt * (2.5 if i == 0 else 4.0)); Fx.aim_beam(q.n, q.p + Vector3.DOWN * .3, q.p + Vector3.UP * 16.0); (q.l as Node3D).global_position = q.p + Vector3.UP * 17.0; q.r -= dt; if q.r <= 0: q.r = .8; Fx.ring(q.p, 3.5, Fx.HOLY, .8, 0)
		q.t -= dt; if q.t <= 0 and t > 1.2: q.t = .4; for u in Field.within(q.p, Data.HUMAN, 3.0): u.take(b.dmg * (.34 if u is Player else .22), b, {"nb": true, "dot": true})

# ------------------------------------------------------------------ Bram: he was here before you were
func _stalk(u: Boss) -> void:
	var p: Player = main.player; Fx.dust(u.global_position, 2.2, 30); Sfx.at("howl", u.global_position, 0, .8); _gone(u, true); if main.wants_tips("tip_fog"): main.hud.hint("He has gone. Watch for his eyes, and shoot at them before he comes.", 9)
	for k in 3:
		await u.wait(randf_range(.7, 1.2)); if not is_instance_valid(u) or not u.here(): return
		var a := randf() * TAU; var q := World.I.push(Vector2(p.global_position.x + sin(a) * 10.5, p.global_position.z + cos(a) * 10.5), 1.0); var g := World.I.at(q.x, q.y); var e := _eyes(g); Sfx.at("growl", g, 5, .8); Sfx.at("bone_up", g, -8, 1.6); var w := 0.0
		while w < 1.35 and is_instance_valid(e) and not e.dead: await u.wait(.05); w += .05; if not is_instance_valid(u) or not u.here(): return
		if not is_instance_valid(e) or e.dead: _gone(u, false, g); Game.toast.emit("You saw him first", "soul"); answered(); u.fell(true); return
		e.remove(); var d := p.global_position - g; d.y = 0; var L := d.length() + 4.0; d = d.normalized()
		for i in int(L / 2.4): Fx.telegraph(g + d * (i + .5) * 2.4, 1.6, .5)
		await u.wait(.5); if not is_instance_valid(u) or not u.here(): return
		_gone(u, false, g); u.turn(g + d, 1.0); u.puppet.play("run", 2.4, .05); Sfx.at("dash", g, 2); u.dash(g + d * L, .42); var hits := []; w = 0.0
		while w < .44:
			for v in Field.within(u.global_position, u.team, 1.9): if not v in hits: hits.append(v); v.take(u.dmg * 1.5, u, {"knock": 9.0})
			await u.wait(.05); w += .05; if not is_instance_valid(u) or not u.alive(): return
		u.puppet.play("slash2", 1.2, .08, true); await u.wait(.75); if not is_instance_valid(u) or not u.alive(): return
		if k < 2: Fx.dust(u.global_position, 2.0, 24); _gone(u, true)
func _eyes(g: Vector3) -> Idol:
	var e := idol("A pair of eyes", "", g, .008, 1.3); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(1, .62, .2) * 3.0; var s := SphereMesh.new(); s.radius = .055; s.height = .11; var f: Vector3 = (main.player.global_position - g); f.y = 0; f = f.normalized(); var side := Vector3(f.z, 0, -f.x)
	for k in [-1, 1]: var n := MeshInstance3D.new(); n.mesh = s; n.material_override = m; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; e.add_child(n); n.position = Vector3(0, 1.65, 0) + side * .1 * k + f * .2
	var l := OmniLight3D.new(); l.light_color = Color(1, .55, .2); l.light_energy = 1.6; l.omni_range = 5; e.add_child(l); l.position.y = 1.7; return e
func _gone(u: Boss, off: bool, g := Vector3.ZERO) -> void:
	## not here, or here again
	u.puppet.visible = not off; u.invuln = 99.0 if off else 0.0
	if off: u.global_position += Vector3(0, -90, 0)
	else: u.global_position = g if g != Vector3.ZERO else World.I.ground(u.global_position)
func _burn() -> void:
	air({"v": .7, "top": Color(.1, .03, .03), "hor": Color(1.0, .4, .12), "cloud": Color(.5, .16, .08), "sunc": Color(1, .5, .2), "e": 1.3, "el": 16.0, "amb": Color(.6, .36, .26), "ae": 1.0, "fog": Color(.4, .19, .1), "fd": .005, "st": 0.0, "au": 0.0}); R += 2.0
	for i in 22: fires.append(at(i * TAU / 22.0, R)); fire(fires[-1], 1.35)
	for i in 5: glow(at(i * TAU / 5.0, R) + Vector3.UP * 2.0, Color(1, .45, .15), 3.0, 15)
	if main.wants_tips("tip_burn"): main.hud.hint("He has set fire to his own wood. It is coming in.", 8)
func _burn_tick(dt: float) -> void:
	R = maxf(8.5, R - dt * .17); var i := 0
	for n in bits: if is_instance_valid(n) and n is GPUParticles3D and i < 22: var g := World.I.ground(c + Vector3(sin(i * TAU / 22.0), 0, cos(i * TAU / 22.0)) * R); fires[i] = g; n.global_position = g + Vector3.UP * .2; i += 1
	_singe(dt, true)
func _singe(dt: float, outside: bool) -> void:
	## nobody walks through it for nothing
	beat -= dt; if beat > 0: return
	beat = .4; for u in Field.foes_of(Data.HUMAN): var d := Vector2(u.global_position.x - c.x, u.global_position.z - c.z).length(); if d > R - .7 and (outside and d < R + 14.0 or d < R + .9): u.take(b.dmg * .3, b, {"nb": true, "dot": true}); if randf() < .5: Fx.flare(u.global_position + Vector3.UP, Color(1, .5, .2))

# ------------------------------------------------------------------ Ysolde: the winter, and a lesson
func _winter_in() -> void:
	air({"v": 1.2, "top": Color(.16, .22, .34), "hor": Color(.5, .62, .78), "cloud": Color(.42, .5, .62), "sunc": Color(.7, .85, 1), "e": .8, "amb": Color(.44, .56, .74), "ae": 1.0, "fog": Color(.36, .46, .6), "fd": .016, "st": 0.0, "au": .4})
	var e := Fx.emitter({"n": 160, "loop": true, "col": Color(.85, .94, 1, .8), "speed": 7.0, "size": .1, "grav": -2.0, "life": 2.4, "disc": R + 3.0, "dir": Vector3(1, -.25, .3), "spread": 12.0, "turb": .4}); main.add_child(e); keep_(e); e.global_position = c + Vector3(-4, 4.0, 0); e.emitting = true; _ice(5)
func _ice(n: int) -> void:
	var a0 := rn.randf() * TAU
	for i in n:
		var p := at(a0 + i * TAU / n + rn.randf_range(-.2, .2), R * rn.randf_range(.4, .56)); if ice.any(func(q): return (q.p as Vector3).distance_to(p) < 3.5): continue
		var m := put("hall_ice", p, rn.randf() * TAU, rn.randf_range(.9, 1.15)); m.position.y -= 4.0; m.create_tween().tween_property(m, "position:y", p.y, .6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK); main.world.add_circle(p.x, p.z, 1.0, p.y + 4.0, "hall"); ice.append({"p": p, "n": m}); Fx.dust(p, 1.5, 12); Sfx.at("ice", p, -4, .8); for u in Field.within(p, Data.HUMAN, 1.1): u.take(b.dmg * .4, b, {"knock": 8.0})
func sheltered(p: Vector3) -> bool:
	var v := Vector2(p.x - c.x, p.z - c.z); var L := v.length()
	for q in ice: var w := Vector2(q.p.x - c.x, q.p.z - c.z); var al := w.dot(v / maxf(L, .01)); if al > 0 and al < L and (w - v / maxf(L, .01) * al).length() < 1.35: return true
	return false
func _shatter(q: Dictionary) -> void:
	ice.erase(q); if is_instance_valid(q.n): q.n.queue_free()
	Fx.burst(q.p + Vector3.UP * 1.5, {"n": 40, "col": Color(.7, .9, 1), "speed": 7.0, "size": .22, "grav": -11.0, "add": false, "chunk": true, "life": 1.0, "r": .8}); Sfx.at("ice", q.p, 2, .7); main.world.remove("hall"); main.world.open.erase("hall"); for o in ice: main.world.add_circle(o.p.x, o.p.z, 1.0, o.p.y + 4.0, "hall")
func _winter(u: Boss) -> void:
	## all of it at once. Stand behind something
	if ice.size() < 3: _ice(5)
	Fx.soul(u.eye(), 24, Fx.ARC); u.global_position = World.I.ground(c); Fx.soul(u.eye(), 24, Fx.ARC); Sfx.at("blink", c); u.act("channel", .8); Sfx.at("beam", c, 2, .6); var T := 4.0; Fx.telegraph(c, R + 3.0, T, Color(.12, .24, .5)); if main.wants_tips("tip_winter"): main.hud.hint("Get behind the ice, where the ground is lit. Or stop her.", 9)
	for q in ice: var d: Vector3 = q.p - c; d.y = 0; Fx.telegraph(World.I.ground(q.p + d.normalized() * 2.6), 1.9, T, Fx.SOUL)
	var w := 0.0
	while w < T: await u.wait(.2); w += .2; if not is_instance_valid(u) or not u.alive(): return
	Fx.shake(.7); Fx.dome(c, R + 3.0, Fx.ARC, .6); Fx.ring(c, R + 3.0, Fx.ARC, .7); Sfx.at("ice", c, 6, .5); Sfx.at("explode", c, 0, .7)
	for v in Field.within(c, u.team, R + 3.0):
		if sheltered(v.global_position): continue
		v.take(u.dmg * (2.5 if v is Player else 1.0), u, {"nb": true}); if v is Unit: v.root_t = maxf(v.root_t, 2.5); v.curse = maxf(v.curse, 3.0)
		elif not v.dead: v.lock_t = maxf(v.lock_t, .9)
	if sheltered(main.player.global_position): answered()
	for q in ice.duplicate(): if randf() < .5: _shatter(q)
	await u.wait(.6)
func _rings_in() -> void: Fx.sigil(c, R, 1.0, 2.0, Fx.ARC)
func _lesson(u: Boss) -> void:
	## three circles, one inside the other, and she only ever forgets one of them
	Fx.soul(u.eye(), 24, Fx.ARC); u.global_position = World.I.ground(c); Sfx.at("blink", c); u.act("raise", .5); var w := R / 3.0; var safe := rn.randi() % 3; if main.wants_tips("tip_lesson"): main.hud.hint("Three circles. She leaves one of them alone, each time.", 8)
	for k in 4:
		var T := 1.5 - k * .12
		for i in 3: if i != safe: var m := Fx.ring(c, w * (i + 1), Color(.2, .34, .72), T, 1); m.set_instance_shader_parameter("inner", float(i) / (i + 1))
		Fx.ring(c, w * (safe + 1), Fx.SOUL, T, 1).set_instance_shader_parameter("inner", maxf((safe + .82) / (safe + 1.0), .0)); await u.wait(T); if not is_instance_valid(u) or not u.alive(): return
		for v in Field.within(c, u.team, R): var i := int(Vector2(v.global_position.x - c.x, v.global_position.z - c.z).length() / w); if i != safe and i < 3: v.take(u.dmg * (1.25 if v is Player else .7), u, {"nb": true})
		Fx.shake(.25); Sfx.at("ice", c, 3, .8 + k * .1); for i in 10: var a := i * TAU / 10.0; var r := w * (((safe + 1 + i % 2) % 3) + .5); Fx.burst(World.I.ground(c + Vector3(sin(a), 0, cos(a)) * r), {"n": 7, "col": Fx.ARC, "speed": 6.0, "size": .24, "grav": -5.0, "life": .5})
		safe = (safe + 1 + rn.randi() % 2) % 3

# ------------------------------------------------------------------ Cassian: everybody you have already killed, and the morning
func _four() -> void:
	b.shell = .3; beat = 3.0
	for i in 4:
		var k: String = FOUR[i]; var p := at(i * TAU / 4.0 + PI / 4, R * .7); var u := idol(Data.UNITS[k].n, "", p, .024, 1.6, k); u.puppet.visible = true; u.puppet.hold(Data.UNITS[k].w, "R"); u.puppet.param("rim", Color(1, .8, .4, 1)); u.puppet.param("livery", Color(1.6, 1.3, .7)); u.puppet.param("dissolve", .22); u.puppet.play({"elowen": "pray", "ysolde": "idle_staff"}.get(k, "idle_heavy"), .8, .1); u.foil = "d_" + k; u.set_meta("k", k); Fx.pillar(p, Fx.HOLY, 14, 1.0, 1.4); glow(p + Vector3.UP * 2, Fx.HOLY, 1.8, 8); u.felled.connect(_one_down.bind(k))
	_links(); if main.wants_tips("tip_four"): main.hud.hint("The four you have already killed, or the light of them. While they stand, he does not fall. If you have brought one of them with you, that one will know what to do.", 13)
func _one_down(k: String) -> void:
	for u in idols: if is_instance_valid(u) and u.dead and u.has_meta("ray") and is_instance_valid(u.get_meta("ray")): u.get_meta("ray").queue_free()
	if Field.allies().any(func(u): return u.kind == "d_" + k): Game.toast.emit("%s puts it out" % Data.UNITS["d_" + k].n, "soul")
	if up_().is_empty() and live(): b.shell = 1.0; Game.toast.emit("He is the only one left", "soul"); answered(); b.fell(true)
func _four_tick(dt: float) -> void:
	for u in up_(): for v in Field.allies(): if v.kind == u.foil and v.target != u: v.target = u
	beat -= dt; if beat > 0 or b.reel > 0: return
	beat = 4.6; var L := up_(); if L.is_empty(): return
	turn_i += 1; var u: Idol = L[turn_i % L.size()]; var p: Vector3 = main.player.global_position; var g := u.global_position; u.rotation.y = atan2(p.x - g.x, p.z - g.z); var d := p - g; d.y = 0; d = d.normalized(); u.puppet.play({"hale": "heavy", "elowen": "raise", "bram": "slash3", "ysolde": "cast"}[u.get_meta("k")], 1.0, .1, true)
	match u.get_meta("k"):
		"hale": for i in 6: b.aoe(World.I.ground(g + d * (2.5 + i * 2.8)), 1.9, .8 + i * .07, .7, Fx.HOLY, {"knock": 4.0})
		"elowen": for i in 3: b.light(p + (Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)) if i > 0 else Vector3.ZERO))
		"bram": for a in [-.3, -.1, .1, .3]: Proj.fire("lance", Data.HUMAN, g + Vector3.UP * 1.5, g + Vector3.UP * 1.3 + d.rotated(Vector3.UP, a) * 10, 15, b.dmg * .6, b, {"pierce": 1})
		"ysolde": for i in 4: b.star(p + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)))
func _dawn_in() -> void:
	air({"v": .5, "top": Color(.2, .3, .56), "hor": Color(1.0, .66, .34), "cloud": Color(1.0, .7, .5), "sunc": Color(1.0, .74, .42), "e": 2.6, "el": 12.0, "amb": Color(.6, .52, .56), "ae": 1.0, "fog": Color(.8, .56, .4), "fd": .003, "cov": .35, "st": .2, "au": 0.0}); b.def.spd *= 1.12; b.def.as *= 1.1; Sfx.ui("choir_hit", 0)

# ------------------------------------------------------------------ the Mother: the dark, and all of her
func _dark() -> void:
	air({"v": .4, "top": Color(.002, .002, .004), "hor": Color(.004, .003, .008), "cloud": Color(.004, .003, .006), "sunc": Color(0, 0, 0), "e": 0.0, "amb": Color(.2, .14, .3), "ae": .3, "fog": Color(.004, .003, .008), "fd": .03, "cov": 1.0, "st": 0.0, "au": 0.0}); beat = 0.0; lamp_i = 0
	for i in 5: var p := at(i * TAU / 5.0, R * .6); var n := put("soul_brazier", p, i * 1.3); n.visible = false; var l := glow(p + Vector3.UP * 1.8, Fx.SOUL, 0.0, 8.5); lamps.append({"p": p, "n": n, "l": l, "on": false})
	_lamp(0, true); if main.wants_tips("tip_dark"): main.hud.hint("Stay by whichever fire is lit. She has a great many hands, and they do not like it.", 10)
func _lamp(i: int, on: bool) -> void:
	var q: Dictionary = lamps[i % lamps.size()]; q.on = on; q.n.visible = on; if not on: Fx.dust(q.p, 1.0, 14)
	q.l.create_tween().tween_property(q.l, "light_energy", 5.0 if on else 0.0, .5); if on: Fx.pillar(q.p, Fx.SOUL, 9, .6, 1.2); Sfx.at("fire", q.p, 2)
func _dark_tick(dt: float) -> void:
	beat += dt; if beat > 7.5 and not lamps[(lamp_i + 2) % 5].on: _lamp(lamp_i + 2, true)
	if beat > 10.0: beat = 0.0; _lamp(lamp_i, false); lamp_i = (lamp_i + 2) % 5
	var p: Vector3 = main.player.global_position; var near := lamps.any(func(q): return q.on and (q.p as Vector3).distance_to(p) < 6.2); out_t = 0.0 if near else out_t + dt
	if out_t > 1.1 and b.reel <= 0 and not main.player.dead: out_t = .5; Player.spikes(World.I.ground(p), main); main.player.take(b.dmg * .3, b, {"nb": true, "dot": true}); Sfx.at("bone_up", p, -6, .8)
func _five(u: Boss) -> void:
	## five of her. Your dead have only ever had one mother
	Fx.soul(u.eye(), 40, Fx.VOID); Sfx.at("banshee", c, 3); u.act("wraith_cast", .4); var a0 := rn.randf() * TAU; var me := rn.randi() % 5
	for i in 5:
		var p := at(a0 + i * TAU / 5.0, R * .58)
		if i == me: u.global_position = p; u.turn(main.player.global_position, 1.0); continue
		var m := idol("The Pale Mother", "", p, .006, 1.75, "mother"); idols.erase(m); fives.append(m); m.puppet.visible = true; m.puppet.scale = u.puppet.scale; m.puppet.param("soul", Color(.72, .45, 1)); m.puppet.param("dissolve", .2); m.puppet.play("wraith_cast", .4, .1); m.turn(main.player.global_position, 1.0); m.felled.connect(_wrong.bind(p)); Fx.soul(p + Vector3.UP * 2, 20, Fx.VOID)
	if main.wants_tips("tip_five"): main.hud.hint("Four of these are not her. Look at your dead: they are all looking at the one who is.", 11)
	var h := u.hp; var w := 0.0
	while w < 8.0:
		await u.wait(.05); w += .05; if not is_instance_valid(u) or not u.alive(): return
		for v in Field.allies(): v.busy = .3; v.hit_t = -1; v.turn(u.global_position, .12)
		if u.hp < h - u.mhp * .008: Game.toast.emit("That one", "soul"); answered(); u.fell(true); return
	_false(); for i in 3: u.aoe(u.global_position, 6.0 + i * 5.0, .7 + i * .3, 1.4, Fx.VOID, {"knock": 9.0})
	Sfx.at("banshee", u.global_position, 5); await u.wait(1.5)
func _wrong(p: Vector3) -> void:
	if live() and b.reel <= 0: b.aoe(World.I.ground(main.player.global_position), 3.2, .7, 1.5, Fx.VOID); Fx.apparition(p + Vector3.UP * 2, b.rotation.y, 3.0, Fx.VOID)
func _false() -> void:
	for m in fives: if is_instance_valid(m) and not m.dead: Fx.soul(m.global_position + Vector3.UP * 2, 14, Fx.VOID); m.remove()
	fives = []

# ------------------------------------------------------------------ Nan: her friends are here
func _crowd_tick(dt: float) -> void:
	beat -= dt; if beat > 0 or b.reel > 0: return
	beat = randf_range(4.2, 6.0) - b.phase; var p: Vector3 = main.player.global_position; var a := randf() * TAU; var from := World.I.ground(c + Vector3(sin(a), 0, cos(a)) * 11.5); var d := p - from; d.y = 0; d = d.normalized(); var n := put("barrel", from + Vector3.UP * .4, atan2(d.x, d.z)); n.rotation.z = PI / 2; Sfx.at("roar", from, -10, 1.5)
	for i in 9: Fx.telegraph(World.I.ground(from + d * (1.5 + i * 2.4)), 1.1, .75)
	await b.wait(.75); if not live() or not is_instance_valid(n): return
	var w := 0.0; var hits := []; Sfx.at("crumble", from, -6, 1.5)
	while w < 2.0 and is_instance_valid(n) and live():
		w += .05; var q := World.I.ground(from + d * w * 11.5); n.global_position = q + Vector3.UP * .42; n.rotation.x += .9
		for u in Field.within(q, Data.HUMAN, .9): if not u in hits: hits.append(u); u.take(b.dmg * 1.1, b, {"knock": 8.0})
		await b.wait(.05)
	if is_instance_valid(n): Fx.dust(n.global_position, 1.0, 14); Sfx.at("crumble", n.global_position, -3); n.queue_free()
func _flurry(u: Boss) -> void:
	## she was somebody's grandmother, and they were all very well behaved
	for k in 4:
		var f: Vector3 = main.player.global_position - u.global_position; f.y = 0; var L := f.length(); f = f.normalized(); u.turn(u.global_position + f, 1.0); u.act(["slash1", "slash3", "slash1", "heavy"][k], 1.5 if k < 3 else 1.1); if L > 3.0: u.dash(u.global_position + f * minf(L - 2.0, 5.0), .22)
		await u.wait(.12); if not is_instance_valid(u) or not u.alive(): return
		await u.aoe(u.global_position + f * 1.8, 2.7 if k < 3 else 4.2, .4 if k < 3 else .7, .8 if k < 3 else 1.6, Boss.WARM, {"knock": 3.0 if k < 3 else 10.0}); if not is_instance_valid(u) or not u.alive(): return
		Sfx.at("swing", u.global_position, 2)
	Fx.shake(.4); Sfx.at("slam", u.global_position, 0)

# ------------------------------------------------------------------ Captain Voss: the ship is hers too
func sea() -> Vector3: var o := Vector3(c.x, 0, c.z); return o.normalized() if o.length() > 5.0 else Vector3.BACK
func _hook(u: Boss) -> void:
	var g := u.global_position; var f: Vector3 = (u.target.global_position if u.ok(u.target) else main.player.global_position) - g; f.y = 0; f = f.normalized(); u.act("thrust", .7); for i in 6: Fx.telegraph(World.I.ground(g + f * (2.0 + i * 2.5)), 1.1, .7)
	await u.wait(.7); if not is_instance_valid(u) or not u.alive(): return
	Sfx.at("hit_metal", g, 3, 1.2); var got: Node3D = null; var bd := 16.0
	for v in Field.foes_of(u.team): var w: Vector3 = v.global_position - g; w.y = 0; var al := w.dot(f); if al > .5 and al < bd and (w - f * al).length() < 1.1: bd = al; got = v
	Fx.beam(u.eye(), g + f * bd + Vector3.UP * 1.1, Color(.75, .72, .62), .06, .5); if got == null: await u.wait(.5); return
	got.take(u.dmg * .8, u, {"knock": -9.0 if got is Player else 1.0}); if got is Unit: got.global_position = World.I.ground(g + f * 2.2)
	elif not main.player.dead and main.player.invuln <= 0: main.player.dash_v = -f * 20.0; main.player.dash_t = clampf((bd - 2.4) / 20.0, 0.0, .6)
	await u.wait(.25); if not is_instance_valid(u) or not u.alive(): return
	u.act("slash1", 1.2); await u.aoe(g, 4.2, .6, 1.3, Boss.WARM, {"knock": 8.0})
func _broadside(u: Boss) -> void:
	u.act("command" if u.puppet.anim.has_animation("command") else "roar", 1.0); Sfx.at("horn", u.global_position, 3, .8); var o := sea(); var s := Vector3(o.z, 0, -o.x); var p: Vector3 = main.player.global_position; for k in 3: Sfx.at("explode", World.I.ground(c - o * 24.0), -2 - k, 1.3)
	for k in [0, -1, 1]:
		for i in 7: u.aoe(World.I.ground(p + s * k * 4.6 + o * (-9.0 + i * 3.1)), 1.9, .95 + i * .06, 1.2, Boss.WARM, {"knock": 6.0}); _shot(p + s * k * 4.6 + o * (-9.0 + i * 3.1), o, .95 + i * .06)
		await u.wait(.32); if not is_instance_valid(u) or not u.alive(): return
	await u.wait(1.0)
func _shot(q: Vector3, o: Vector3, w: float) -> void:
	await b.wait(w - .22); if not live(): return
	Fx.beam(q - o * 14.0 + Vector3.UP * 11.0, q, Color(1, .7, .4), .1, .25); await b.wait(.22); if live(): Fx.dust(World.I.ground(q), 1.3, 10); Sfx.at("explode", q, -9, 1.2)
func _tide(u: Boss) -> void:
	## the lake comes up to see what all this is about
	u.act("raise", .6); var o := sea(); var s := Vector3(o.z, 0, -o.x); var n := 13; var g1 := rn.randi_range(1, 5); var g2 := rn.randi_range(7, 11); var from := c - o * 15.0; Sfx.at("storm", from, 3)
	for i in n: Fx.telegraph(World.I.ground(from + s * (i - 6) * 2.3 + o * 5.0), 1.1, 1.3, Fx.SOUL if i in [g1, g1 + 1, g2, g2 + 1] else Color(.4, .7, 1))
	await u.wait(1.3); var w := 0.0; var hits := []
	while w < 2.7 and is_instance_valid(u) and u.alive():
		w += .05
		for i in n:
			if i in [g1, g1 + 1, g2, g2 + 1]: continue
			var q := World.I.ground(from + s * (i - 6) * 2.3 + o * w * 11.0); if int(w * 20) % 3 == i % 3: Fx.burst(q + Vector3.UP * .4, {"n": 7, "pic": "smoke", "col": Color(.72, .86, .95, .6), "speed": 4.5, "size": 1.3, "grav": -6.0, "add": false, "life": .55, "dir": Vector3.UP, "spread": 30.0})
			for v in Field.within(q, u.team, .9): if not v in hits: hits.append(v); v.take(u.dmg * 1.5, u, {"knock": 9.0})
		await u.wait(.05)

# ------------------------------------------------------------------ each frame
func update(dt: float) -> void:
	if not on: return
	if not live() or b.gone: over(); return
	if main.director.on: return
	t += dt
	match mode:
		"line", "four":
			for u in up_(): if u.has_meta("ray") and is_instance_valid(u.get_meta("ray")): Fx.aim_beam(u.get_meta("ray"), u.global_position + Vector3.UP * (3.6 if mode == "line" else 1.6), b.eye())
			if mode == "four": _four_tick(dt)
		"man": _singe(dt, false)
		"vigil": _vigil_tick(dt)
		"daylight": _daylight_tick(dt)
		"fire": _burn_tick(dt)
		"dark": _dark_tick(dt)
		"crowd": _crowd_tick(dt)
