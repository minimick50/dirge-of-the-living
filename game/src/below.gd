class_name Below extends Node
## Low Weir, from the other side of the water. They have not noticed. They had something else on their minds

const LOST := [[-27.0, 24.0, "bw1", "woman2"], [26.5, 13.0, "bw2", "peasant3"], [-25.0, -21.0, "bw3", "woman3"], [27.0, -27.0, "bw4", "peasant"]]
const FOLK := [["peasant2", 5.2, 21.0, -1.9, "talk1", "bv1", "The baker"], ["woman", -7.6, 12.0, 1.2, "cheer", "bv2", "Somebody with washing"], ["peasant", 4.4, 4.0, -PI / 2, "kneel_idle", "bv3", "An old man"], ["peasant3", 2.4, 4.0, PI / 2, "kneel_idle", "bv3", "An old man"], ["priest", 2.4, -20.6, 0.0, "pray", "bv4", "The priest"], ["woman2", -10.0, -4.0, .6, "talk2", "", ""], ["woman3", -8.6, -3.0, -2.2, "talk1", "", ""], ["guard_d", 9.6, -9.0, 2.6, "idle", "", ""]]
var main: Node; var on := false; var over := false; var lost: Array = []; var folk: Array = []; var fish: Array = []; var t := 0.0; var busy := false; var sexton: Puppet; var met := false

func at(x: float, y: float, z: float) -> Vector3: return Vector3(Deep.X0 + x, Deep.Y + y, z)
func found() -> int: return lost.filter(func(l): return l.in).size()
func place() -> void:
	var p: Vector3 = main.shore.spot("weir", -2, 13); main.thing(p, 3.4, func(): return "Walk in" if not Game.has("bl_done") else "Walk in   (they are all asleep)" if int(Game.flags.bl_done) == 1 else "Walk in   (there is nobody left down there)", func(): main.deep.enter("lakebed"), func(): return main.shore.done("weir"), Color(.5, .8, 1))
func air() -> void: main.atmos.override = Atmos.profile(-1, {"v": .7, "top": Color(.02, .08, .1), "hor": Color(.05, .17, .19), "cloud": Color(.05, .16, .18), "sunc": Color(.5, .9, .85), "e": 0.0, "amb": Color(.42, .74, .72), "ae": 3.1, "fog": Color(.07, .25, .27), "fd": .03, "cov": 0.0, "st": 0.0, "au": 0.0, "di": 0.0})
func _put(k: String, x: float, z: float, yaw := 0.0, s := 1.0, dy := 0.0, r := 0.0, tilt := Vector3.ZERO) -> MeshInstance3D:
	var n := Mats.prop(k); main.deep.add_child(n); n.global_transform = Transform3D(Basis.from_euler(Vector3(tilt.x, yaw, tilt.z)).scaled(Vector3.ONE * s), at(x, dy, z)); if r > 0: main.world.add_circle(Deep.X0 + x, z, r, Deep.Y + 6, "deep")
	return n
func _body(k: String, x: float, z: float, yaw: float, clip: String) -> Puppet:
	var a := Puppet.new(); main.deep.add_child(a); a.setup(k); a.global_position = at(x, 0, z); a.rotation.y = yaw; a.play(clip, randf_range(.4, .55), 0); a.anim.advance(randf() * 2.0); a.param("undeath", .8); a.param("dye", Color(.55, .78, .82)); a.param("rim", Color(.3, .8, .85, .35)); return a
func _many(k: String, L: Array) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = Mats.prop_mesh(k); mm.instance_count = L.size(); for i in L.size(): mm.set_instance_transform(i, L[i])
	var m := MultiMeshInstance3D.new(); m.multimesh = mm; m.lod_bias = Mats.bias(k); main.deep.add_child(m); m.global_position = at(0, 0, 0); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if k in ["sandbed", "kelp"] else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
func _water(y: float, size: float, amount: float, sharp: float, tile: float) -> void:
	var q := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(size, size); q.mesh = pm; var m := ShaderMaterial.new(); m.shader = load("res://shaders/above.gdshader"); m.set_shader_parameter("noise_t", Mats.tex("noise")); m.set_shader_parameter("amount", amount); m.set_shader_parameter("sharp", sharp); m.set_shader_parameter("size", tile); q.material_override = m; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; main.deep.add_child(q); q.global_position = at(0, y, 0)

# ------------------------------------------------------------------ the street
func build() -> void:
	var D: Deep = main.deep; var W: World = main.world; on = true; over = Game.has("bl_done"); busy = false; lost = []; folk = []; fish = []; t = 0.0; D.goal = "lakebed"; D.rooms[0]["mid"] = at(0, 0, 0); D.start_at = at(0, 0, 33); var rn := RandomNumberGenerator.new(); rn.seed = 40
	for s in [[-32, 0, 1.0, 40], [32, 0, 1.0, 40]]: W.add_box(Deep.X0 + s[0], s[1], s[2], s[3], 0, Deep.Y + 12, "deep")
	for z in [-38, 38]: W.add_box(Deep.X0, z, 34, 1.0, 0, Deep.Y + 12, "deep")
	var S := []; for i in range(-7, 8): for j in range(-8, 9): S.append(Transform3D(Basis(Vector3.UP, (rn.randi() % 4) * PI / 2), Vector3(i * 6.0, 0, j * 6.0)))
	_many("sandbed", S); _water(15.5, 150, .8, 2.4, .03); _water(.09, 100, .2, 3.6, .09)
	for q in [["house_a", -17.5, 20, PI / 2, .03], ["house_b", 17, 22, -PI / 2, -.03], ["house_c", -17, 3, PI / 2, -.05], ["house_a", 17.5, 4.5, -PI / 2, .04], ["house_b", -18, -13, PI / 2, .03], ["house_c", 17, -11, -PI / 2, -.02]]: _put(q[0], q[1], q[2], q[3], 1.0, -.25, 0.0, Vector3(q[4], 0, -q[4] * .7)); W.add_box(Deep.X0 + q[1], q[2], 5.4, 4.6, 0, Deep.Y + 7, "deep")
	_put("chapel", 0, -30, 0.0, .92, -.1, 0.0, Vector3(0, 0, .02)); W.add_box(Deep.X0, -30, 4.3, 7.4, 0, Deep.Y + 9, "deep"); _put("well", 0, 9, .3, 1.0, 0, 1.3); _put("stall", 7.2, 21, -PI / 2, 1.0, 0, 1.4); _put("cart", -6.0, 27, .9, 1.0, 0, 1.5); _put("washing", -9.6, 12, .1, 1.0); _put("bell_frame", 7.5, -21, .4, .8, 0, 1.6)
	for q in [[-4.2, 29], [4.2, 15], [-4.2, 0], [4.2, -12]]: _put("lamp_post", q[0], q[1], 0.0 if q[0] < 0 else PI, 1.0, 0, .3); D.glow(at(q[0] + (.6 if q[0] < 0 else -.6), 2.3, q[1]), Color(.55, 1, .8), 1.5, 10)
	for i in 9: _put("grave%d" % (i % 4), (-13.0 + (i % 3) * 2.4) if i < 6 else 11.0 + (i % 3) * 2.4, -26.0 - (i / 3) * 2.8, rn.randf_range(-.3, .3), 1.0, -.05, .5)
	for i in 6: _put("fence", [-11.0, -11.0, 11.0, 11.0, -22.0, 22.0][i], [-3.0, 9.0, 13.0, -3.0, -5.0, -20.0][i], [0.0, .2, .1, -.1, 1.4, 1.5][i], 1.0, -.1)
	_put("crate", 3.4, 4.0, .3, 1.0, 0, .5); _put("barrel", 8.6, 17.6, 0, 1, 0, .4); _put("rowboat", 12.0, 30.0, .8, 1.0, .1, 1.4, Vector3(0, 0, .5)); _put("rowboat", 4.0, 12.0, 1.1, 1.3, 15.2, 0.0, Vector3(PI, 0, 0)); _put("jetty", -7.0, 44.0, 0.0, 1.0, 15.0)
	var K := []
	for i in 560:
		var x := rn.randf_range(-31, 31); var z := rn.randf_range(-37, 37); if absf(x) < 6.5 and z > -22 or i > 260 and absf(x) < 21 or W.push(Vector2(Deep.X0 + x, z), .5).distance_to(Vector2(Deep.X0 + x, z)) > .01 or LOST.any(func(l): return Vector2(l[0] - x, l[1] - z).length() < 2.0): continue
		K.append(Transform3D(Basis(Vector3.UP, rn.randf() * TAU).scaled(Vector3.ONE * rn.randf_range(.7, 1.5)), Vector3(x, -.05, z)))
	_many("kelp", K); for i in 26: var e := i / 26.0 * TAU; _put("rock%d" % (i % 4), sin(e) * 33.0, cos(e) * 39.0, e * 3.0, rn.randf_range(1.6, 3.4), -.4)
	for q in [[0, 8, 24], [-8, 9, 8], [8, 9, -4], [0, 10, -18], [-22, 8, -20], [22, 8, 16]]: D.glow(at(q[0], q[1], q[2]), Color(.5, .95, .92), 2.6, 26)
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/lamp.gdshader"); var cone := CylinderMesh.new(); cone.top_radius = 3.4; cone.bottom_radius = 1.0; cone.height = 17.0; cone.radial_segments = 16; cone.rings = 4; cone.cap_top = false; cone.cap_bottom = false
	for q in [[-5, 26, .22], [6, 10, -.16], [-4, -6, .2], [3, -20, -.2], [-20, 12, .16], [20, -4, .24], [12, 26, .2], [-13, -20, -.18]]: var h := MeshInstance3D.new(); h.mesh = cone; h.material_override = sm; h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; D.add_child(h); h.global_transform = Transform3D(Basis.from_euler(Vector3(PI + q[2], 0, .12)), at(q[0], 7.6, q[1])); h.set_instance_shader_parameter("tint", Color(.35, .8, .76)); h.set_instance_shader_parameter("bold", .35)
	for i in 22: var n := Mats.prop("bonefish"); D.add_child(n); var big := i % 11 == 0; n.scale = Vector3.ONE * (rn.randf_range(2.6, 3.4) if big else rn.randf_range(.35, .7)); fish.append({"n": n, "r": rn.randf_range(6, 26), "a": rn.randf() * TAU, "y": rn.randf_range(7.5, 11.0) if big else rn.randf_range(2.6, 9.0), "v": rn.randf_range(.06, .14) * (1 if i % 2 else -1) * (.5 if big else 1.0), "c": Vector2(rn.randf_range(-9, 9), rn.randf_range(-16, 16))})
	var b := Fx.emitter({"n": 90, "loop": true, "col": Color(.7, 1, 1, .5), "speed": .25, "size": .07, "grav": .5, "life": 9.0, "disc": 26.0, "turb": .3}); D.add_child(b); b.global_position = at(0, .4, 0); b.emitting = true; var mo := Fx.emitter({"n": 120, "loop": true, "col": Color(.6, .9, .85, .35), "speed": .12, "size": .05, "grav": 0.0, "life": 12.0, "disc": 24.0, "turb": .6}); D.add_child(mo); mo.global_position = at(0, 3.0, 0); mo.emitting = true
	D.thing(at(0, 0, 35.5), 3.4, "Walk back out", func(): D.leave(), func(): return not busy, Color(.6, .72, .95)); if over and int(Game.flags.bl_done) == 2: return
	for i in FOLK.size():
		var q: Array = FOLK[i]; var a := _body(q[0], q[1], q[2], q[3], q[4] if not over else "death_back"); folk.append(a); if over: a.anim.advance(5.0); continue
		if q[5] != "" and i != 3: D.thing(at(q[1], 0, q[2]), 2.6, "Listen to %s" % (q[6] as String).to_lower(), func(): main.director.voice(q[5]), func(): return not busy, Color(.6, .9, .85))
	if over: return
	sexton = _body("maud", -2.6, -20.4, .2, "idle"); D.thing(at(-2.6, 0, -19.6), 3.2, func(): return "Speak to the sexton" if not Game.has("bl_met") else ("Tell her that is everybody" if found() == 4 else "Speak to the sexton   (%d of 4 found)" % found()), func(): speak(), func(): return not busy, Color(.6, .95, .9))
	for i in 4:
		var l: Array = LOST[i]; var a := _body(l[3], l[0], l[1], randf() * TAU, "idle"); var o := {"a": a, "in": false, "with": false, "v": l[2], "ring": randf_range(0, 3), "i": i}; lost.append(o); var gl := OmniLight3D.new(); gl.light_color = Color(.8, 1, .7); gl.light_energy = 1.2; gl.omni_range = 5; a.add_child(gl); gl.position.y = 1.4
		D.thing(a.global_position, 2.6, "Take their hand", func(): fetch(o), func(): return Game.has("bl_met") and not o.with and not o.in and not busy, Color(.8, 1, .7)); o["t"] = main.things[-1]
func begin() -> void:
	if not Game.has("bl_in"): Game.put("bl_in"); main.director.voice("bl1")
func speak() -> void:
	if busy: return
	if found() == 4: _service(); return
	sexton.play("talk1", .6, .4)
	if not Game.has("bl_met"): busy = true; await main.director.say_("bl2"); await main.director.say_("bl3"); busy = false; Game.put("bl_met"); main.hud.hint("Four of them never came in. They have each got hold of a handbell, and they are ringing it. Listen for them, out in the weed, and bring them to the church by the hand.", 11); return
	main.director.voice("bl3")
func fetch(o: Dictionary) -> void: o.with = true; main.director.voice(o.v); o.a.play("walk", .7, .3); Sfx.at("choir_hit", o.a.global_position, -14, .8)
func _service() -> void:
	busy = true; await main.director.say_("bl4"); await main.director.say_("bl5"); get_tree().paused = true; var c: int = await main.menu.choose("Did it work?", ["\"It worked. He never came.\"   (they may stop waiting. The Key of the Sluice)", "\"He is standing in front of you.\"   (four of the drowned, who have been drowned a long time)"]); get_tree().paused = false; Game.put("bl_done", c + 1); main.shore.after("weir", c + 1); over = true; main.capture(true)
	if c == 0:
		await main.director.say_("bl6a"); await main.director.say_("bl6b"); Sfx.play_music("softly", 1.5); Sfx.at("bell", at(0, 4, -26), 4, .7)
		for a in folk + lost.map(func(l): return l.a) + [sexton]: if is_instance_valid(a): a.play("death_back", .28, .6, true); a.create_tween().tween_interval(randf()); Fx.soul(a.global_position + Vector3.UP, 12, Color(.7, 1, .95)); await get_tree().create_timer(.22, false).timeout
		await get_tree().create_timer(2.4, false).timeout; Game.give("ch28"); Game.points += 1; Game.toast.emit("+1 skill point", "soul")
	else:
		await main.director.say_("bl7a"); await main.director.say_("bl7b"); Fx.shake(.4); Sfx.at("raise", at(0, 0, -20), 3)
		for l in lost: var p: Vector3 = l.a.global_position; Fx.rise(p); l.a.queue_free(); var nm: String = Data.person("peasant").name; var e := {"kind": "drowned", "src": "peasant", "name": nm, "epi": ["rang the treble", "rang the second", "rang the third", "rang the tenor"][l.i], "lv": 0, "kills": 24, "id": Game.next_id, "bound": "low%d" % l.i, "gift": ["stone", "swift", "holy", "stone"][l.i]}; Game.next_id += 1; Game.roster.append(e); Field.conscript(e, p); Game.raised += 1
		for a in folk + [sexton]: if is_instance_valid(a): a.fade("dissolve", 0.0, 1.0, 2.0)
		Game.toast.emit("Four of them are yours by name, and cost no command", "soul"); await get_tree().create_timer(2.0, false).timeout
	Game.gain(int(Data.need(Game.level) * .4)); Game.changed.emit(); Game.save_game(); busy = false

# ------------------------------------------------------------------ each frame
func update(dt: float) -> void:
	t += dt; var p: Vector3 = main.player.global_position
	for f in fish:
		f.a += f.v * dt; var x: float = f.c.x + sin(f.a) * f.r; var z: float = f.c.y + cos(f.a) * f.r; var n: Node3D = f.n; n.global_position = at(x, f.y + sin(t * .4 + f.r) * .5, z); n.rotation = Vector3(0, f.a + (PI / 2 if f.v > 0 else -PI / 2) + sin(t * 5.0 + f.r) * .12, 0)
	if over: return
	var k := 0
	for l in lost:
		var a: Puppet = l.a; if l.in or not is_instance_valid(a): continue
		if not l.with:
			l.ring -= dt; if l.ring <= 0: l.ring = randf_range(2.8, 4.2); var d := a.global_position.distance_to(p); if d < 60: Sfx.at("bell", a.global_position, 0, 2.3 + .18 * l.i); Fx.ring(a.global_position + Vector3.UP * .1, 1.5, Color(.7, 1, .8), 1.0)
			continue
		k += 1; var to: Vector3 = p - Vector3(sin(main.player.facing + (k - 2) * .5), 0, cos(main.player.facing + (k - 2) * .5)) * (1.8 + .5 * k); var d := a.global_position.distance_to(to); if d > 40: a.global_position = main.deep.near(to)
		if a.global_position.distance_to(at(0, 0, -19)) < 6.5: l.in = true; l.with = false; a.global_position = at(-4.0 + l.i * 2.4 + (2.0 if l.i > 1 else 0.0), 0, -18.0 + (l.i % 2) * .9); a.rotation.y = PI; a.play("pray", .5, .4); Game.toast.emit("%d of 4" % found(), "quest"); Sfx.ui("bell", -10, .8); continue
		if d > .7: var v := (to - a.global_position).normalized() * minf(d * 2.2, 5.0) * dt; a.global_position = main.world.walk(a.global_position, Vector2(v.x, v.z), .35); a.rotation.y = lerp_angle(a.rotation.y, atan2(v.x, v.z), 1.0 - exp(-dt * 7.0)); a.play("walk", clampf(d * .6, .5, 1.6), .3)
		else: a.play("idle", .5, .4)
func clear() -> void: on = false; lost = []; folk = []; fish = []; sexton = null
func objective() -> String: return "" if over else ("" if not Game.has("bl_met") else ("Find the four who never came in   %d of 4" % found() if found() < 4 else "Speak to the sexton, at the church door"))
func markers() -> Array:
	if over: return []
	if not Game.has("bl_met") or found() == 4 or lost.any(func(l): return l.with): return [{"pos": at(-2.6, 0, -19.6), "col": Color(.6, .95, .9), "s": 7.0}]
	return []
