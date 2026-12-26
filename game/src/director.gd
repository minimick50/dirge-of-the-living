class_name Director extends Node3D
## Stages the cutscenes with the game's own actors, camera and voices.

var main: Node; var cam := Camera3D.new(); var on := false; var skipping := false; var hold := 0.0; var cast: Array = []; var tw: Tween; var fast := false; var hidden: Array = []; var props: Array = []; var snap := Callable(); var pending := false; var pending_ := false
const EST := .068

func _ready() -> void: add_child(cam); cam.far = 1500; cam.fov = 45; process_mode = Node.PROCESS_MODE_ALWAYS; var a := CameraAttributesPractical.new(); a.dof_blur_far_enabled = false; cam.attributes = a
func _process(dt: float) -> void:
	if on and Input.is_action_pressed("dodge"):
		hold += dt
		if hold > .55 and not skipping: skipping = true; Sfx.hush()
	else: hold = 0

# ------------------------------------------------------------------ grammar
var exact := false  # leave everybody looking exactly as they were made
func open() -> void:
	main.wyrm.off(true); main.borrow.back(true)
	on = true; skipping = fast; hold = 0; main.hud.cinema(true); main.hud.bow(); Game.player.control = false; Game.player.vel_now = Vector3.ZERO; Field.paused = true; hidden = []; pending_ = false
	for u in Field.units: if u.visible: u.visible = false; hidden.append(u)
	Game.player.visible = false; cam.current = true; Sfx.bark_t = Time.get_ticks_msec() + 4000
func close(fade := true) -> void:
	if fade and not fast: await main.hud.fade(1, .35 if skipping else .6).finished
	for a in cast: if is_instance_valid(a): a.queue_free()
	for a in props: if is_instance_valid(a): a.queue_free()
	cast = []; props = []; for u in hidden: if is_instance_valid(u): u.visible = true
	Game.player.visible = true; Field.paused = false; main.atmos.override = {}; Game.player.cam.current = true; main.hud.cinema(false); main.hud.sub_box.visible = false; on = false; skipping = false; Engine.time_scale = 1.0; Game.player.control = true; Game.player.cam.global_transform = Game.player.cam.global_transform; main.atmos.update(Game.player.global_position, 1, true); main.capture(true); Sfx.hush()
	if fade: main.hud.fade(0, .8)
func wait(t: float) -> void:
	var e := 0.0
	while e < t and not skipping:
		await get_tree().process_frame; e += get_process_delta_time()
		if pending and snap.is_valid() and e > t * .6 and t > .55: pending = false; await snap.call()
	if skipping: await get_tree().process_frame
func shot(a: Vector3, la: Vector3, b: Vector3, lb: Vector3, t := 5.0, fov := 45.0, fov2 := -1.0) -> void:
	pending = true
	if tw: tw.kill()
	for deg in [0, 14, -14, 28, -28, 45, -45, 65, -65, 90, -90, 130, -130]:
		var r := deg_to_rad(deg); var a2 := lift(la + (a - la).rotated(Vector3.UP, r)); var b2 := lift(lb + (b - lb).rotated(Vector3.UP, r))
		if deg == -130 or (sees(a2, la) and sees(b2, lb) and sees(a2.lerp(b2, .5), la.lerp(lb, .5))): a = a2 if deg != -130 else lift(a); b = b2 if deg != -130 else lift(b); break
	cam.fov = fov; cam.look_at_from_position(a, la); main.world._t = 0
	if skipping: cam.look_at_from_position(b, lb); return
	var f2 := fov2 if fov2 > 0 else fov; tw = create_tween(); tw.tween_method(func(k: float): var e := k * k * (3 - 2 * k); var p := a.lerp(b, e); var h := sin(Time.get_ticks_msec() * .0011) * .012; cam.look_at_from_position(p + Vector3(h, h * .7, 0), la.lerp(lb, e)); cam.fov = lerpf(fov, f2, e), 0.0, 1.0, t)
func hy(a: Puppet) -> float: return a.bone_pos("Head").y - a.global_position.y + .1  # eye level of this actor, right now
func stage(p: Vector3, r: float) -> Vector3:
	## the nearest open, level ground with nothing standing on it
	for k in 160:
		var a := k * 2.4; var c := p + Vector3(sin(a), 0, cos(a)) * sqrt(float(k)) * 2.3; var ok := true
		for i in range(-3, 4): for j in range(-3, 4):
			var q := Vector2(c.x + i * r / 3.0, c.z + j * r / 3.0)
			if ok and Vector2(i, j).length() < 3.3 and (main.world.push(q, .5).distance_squared_to(q) > .001 or main.world.grad(q.x, q.y).length() > .4 or main.world.h(q.x, q.y) < 1.0): ok = false
		if ok: return main.world.ground(c)
	return p
func lift(p: Vector3) -> Vector3: p.y = maxf(p.y, main.world.h(p.x, p.z) + .22); return p
func sees(p: Vector3, l: Vector3) -> bool:
	## nothing solid between the lens and most of the way to its subject
	var n := clampi(int(p.distance_to(l) / .8), 3, 40)
	for i in int(n * .82): var q := p.lerp(l, float(i) / n); if main.world.inside(q.x, q.y, q.z, .35): return false
	return true
func say(id: String, gap := .3) -> void:
	if skipping: return
	var l: Dictionary = Sfx.lines.get(id, {"who": "", "text": id}); var t := Sfx.say(id); if t <= 0: t = (l.text as String).length() * EST + .5
	main.hud.subtitle(l.who, l.text, t + gap); await wait(t + gap)
func voice(id: String) -> void:
	## a spoken line outside a cutscene
	var l: Dictionary = Sfx.lines.get(id, {}); if l.is_empty() or fast: return
	var t := Sfx.say(id); main.hud.subtitle(l.who, l.text, maxf(t, 1.0) + .6)
func say_(id: String) -> void:
	## a spoken line outside a cutscene, for whoever has to wait for the end of it
	var l: Dictionary = Sfx.lines.get(id, {}); if l.is_empty() or fast: await get_tree().process_frame; return
	var t := maxf(Sfx.say(id), 1.0); main.hud.subtitle(l.who, l.text, t + .5); await get_tree().create_timer(t + .45, false).timeout
func actor(k: String, p: Vector3, face: Vector3, an := "idle", w := "", off := "", ud := 0.0) -> Puppet:
	var a := Puppet.new(); add_child(a); a.setup(Data.body(k) if k in ["guard", "knight", "archer", "peasant", "peasant2", "woman"] and not exact else k, w, off); if k in Data.COMMON and not exact: a.be(randf_range(.01, 1.0))
	a.global_position = main.world.ground(p); a.rotation.y = atan2(face.x - p.x, face.z - p.z); a.param("undeath", ud); if ud > 0: a.param("rim", Fx.rim(.09))
	if k in Data.UNITS and Data.UNITS[k].has("scale"): a.scale = Vector3.ONE * Data.UNITS[k].scale
	if a.anim.has_animation(an): a.play(an, randf_range(.92, 1.05), 0); a.anim.advance(randf() * 1.5 if an in Puppet.LOOPS else 0.0)
	cast.append(a); return a
func me(p: Vector3, face: Vector3, an := "idle_staff") -> Puppet:
	var a := actor("necromancer", p, face, an, Data.ITEMS[Game.worn.staff].m); a.adorn(Data.growth(Game.level)); a.param("rim", Fx.rim(.12)); a.param("soul", Fx.SOUL); a.param("dye", Data.ITEMS[Game.worn.shroud].get("dye", Color(1, 1, 1))); var l := OmniLight3D.new(); l.light_color = Fx.SOUL.lightened(.15); l.light_energy = .3; l.omni_range = 6; l.position = Vector3(-.5, 2.1, .7); a.add_child(l); return a
func walk(a: Puppet, to: Vector3, t: float, an := "walk", sp := 1.0) -> void:
	var s := a.global_position; a.play(an, sp); a.rotation.y = atan2(to.x - s.x, to.z - s.z); if skipping: a.global_position = main.world.ground(to); return
	var k := create_tween(); k.tween_method(func(q: float): if is_instance_valid(a): a.global_position = main.world.ground(s.lerp(to, q)), 0.0, 1.0, t)
func face(a: Puppet, p: Vector3, t := .5) -> void:
	var y := atan2(p.x - a.global_position.x, p.z - a.global_position.z)
	var s := a.rotation.y
	if skipping: a.rotation.y = y; return
	create_tween().tween_method(func(k: float): if is_instance_valid(a): a.rotation.y = lerp_angle(s, y, k), 0.0, 1.0, t)
func lamp(p: Vector3, c: Color, e := 4.0, r := 10.0) -> OmniLight3D: var l := OmniLight3D.new(); l.light_color = c; l.light_energy = e; l.omni_range = r; l.shadow_enabled = true; add_child(l); l.global_position = p; props.append(l); return l
func gfade(a: float, t := .8) -> void:
	if skipping: main.hud.black.color.a = a
	else: await main.hud.fade(a, t).finished
func ots(a: Vector3, b: Vector3, side := 1.0, fov := 36.0, t := 7.0, ha := 1.72, hb := 1.62) -> void:
	## over a's shoulder, looking at b
	var d := b - a; d.y = 0; d = d.normalized(); var r := Vector3(-d.z, 0, d.x) * side
	shot(a - d * 1.0 + r * .95 + Vector3(0, ha, 0), b + Vector3(0, hb, 0) + r * .12, a - d * .8 + r * .86 + Vector3(0, ha, 0), b + Vector3(0, hb, 0) + r * .1, t, fov, fov - 2.0)
func up(p: Vector3, y: float) -> Vector3: return p + Vector3(0, y, 0)
func rel(p: Vector3, f: Vector3, x: float, y: float, z: float) -> Vector3: var r := Vector3(f.z, 0, -f.x); return p + r * x + Vector3(0, y, 0) + f * z

func title_shot() -> void:
	cam.current = true; var s: Vector3 = main.where("grave"); var t0 := 0.0; var a := me(s + Vector3(0, 0, 0), s + Vector3(3, 0, 9)); main.atmos.update(s, 1, true); main.atmos.override = Atmos.profile(0, {"fd": .009, "e": 1.5})
	while main.state == "title" and is_instance_valid(a):
		t0 += get_process_delta_time(); var w := t0 * .035; cam.fov = 40; cam.look_at_from_position(s + Vector3(sin(w) * 2.6 + 3.1, 1.25 + sin(w * .7) * .3, 5.6 + cos(w) * .8), s + Vector3(-1.5, 1.75, 0)); await get_tree().process_frame
	for q in cast: if is_instance_valid(q): q.queue_free()
	cast = []; main.atmos.override = {}

# ------------------------------------------------------------------ the story
func prologue() -> void:
	open(); var hud: Hud = main.hud; hud.black.color.a = 1.0; main.atmos.override = Atmos.profile(0, {"top": Color(.03, .03, .06), "hor": Color(.16, .09, .07), "fog": Color(.13, .08, .06), "fd": .006, "e": .5, "amb": Color(.34, .28, .3), "sunc": Color(.6, .65, .9)}); Sfx.play_music("dread", 1.5)
	var c: Vector3 = main.where("plaza"); var f: Vector3 = main.wdir(); var pp: Vector3 = (main.world.spots["pyre"][0] as Transform3D).origin; var fr := (c - pp); fr.y = 0; fr = f
	var you := actor("necromancer", pp + fr * .35, pp + fr * 8, "bound"); you.global_position.y += 1.15; var h := actor("cassian", rel(pp, fr, 2.4, 0, 5.2), pp, "talk_angry", "", "torch"); actor("knight", rel(pp, fr, -3.6, 0, 4.4), pp, "idle_heavy", "greatsword"); actor("knight", rel(pp, fr, 5.4, 0, 3.6), pp, "idle_heavy", "greatsword"); actor("priest", rel(pp, fr, -5.6, 0, 6.6), pp, "pray", "staff_priest")
	var kinds := ["peasant", "peasant2", "woman", "guard"]; for i in 16: var an := -1.15 + i * .155; var q := rel(pp, fr, sin(an) * (9.5 + (i % 3) * 1.6), 0, cos(an) * (9.5 + (i % 3) * 1.6)); actor(kinds[i % 4], q, pp, ["idle", "cheer", "talk_angry", "idle"][i % 4], "torch" if i % 3 == 0 else ""); if i % 3 == 0: lamp(up(q, 2.2), Color(1, .55, .22), 2.2, 9)
	lamp(rel(pp, fr, 3, 2.6, 5), Color(1, .6, .3), 5, 14); shot(rel(pp, fr, 3.5, 9, 24), up(pp, 3), rel(pp, fr, 2, 3.6, 17), up(pp, 2.6), 12, 40); await wait(.6); gfade(0, 2.5); await say("p1"); await say("p2", .8)
	shot(rel(pp, fr, .4, 1.7, 8.4), up(pp, 2.7), rel(pp, fr, .2, 1.8, 6.2), up(pp, 2.75), 9, 38); face(h, pp); await say("p3", .4); shot(rel(pp, fr, .7, 2.7, 2.7), up(pp + fr * .35, 2.75), rel(pp, fr, .45, 2.75, 1.9), up(pp + fr * .35, 2.85), 5, 40); await wait(.5); await say("p4", .7)
	h.play("slash3", .7); Sfx.ui("fire", 2); shot(rel(pp, fr, -4.4, 1.2, 8.4), up(pp, 3), rel(pp, fr, -6.5, 3.4, 14), up(pp, 4.4), 11, 46)
	for i in 6: props.append(Fx.flame(pp + Vector3(sin(i * 1.05) * 1.35, .1, cos(i * 1.05) * 1.35), 1.15, self))
	lamp(up(pp, 3), Color(1, .5, .15), 9, 26); await wait(1.4); await say("p5", .5); await gfade(1, 1.6)
	# --- a hundred years
	for a in cast: a.queue_free()
	for a in props: a.queue_free()
	cast = []; props = []; Sfx.play_music("harrow", 2.0); var v: Vector3 = main.where("harrow"); main.atmos.override = Atmos.profile(1); main.atmos.update(v, 1, true); var m: Vector3 = main.where("mill1"); shot(m + Vector3(-26, 5, 20), up(m, 6), m + Vector3(-20, 8, 26), up(m, 7), 9, 46); gfade(0, 1.6); await say("p6", .4)
	await gfade(1, 1.2); Sfx.play_music("dread", 1.5); await say("p7", 1.0)
	# --- the grave
	var g: Vector3 = main.where("grave"); main.atmos.override = Atmos.profile(0, {"fd": .007}); main.atmos.update(g, 1, true); Sfx.ambience("night", true); var gf := Vector3(0, 0, 1); var mound := Mats.prop("grave0"); add_child(mound); props.append(mound); mound.global_position = main.world.ground(g + Vector3(0, -.02, -1.3)); var tob := actor("tobias", g + Vector3(7.5, 0, 8), g, "idle", "shovel", "lantern"); var tl := OmniLight3D.new(); tl.light_color = Color(1, .72, .38); tl.light_energy = 1.7; tl.omni_range = 12; tl.position = Vector3(.55, .95, 1.0); tl.shadow_enabled = true; tob.add_child(tl)
	var y := actor("necromancer", g, g + gf, "emerge"); y.anim.seek(0, true); y.anim.pause(); shot(g + Vector3(2.4, .5, 3.4), up(g, .1), g + Vector3(1.6, .45, 2.5), up(g, .35), 8, 42); gfade(0, 2.0); await wait(2.2); y.anim.play(); y.play("emerge", .85, 0); Sfx.at("crumble", g, 2); Fx.dust(g, .6, 18); Fx.shake(.2); await wait(1.0); Fx.burst(g, {"n": 30, "col": Color(.16, .12, .09), "speed": 4.5, "size": .1, "grav": -12.0, "add": false, "chunk": true, "life": .9}); await wait(.9)
	walk(tob, g + Vector3(1.9, 0, 2.0), 3.6, "walk", 1.1); shot(g + Vector3(-1.9, .45, -.6), up(g + Vector3(4.5, 0, 5), 1.3), g + Vector3(-1.6, .6, -.5), up(g + Vector3(1.9, 0, 2.0), 1.35), 4.2, 44); await say("g1", .3); face(tob, g, .3); tob.play("lantern"); shot(g + Vector3(-1.8, .6, 2.6), up(g, .75), g + Vector3(-1.5, .9, 2.9), up(g, 1.05), 4, 44); await wait(1.9); await say("g2", .2); y.play("idle", .8, .8)
	ots(g, tob.global_position, 1.0, 34, 9); await say("g3", .6); ots(tob.global_position, g, -1.0, 34, 5, 1.68, 1.66); await say("g4", .7); ots(g, tob.global_position, 1.0, 28, 5); await say("g5", .9); shot(g + Vector3(.75, 1.62, 1.35), up(g, 1.7), g + Vector3(.6, 1.64, 1.1), up(g, 1.72), 5, 34); await say("g6", .5)
	shot(g + Vector3(4.6, 1.5, .4), up(g + Vector3(.9, 0, 1), 1.2), g + Vector3(4.1, 1.4, .0), up(g + Vector3(.9, 0, 1), 1.1), 4, 42); y.play("cast", 1.0, .15); await wait(.42); Fx.beam(up(tob.global_position, 1.35), up(g, 1.5) + Vector3(.35, 0, .5), Fx.SOUL, .15, 1.6); Sfx.at("drain", g, 4); tob.play("death_back", .75, .2); tl.create_tween().tween_property(tl, "light_energy", .5, 1.4); Fx.soul(up(tob.global_position, 1.3), 40); await wait(2.6); y.play("idle", .8, .4)
	await say("g7", .5); shot(tob.global_position + Vector3(1.4, .35, 1.6), up(g, 1.5), tob.global_position + Vector3(1.2, .4, 1.3), up(g, 1.55), 4, 46); y.play("raise", .9, .2); await wait(1.0); await say("g8", .1); Fx.rise(tob.global_position); Sfx.at("raise", g, 2); Fx.sigil(tob.global_position, 2.2, .6, 2.0); tob.fade("undeath", 0.0, 1.0, 2.4); tl.light_color = Color(.4, 1, .7); tl.create_tween().tween_property(tl, "light_energy", 2.6, 2.0); tob.play("rise_back", .8, .05); shot(g + Vector3(3.4, .9, 2.8), up(tob.global_position, .6), g + Vector3(2.9, 1.5, 3.2), up(tob.global_position, 1.35), 5, 40); await wait(3.9); tob.play("idle_zombie", .8, .5); await say("g9", .8)
	y.play("idle_staff", 1, .4); y.hold("staff_bone", "R"); shot(g + Vector3(-3.5, 1.1, 6), up(g + Vector3(.6, 0, 0), 1.6), g + Vector3(-5.5, 3.2, 10), up(g + Vector3(.6, 0, 0), 2.2), 6, 44); await wait(1.6); if not skipping: hud.banner("DIRGE OF THE LIVING", "", "", 2.6)
	await wait(4.4); Game.player.global_position = main.world.ground(g + Vector3(0, 0, 1.0)); Game.player.yaw = PI + .3; Game.player.facing = .3; await close(); Sfx.play_music("moor", 3); voice("t1")
	hud.hint("Move with WASD. Look with the mouse. Hold Shift to run, Space to dodge.\nLeft mouse hurls soulfire. Right mouse throws a Bone Lance.", 13); await get_tree().create_timer(14.0, false).timeout
	if Game.step == 0 and Game.raised == 0: hud.hint("When the living fall, stand near the body and press E to raise them.\nPress X to devour a corpse and heal instead.", 14)

func finished(id: String) -> void:
	match id:
		"yard": voice("t2"); await get_tree().create_timer(6.5, false).timeout; voice("t3"); main.hud.hint("Command your dead:   Q attack my target    R follow me    F hold this ground.\nPress Tab to spend your skill point.", 14)
		"dunmere": await dunmere()
		"harrow": main.taint(main.where("harrow"), 90, 14); voice("d3")
		"city": main.taint(main.where("plaza"), 70, 12)
func arrivals(p: Vector3) -> void:
	var near := func(k: String, r: float) -> bool: return Vector2(p.x - main.where(k).x, p.z - main.where(k).z).length() < r
	if Game.step == 1 and near.call("dunmere", 60) and not Game.has("a_dun"): Game.put("a_dun"); Sfx.at("bell", main.where("dunmere"), 8); voice("d1"); await get_tree().create_timer(3.6, false).timeout; voice("d2")
	elif Game.has("w1") and near.call("harrow", 92) and not Game.has("a_har"): Game.put("a_har"); await harrow_scene()
	elif Game.has("w2") and near.call("ws2", 60) and not Game.has("a_pine") and near.call("ws2", 30): Game.put("a_pine"); Sfx.ui("howl"); voice("b1"); await get_tree().create_timer(5.5, false).timeout; voice("b2")
	elif Game.has("w3") and near.call("ws3", 26) and not Game.has("a_frost"): Game.put("a_frost"); await frost_scene()
	elif Game.has("w4") and near.call("gate", 100) and not Game.has("a_dawn"): Game.put("a_dawn"); await wall_scene()
	elif Game.has("w6") and near.call("titan", 46) and not Game.has("a_titan"): Game.put("a_titan"); Game.put("titan_quest"); voice("q1"); main.hud.hint("Side quest: take the Titan's skull, spine and heart from the three crusader camps, then wake it here.", 12)

func dunmere() -> void:
	await gfade(1, .5); open(); var d0: Vector3 = main.where("dunmere"); var f: Vector3 = main.where("start") - d0; f.y = 0; f = f.normalized(); var d: Vector3 = stage(d0, 5.0) - f * 6.0; me(d + f * 6, d - f * 20); for i in 5: actor("peasant2" if i % 2 else "woman", rel(d, f, (i - 2) * 1.9, 0, 8.5 + (i % 2) * 1.2), d - f * 20, "idle_zombie", "", "", 1.0)
	Sfx.play_music("dead", 2); main.taint(d, 78, 20); shot(rel(d, f, 7, 2.0, 13), rel(d, f, 0, 1.6, 0), rel(d, f, 9, 5, 19), rel(d, f, 0, 1, -8), 9, 46); gfade(0, .8); await wait(1.0); await say("d3", .6); shot(rel(d, f, 0, 26, 40), up(d, 2), rel(d, f, 0, 40, 62), up(d, 0), 11, 50); await say("d4", .8); await close()

func ward(w: Dictionary) -> void:
	await gfade(1, .4); open(); var p: Vector3 = main.where(w.id); var a := deg_to_rad(rad_to_deg(atan2(p.z, p.x))); var rad := Vector3(cos(a), 0, sin(a)); var tan_ := Vector3(-rad.z, 0, rad.x); if w.id == "w6": tan_ = -tan_
	# stand on the side you came from
	var from := -tan_; var y := me(p + from * 6.5, p); shot(rel(p, from, 3.2, 1.0, 12), up(p, 4), rel(p, from, 2.2, 1.2, 9.5), up(p, 3.2), 6, 44); gfade(0, .6); await wait(1.2); y.play("raise", .7); await wait(1.0); await say("w1", 0); Sfx.ui("ward_break", 3); Fx.shake(.8); main.hud.flash(1.0); var m: MeshInstance3D = main.wards[w.id]; var mt: ShaderMaterial = m.material_override
	for i in 5: Fx.burst(p + rad * (i - 2) * 6 + Vector3(0, 4, 0), {"n": 50, "col": Fx.HOLY, "col2": Color(.9, .3, .1), "speed": 9.0, "size": .32, "grav": -5.0, "life": 1.6, "r": 3.0})
	create_tween().tween_method(func(k: float): mt.set_shader_parameter("bust", k), .05, 1.0, 1.5); Game.put(w.id); main.world.remove(w.id); shot(rel(p, from, -5, .8, 3), up(p + from * 6.5, 1.7), rel(p, from, -4.2, 1.2, 2), up(p + from * 6.5, 1.75), 4, 40); await wait(2.4); if is_instance_valid(m): m.queue_free()
	var o := p + tan_ * 60; if w.id == "w1": await say("w2", .8)
	else: shot(rel(p, from, 2, 6, 10), o, rel(p, from, 0, 11, 4), o, 4, 50); await wait(3.0)
	await close(); main.taint(p, 26, 14)

func harrow_scene() -> void:
	await gfade(1, .5); open(); var h0: Vector3 = main.where("harrow"); var f: Vector3 = main.where("ws1") - h0; f.y = 0; f = f.normalized(); var h: Vector3 = stage(h0 + f * 20.0, 7.5) - f * 5.0; Sfx.play_music("sad", 1.5); var c := actor("cassian", rel(h, f, -1.2, 0, 7), rel(h, f, 4, 0, 9), "talk_angry", "dawnblade"); var e := actor("elowen", rel(h, f, 2.6, 0, 1), rel(h, f, -1.2, 0, 7), "idle_staff", "staff_priest")
	for i in 9: var s := rel(h, f, -7 + (i % 3) * 2.2, 0, 14 + i * 1.8); var a := actor(["woman", "peasant", "peasant2"][i % 3], s, s - f * 20, "run"); walk(a, s - f * 42, 9.0 + i * .4, "run" if i % 4 else "hurt_walk", 1.35)
	shot(rel(h, f, 9, 3.2, 20), rel(h, f, -3, 1.4, 8), rel(h, f, 6, 2.2, 14), rel(h, f, -2, 1.5, 6), 7, 44); gfade(0, 1); await wait(.6); await say("c1", .4); walk(e, rel(h, f, .4, 0, 4.8), 2.2, "walk"); await wait(1.4); face(c, e.global_position, .5); c.play("idle_heavy", 1, .4); shot(rel(h, f, -2.6, 1.72, 8.4), rel(h, f, .4, 1.62, 4.9), rel(h, f, -2.3, 1.72, 7.9), rel(h, f, .4, 1.64, 4.9), 9, 32); await wait(.8); e.play("talk1", 1, .3); await say("c2", .4)
	shot(rel(h, f, 1.7, 1.75, 3.6), rel(h, f, -1.2, 1.78, 7), rel(h, f, 1.4, 1.75, 3.9), rel(h, f, -1.2, 1.8, 7), 7, 30); await say("c3", .5); shot(rel(h, f, -1.9, 1.7, 7.5), rel(h, f, .4, 1.66, 4.8), rel(h, f, -1.7, 1.7, 7.2), rel(h, f, .4, 1.67, 4.8), 6, 27); await say("c4", .9); e.play("cast", .7); Fx.holy(up(c.global_position, 1.8), 14); await wait(1.0)
	var y := me(h0 + f * 86, h0); var yp := stage(h0 + f * 78, 2.5); y.global_position = yp; shot(rel(yp, f, 1.5, 2.0, 3.2), up(h0, 5), rel(yp, f, 1.9, 2.2, 4.4), up(h0, 5), 8, 42); await say("c5", .8); await close()

func frost_scene() -> void:
	await gfade(1, .4); open(); var p: Vector3 = main.where("ws3"); var f: Vector3 = (main.where("lens0") - p); f.y = 0; f = f.normalized(); var y := me(p, p + f * 9); var g := actor("ysolde", p + f * 6.5, p, "talk1", "staff_mage"); g.scale = Vector3.ONE * 2.1; for m in g.meshes: m.transparency = .45
	g.param("soul", Color(.5, .75, 1)); g.param("rim", Color(.5, .8, 1, 2.2)); lamp(up(p + f * 6, 4), Fx.ARC, 5, 14); shot(rel(p, f, 1.6, 1.5, -3.4), up(p + f * 6.5, 2.9), rel(p, f, 1.2, 1.6, -2.6), up(p + f * 6.5, 3.1), 10, 44); gfade(0, .7); await say("f1", .4); shot(rel(p, f, -2.4, 1.2, 3.8), up(p, 1.7), rel(p, f, -2.0, 1.3, 3.2), up(p, 1.75), 5, 36); await say("f2", .5); g.fade("dissolve", 0.0, 1.0, .9); Sfx.ui("blink"); await wait(1.2); await close()

func wall_scene() -> void:
	await gfade(1, .5); open(); Sfx.play_music("dawn", 1); var g: Vector3 = main.where("gate"); var f: Vector3 = main.wdir(); var b := g + f * 14; var c := actor("cassian", b, b + f * 9, "talk2", "dawnblade")
	for i in 14: var q := rel(b, f, (i % 7 - 3) * 1.8, 0, 6 + (i / 7) * 2.0); actor(["guard", "knight", "archer"][i % 3], q, b, "idle_guard" if i % 3 == 0 else ("idle_heavy" if i % 3 == 1 else "idle_bow"), ["sword", "greatsword", ""][i % 3], ["shield", "", "bow"][i % 3])
	shot(rel(b, f, 7, 6, 17), up(b, 3), rel(b, f, 4, 3.2, 12), up(b, 2.2), 10, 46); gfade(0, 1); await say("k1", .5); shot(rel(b, f, .7, 1.72, 2.5), up(b, 1.85), rel(b, f, .45, 1.78, 1.9), up(b, 1.9), 11, 34); await say("k2", .3); for a in cast: if a != c: a.play("cheer", randf_range(.8, 1.1), .3)
	Sfx.ui("horn", 3); shot(rel(b, f, -6, 1.2, 12), up(b, 3), rel(b, f, -8, 2, 15), up(b, 6), 4, 50); await wait(3.0); var w: Vector3 = main.where("ws4"); me(w, g); for i in 8: actor(["skeleton", "wraith", "guard"][i % 3], rel(w, (g - w).normalized(), (i - 3.5) * 1.6, 0, -2.6 - (i % 2)), g, ["idle_guard", "float_idle", "idle_zombie"][i % 3], ["rusty_sword", "", ""][i % 3], "", 1.0 if i % 3 == 2 else 0.0)
	Sfx.play_music("dread", 1); shot(rel(w, (g - w).normalized(), .8, 1.6, 3.4), up(w, 1.7), rel(w, (g - w).normalized(), .5, 1.6, 2.6), up(w, 1.74), 6, 36); await say("k4", .8); await close()

func gate() -> void:
	await gfade(1, .4); open(); Sfx.play_music("boss", 1); var g: Vector3 = main.where("gate"); var f: Vector3 = main.wdir(); var y := me(g + f * 14, g); var ab := actor("abomination", g + f * 8.5, g, "idle_zombie", "cleaver"); ab.scale = Vector3.ONE * 3.1; for i in 10: actor(["skeleton", "guard", "peasant"][i % 3], rel(g, f, (i - 4.5) * 1.8, 0, 17 + (i % 2) * 1.6), g, ["idle_guard", "idle_zombie", "idle_zombie"][i % 3], ["rusty_sword", "", ""][i % 3], "", 0.0 if i % 3 == 0 else 1.0)
	shot(rel(g, f, 5, 1.4, 19), up(g, 6), rel(g, f, 3.5, 1.6, 16.5), up(g, 5), 5, 48); gfade(0, .5); await wait(1.0); y.play("command", .8); await say("s1", .5); shot(rel(g, f, -7, 2.0, 11), up(g + f * 4, 4), rel(g, f, -6, 1.6, 9), up(g + f * 2, 4), 6, 52); ab.play("claw2", .7); await wait(.9); Sfx.ui("slam", 5); Fx.shake(.8); Fx.dust(g, 3, 24); await wait(1.0); ab.play("claw1", .6, .1, true); await wait(.8); Sfx.ui("explode", 5); Sfx.ui("ward_break", 0); Fx.shake(1.0); main.hud.flash(.5)
	var d: MeshInstance3D = main.door; if d: Fx.bone(up(g, 4), 40); Fx.dust(up(g, 1), 5, 40); create_tween().tween_property(d, "rotation:x", d.rotation.x + (-1.45), .9).set_ease(Tween.EASE_IN)
	Game.put("gate"); main.world.remove("gate"); await wait(1.0); Fx.dust(g - f * 5, 5, 40); Fx.shake(.7); shot(rel(g, f, 0, 5, 14), up(main.where("cathedral"), 24), rel(g, f, 0, 7, 9), up(main.where("cathedral"), 26), 5, 48); await wait(3.4); await close(); main.taint(g, 40, 14); if d: d.visible = false
	main.check()

# ------------------------------------------------------------------ the Dawnsworn
func duel(k: String, intro: Array, music := "dread") -> void:
	## you walk in; they are waiting. intro: [line, who speaks 0 them 1 you, their clip]
	await gfade(1, .5); open(); Sfx.play_music(music, 1); var b: Vector3 = main.where(k); var f: Vector3 = Game.player.global_position - b; f.y = 0; f = f.normalized() if f.length() > 1 else main.wdir(); var u: Dictionary = Data.UNITS[k]; var t := actor(k, b, b + f * 9, {"elowen": "pray", "bram": "idle_heavy", "ysolde": "idle_staff"}.get(k, "idle_heavy"), u.w); var y := me(b + f * 13, b); walk(y, b + f * 7.2, 4.5, "walk", 1.05)
	shot(rel(b, f, 3.6, .9, -4.2), up(b + f * 8, 1.6), rel(b, f, 2.4, 1.3, -3.4), up(b + f * 7, 1.6), 5.5, 46); gfade(0, .8); await wait(4.4); y.play("idle_staff", 1, .3); t.play("idle_staff" if k == "elowen" else t.current, 1, .9); await wait(.7)
	var i := 0
	for q in intro:
		var H := hy(t)
		if q[1] == 0: var s := 1.0 if i % 2 else -1.0; shot(rel(b, f, .85 * s, H + .02, 2.6), up(b, H), rel(b, f, .65 * s, H + .03, 2.05), up(b, H + .02), 9, 33); t.play(q[2] if q.size() > 2 else "talk1", 1, .3); await say(q[0], .45)
		else: shot(rel(b, f, -.9, 1.62, 4.6), up(b + f * 7.2, 1.72), rel(b, f, -.7, 1.66, 5.2), up(b + f * 7.2, 1.75), 6, 32); await say(q[0], .5)
		i += 1
	t.play({"elowen": "summon", "ysolde": "summon"}.get(k, "roar"), 1, .2); Sfx.ui("horn" if k in ["hale", "cassian", "nan", "captain"] else ("howl" if k == "bram" else "choir_hit"), 1); shot(rel(b, f, -4.5, .6, 5), up(b, 1.4), rel(b, f, -5.5, .8, 6.2), up(b, 1.6), 2, 50); await wait(1.7); await close()

func boss_intro(k: String) -> void:
	match k:
		"hale": await duel(k, [["h1", 0, "talk_angry"], ["h2", 1], ["h3", 0, "talk2"]])
		"elowen": await duel(k, [["e1", 0, "talk1"], ["e2", 1], ["e3", 0, "talk2"]], "sad")
		"bram": await duel(k, [["b3", 0, "talk1"], ["b4", 1], ["b5", 0, "talk_angry"]])
		"ysolde": await duel(k, [["y1", 0, "talk1"], ["y2", 1], ["y3", 0, "idle"], ["y4", 0, "talk2"]])
		"cassian": await cassian_intro()
		"mother": pass
		"nan": await duel(k, [["fa1", 0, "talk_angry"], ["fa2", 0, "talk1"], ["fa3", 1], ["fa4", 0, "talk2"]], "fair")
		"captain": await duel(k, [["ha1", 0, "talk_angry"], ["ha2", 1], ["ha3", 0, "talk1"], ["ha4", 0, "talk_angry"]])
func boss_outro(k: String, u: Unit) -> void:
	match k:
		"hale": await claim(k, u, ["h4"], ["h5", "h6"], ["h7"], ["h8"])
		"elowen": await claim(k, u, ["e4"], ["e5"], ["e6"], ["e7"], "sad")
		"bram": await claim(k, u, ["b6"], ["b7"], ["b8"], []); await letter()
		"ysolde": await claim(k, u, ["y5"], ["y6"], ["y7"], [], "sad")
		"cassian": await cassian_outro(u)
		"mother": await ending_b(u)
		"nan": await fair_end(u)
		"captain": await captain_end(u)

func claim(k: String, u: Unit, dying: Array, you: Array, risen: Array, mother: Array, music := "sad") -> void:
	await gfade(1, .6); open(); Sfx.play_music(music, 1.2); var b: Vector3 = main.world.ground(u.global_position); var f: Vector3 = Game.player.global_position - b; f.y = 0; f = f.normalized() if f.length() > .5 else Vector3.BACK; u.vanish(); u.visible = false; Field.corpses.erase(u); var t := actor(k, b, b + f * 5, "knees_idle"); var y := me(b + f * 3.1, b); lamp(up(b, 2.3) + f * 1.6 + Vector3(f.z, 0, -f.x) * 1.8, Color(1, .82, .62), 1.8, 7)
	shot(rel(b, f, 1.5, .8, 1.7), up(b, 1.12), rel(b, f, 1.1, .95, 1.45), up(b, 1.16), 7, 38); gfade(0, 1); await wait(.7); for l in dying: await say(l, .7)
	t.play("death_front", .9, .3); t.anim.seek(1.0, true); await wait(1.5); shot(rel(b, f, -1.6, .5, -1.4), up(b + f * 3.1, 1.6), rel(b, f, -1.3, .6, -1.1), up(b + f * 3.1, 1.66), 6, 42)
	for i in you.size():
		if i == you.size() - 1: y.play("raise", .75, .2); await wait(.9)
		await say(you[i], .35)
	Sfx.ui("raise", 3); Fx.rise(b); Fx.sigil(b, 3.2, .7, 2.6); Fx.pillar(b, Fx.SOUL, 12, 1.2, 2.2); lamp(up(b, 1.9) + f * 1.5 + Vector3(f.z, 0, -f.x) * 1.2, Fx.SOUL, 1.3, 8); t.param("soul", Color(.72, .4, 1) if k == "ysolde" else Fx.SOUL); t.fade("undeath", 0.0, 1.0, 2.6); t.play("rise_prone", .75, .1); shot(rel(b, f, 2.4, .5, 2.0), up(b, .5), rel(b, f, 1.5, 1.4, 2.3), up(b, 1.45), 4.6, 42); await wait(4.4); var dk := "d_" + k; t.hold(Data.UNITS[dk].w, "R"); t.play("float_idle" if Data.UNITS[dk].get("fly", false) else "idle_heavy", .9, .5); await wait(.5)
	var H := hy(t); shot(rel(b, f, .7, H, 2.3), up(b, H), rel(b, f, .5, H, 1.8), up(b, H), 6, 32); for l in risen: await say(l, .8)
	if not mother.is_empty(): shot(rel(b, f, 6, 2.4, 8), up(b, 1.6), rel(b, f, 8, 5, 12), up(b, 2.4), 9, 44); for l in mother: await say(l, .6)
	await close(); enlist(dk, b)
func enlist(k: String, p: Vector3) -> void: main.lieutenant(k); Field.conscript({"kind": k, "src": k.trim_prefix("d_"), "name": Data.UNITS[k].n, "epi": "", "lv": 0, "kills": 0, "id": k}, p); Game.toast.emit("%s joins your horde" % Data.UNITS[k].n, "soul"); main.hud.hint("%s now serves you. %s\nTwo lieutenants can walk with you at once: choose them in the Horde page (Tab)." % [Data.UNITS[k].n, Data.UNITS[k].desc], 13)

func letter() -> void:
	await gfade(1, .3); open(); Sfx.play_music("sad", 1); main.atmos.override = Atmos.profile(-1, {"fd": .009}); var p: Vector3 = main.where("lodge"); var c := Mats.prop("campfire"); add_child(c); props.append(c); c.global_position = main.world.ground(p); lamp(up(p, 1), Color(1, .55, .25), 5, 12); props.append(Fx.flame(up(p, .1), .55, self))
	var t := actor("tobias", p + Vector3(-1.7, 0, .3), p + Vector3(1.8, 0, 0), "talk1", "", "", 1.0); me(p + Vector3(1.8, 0, 0), p + Vector3(-1.7, 0, .3)); shot(p + Vector3(.4, 1.3, 4.6), up(p, 1.2), p + Vector3(-.2, 1.4, 3.9), up(p, 1.25), 9, 42); gfade(0, 1); await say("to1", .5); shot(p + Vector3(-1.1, 1.65, 1.2), up(p + Vector3(1.8, 0, 0), 1.7), p + Vector3(-.8, 1.66, 1.0), up(p + Vector3(1.8, 0, 0), 1.72), 4, 32); await say("to2", .6)
	t.play("idle", .7, .5); shot(p + Vector3(.1, 1.55, 1.1), up(p + Vector3(-1.7, 0, .3), 1.6), p + Vector3(-.4, 1.58, .85), up(p + Vector3(-1.7, 0, .3), 1.62), 9, 30); await say("to3", 1.0); shot(p + Vector3(3, 3, 7), up(p, 1), p + Vector3(5, 6, 11), up(p, 1), 7, 44); await say("to4", .7); await close(); main.hud.hint("Side quest: five keepsakes of Tobias's old life lie scattered through the lands. Bring them all to him by the altar.", 11)

func talk_tobias() -> void:
	if main.ks() < 5: voice(["g9", "g9", "to3", "r3", "to3"][main.ks()]); main.hud.hint("Tobias remembers pieces of a life. Keepsakes found: %d of 5.\nOne lies in the Drowned Chapel, one in Harrow, one in Trappers' Hollow, one in the College, one at the Crusader Barracks." % main.ks(), 11); return
	await gfade(1, .4); open(); Sfx.play_music("sad", 1); var p: Vector3 = main.tobias.global_position; main.tobias.visible = false; var f: Vector3 = (Game.player.global_position - p); f.y = 0; f = f.normalized() if f.length() > .3 else Vector3.BACK; var t := actor("tobias", p, p + f * 3, "knees_idle", "", "lantern", 1.0); me(p + f * 2.4, p); shot(rel(p, f, 1.2, 1.1, 1.8), up(p, 1.1), rel(p, f, .9, 1.15, 1.4), up(p, 1.12), 8, 34); gfade(0, .8); await say("r5", .8); shot(rel(p, f, -.8, 1.1, -.6), up(p + f * 2.4, 1.7), rel(p, f, -.6, 1.2, -.3), up(p + f * 2.4, 1.72), 6, 38); await say("r6", .5); t.play("idle", .8, .8); await say("r7", .9); await say("r8", .9); Game.put("tobias_whole"); await close(); if is_instance_valid(main.tobias): main.tobias.queue_free()
	main.things = main.things.filter(func(x): return Vector2(x.pos.x - p.x, x.pos.z - p.z).length() > .2); enlist("d_tobias", p); Game.gain(1500)

func ghost(k: String, p: Vector3, fc: Vector3, an := "idle") -> Puppet:
	## a living face with the light showing through it
	var a := actor(k, p, fc, an); spectral(a); return a
static func spectral(a: Puppet) -> void:
	for m in a.find_children("*", "MeshInstance3D", true, false): if m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: (m as MeshInstance3D).material_override = Mats.character("ghost")
	a.param("soul", Color(.55, .85, 1.0)); a.param("rim", Color(.6, .9, 1.0, .7)); var l := OmniLight3D.new(); l.light_color = Color(.6, .88, 1); l.light_energy = 1.1; l.omni_range = 6; l.position = Vector3(0, 1.4, .5); a.add_child(l)
	var e := Fx.emitter({"n": 26, "loop": true, "col": Color(.6, .9, 1, .8), "speed": .4, "size": .09, "grav": .5, "life": 2.4, "r": .7, "turb": .7}); a.add_child(e); e.position.y = .8; e.emitting = true
func restless(i: int, p: Vector3) -> void:
	## one of the six who never left
	var q: Array = Data.RESTLESS[i]; await gfade(1, .5); open(); Sfx.play_music("sad", 1.5); var f: Vector3 = Game.player.global_position - p; f.y = 0; f = f.normalized() if f.length() > .3 else Vector3.BACK; p = stage(p, 2.6); var g := ghost(q[1], p, p + f * 4, q[2]); var y := me(p + f * 3.0, p); var H := hy(g); var L := "rl%d" % i
	for n in main.life.ghosts: if is_instance_valid(main.life.ghosts[n]): main.life.ghosts[n].visible = false
	shot(rel(p, f, 3.4, 1.9, 5.4), up(p + f * 1.3, 1.3), rel(p, f, 2.7, 1.7, 4.6), up(p + f * 1.2, 1.35), 7, 42); gfade(0, 1.0); await wait(1.2); g.play("talk1" if g.anim.has_animation("talk1") else q[2], .75, .4)
	shot(rel(p, f, .85, H, 2.2), up(p, H - .06), rel(p, f, .65, H, 1.75), up(p, H - .03), 9, 33); await say(L + "a", .7)
	shot(rel(p, f, -.9, 1.5, .4), up(p + f * 3.0, 1.75), rel(p, f, -.8, 1.55, .7), up(p + f * 3.0, 1.78), 5, 36); await say(L + "m", .7); g.play("idle", .7, .6)
	shot(rel(p, f, -.6, H, 1.7), up(p, H - .04), rel(p, f, -.5, H, 1.4), up(p, H - .02), 8, 30); await say(L + "b", .8); main.hud.sub_box.visible = false
	var c: int = await main.menu.choose("%s is waiting for an answer." % q[0], q[7]); skipping = fast
	shot(rel(p, f, -.9, 1.5, .4), up(p + f * 3.0, 1.75), rel(p, f, -.8, 1.55, .9), up(p + f * 3.0, 1.78), 5, 36); await say(L + ("y" if c == 0 else "n"), .5)
	if c == 0:
		shot(rel(p, f, .5, H, 1.5), up(p, H - .03), rel(p, f, .9, H + .5, 3.6), up(p, H + .5), 9, 32); await say(L + "r", .4); Sfx.ui("holy", -8); Fx.burst(p + Vector3(0, 1, 0), {"n": 70, "col": Color(.75, .93, 1), "speed": 1.4, "size": .16, "grav": 1.6, "life": 2.4, "r": .5, "turb": 1.2}); g.fade("dissolve", 0.0, 1.0, 2.2); await wait(2.8)
	else:
		y.play("raise", .8, .3); shot(rel(p, f, .5, H, 1.5), up(p, H - .03), rel(p, f, .3, H, 1.05), up(p, H), 6, 32); await say(L + "x", .1); Sfx.ui("raise", -2); Fx.sigil(p, 4, .4, 1.2); Fx.pillar(p, Fx.SOUL, 12, 1.4, 1.4); main.hud.flash(.5); g.param("soul", Fx.SOUL); g.param("rim", Color(.1, 1, .5, .9)); await wait(1.6)
	Game.put("rest%d" % i, 1 if c == 0 else 2); await close(); main.life.settle(i, c, p)

func sleeper(i: int, p: Vector3) -> void:
	## one of the six who came before you, and what you do about it
	pending_ = true; var S: Array = Data.SIX[i]; var L := "s%d" % i; await gfade(1, .5); open(); Sfx.play_music("sad", 1.5); main.deep.air(); var f := Vector3.BACK; var g := ghost("necromancer", p, p + f * 4, "idle_staff"); g.param("dye", S[4]); g.param("soul", Color(1, .8, .5)); g.hold("", "R"); var y := me(p + f * 3.2, p); var H := hy(g); lamp(p + Vector3(1.6, 2.6, 2.0), Color(.7, .9, 1), 2.2, 9)
	shot(rel(p, f, 3.2, 1.8, 6.4), up(p + f, 1.5), rel(p, f, 2.5, 1.6, 5.2), up(p + f * .8, 1.5), 7, 42); g.fade("dissolve", 1.0, 0.0, 2.6); gfade(0, 1.0); main.hud.banner(S[0], S[1], "", 2.4); await wait(1.6); await say(L + "a", .6)
	shot(rel(p, f, -.9, 1.5, .5), up(p + f * 3.2, 1.75), rel(p, f, -.8, 1.55, .8), up(p + f * 3.2, 1.78), 5, 36); await say(L + "m", .6); shot(rel(p, f, .8, H, 2.1), up(p, H - .05), rel(p, f, .6, H, 1.6), up(p, H - .02), 13, 33); g.play("talk1", .7, .4); await say(L + "b", .7)
	shot(rel(p, f, -.55, H, 1.6), up(p, H - .04), rel(p, f, -.45, H, 1.3), up(p, H - .02), 9, 30); await say(L + "q", .8); main.hud.sub_box.visible = false
	var c: int = await main.menu.choose("There is not much left of %s." % S[0], ["Drink it.   (+3% to everything you and your dead do, for ever, and a skill point)", "Listen.   (%s, and what the Mother did)" % Data.ITEMS[S[5]].n]); skipping = fast
	shot(rel(p, f, -.9, 1.5, .5), up(p + f * 3.2, 1.75), rel(p, f, -.8, 1.55, .9), up(p + f * 3.2, 1.78), 5, 36); await say(L + ("y" if c == 0 else "n"), .5); shot(rel(p, f, .5, H, 1.5), up(p, H - .03), rel(p, f, .3, H, 1.1), up(p, H), 8, 31)
	if c == 0: y.play("channel", .8, .3); props.append(Fx.beam(up(p, 1.4), up(p + f * 3.2, 1.4), Fx.SOUL, .16, 4.0)); await say(L + "r", .3); g.fade("dissolve", 0.0, 1.0, 1.8); Sfx.ui("devour"); Fx.soul(up(p, 1.2), 60); await wait(2.0)
	else: await say(L + "x", .6); g.fade("dissolve", 0.0, 1.0, 2.6); Fx.burst(up(p, 1), {"n": 60, "col": Color(1, .85, .6), "speed": 1.2, "size": .16, "grav": 1.4, "life": 2.4, "r": .5, "turb": 1.2}); await wait(2.4)
	Game.put("six%d" % i, 1 if c == 0 else 2); await close(); main.deep.air(); main.deep.done(); Game.gain(200 + 60 * Game.level)
	if c == 0: Game.flags["drunk"] = int(Game.flags.get("drunk", 0)) + 1; Game.points += 1; Game.toast.emit("+1 skill point", "soul"); for u in Field.allies(): u.refresh()
	else: Game.flags["heard"] = int(Game.flags.get("heard", 0)) + 1; Game.give(S[5])
	Game.changed.emit(); voice("sx_drink" if c == 0 else "sx_hear"); Game.save_game()
	if main.legend.tally("six") == 6: main.hud.hint("All six barrows are open. There is a seventh grave, behind your own crypt.", 14)

func seventh(p: Vector3) -> void:
	## she likes to be ready
	pending_ = true; await gfade(1, .5); open(); Sfx.play_music("dread", 1.0); main.deep.air(); var f := Vector3.BACK; var y := me(p + f * 1.2, p - f * 2); lamp(p + Vector3(-1.5, 2.8, 2.4), Color(.65, .5, 1), 2.4, 9)
	shot(rel(p, f, 2.8, 2.6, 6.0), up(p - f, 1.6), rel(p, f, 1.9, 2.0, 4.4), up(p - f, 1.8), 7, 40); gfade(0, 1.2); await wait(1.0); await say("sv1", 1.0); var m := actor("mother", p + f * 7.5, p, "float_idle"); m.scale = Vector3.ONE * 1.5; m.param("soul", Color(.72, .45, 1)); m.fade("dissolve", 1.0, 0.0, 2.0)
	shot(rel(p, f, .7, 1.7, -1.2), up(p + f * 7.5, 2.4), rel(p, f, .5, 1.72, -.8), up(p + f * 7.5, 2.5), 8, 38); await say("sv2", .6); face(y, p + f * 8); shot(rel(p, f, -.6, 1.7, 3.6), up(p + f * 1.2, 1.75), rel(p, f, -.5, 1.7, 3.1), up(p + f * 1.2, 1.78), 6, 32); await say("sv3", .7)
	var hm := hy(m); shot(rel(p, f, .5, hm - .1, 4.7), up(p + f * 7.5, hm - .12), rel(p, f, .3, hm - .05, 5.3), up(p + f * 7.5, hm - .08), 7, 34); await say("sv4", .9); shot(rel(p, f, .4, 1.72, 2.9), up(p + f * 1.2, 1.76), rel(p, f, .3, 1.74, 2.5), up(p + f * 1.2, 1.78), 5, 28); await say("sv5", .8); shot(rel(p, f, -1.9, 1.6, -2.2), up(p + f * 5, 2.2), rel(p, f, -2.6, 2.0, -3.2), up(p + f * 5, 2.3), 6, 44); await say("sv6", .6); m.fade("dissolve", 0.0, 1.0, 1.6); await wait(1.6)
	Game.put("seventh"); await close(); main.deep.air(); main.deep.done(); Game.give("re11"); Game.points += 2; Game.toast.emit("+2 skill points", "soul"); if int(Game.flags.get("heard", 0)) >= 3: Game.toast.emit("You know what she is. She will be weaker for it", "soul")
	Game.changed.emit(); Game.save_game()

func titan() -> void:
	await gfade(1, .4); open(); Sfx.play_music("dread", 1); var p: Vector3 = main.where("titan"); var f := Vector3(-.7, 0, .7); var y := me(p + f * 9, p); shot(rel(p, f, 3, 1.2, 14), up(p, 5), rel(p, f, 2, 1.4, 12), up(p, 5), 6, 50); gfade(0, .7); await wait(.6); y.play("raise", .6); await say("q2", .2); Sfx.ui("quake", 5); Fx.shake(1.0); Fx.sigil(p, 14, 1.4, 4); Fx.pillar(p, Fx.SOUL, 40, 5, 4); main.hud.flash(.5); main.titan_bones(false); for i in 14: Fx.bone(p + Vector3(randf_range(-7, 7), randf_range(1, 9), randf_range(-8, 8)), 22); Fx.soul(p + Vector3(randf_range(-6, 6), randf_range(0, 6), randf_range(-6, 6)), 20)
	var c := actor("colossus", p, p + f * 20, "rise_prone"); c.scale = Vector3.ONE * 5.2; c.play("rise_prone", .5, 0); shot(rel(p, f, 13, 1.0, 13), up(p, 3), rel(p, f, 15, 1.4, 16), up(p, 7.5), 7, 55); for i in 6: Fx.dust(p + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)), 4, 24)
	await wait(6.6); c.play("roar", .5, .3); Sfx.ui("monster", 6, .6); Fx.shake(1.0); shot(rel(p, f, -2, 1.7, 13), up(p, 8), rel(p, f, -2.4, 1.7, 14.5), up(p, 8.6), 4, 58); await wait(3.6); Game.put("titan_done"); Game.skills["titan"] = 1; if not "titan" in Game.bar: var i := Game.bar.find(""); Game.bar[i if i >= 0 else 4] = "titan"
	await close(); main.taint(p, 120, 24); Game.gain(3500); Game.give("re6"); main.hud.hint("Call the Titan is now on your bar. It walks for 45 seconds. Drag any ability onto a slot in the Skills page.", 12); Game.changed.emit()

func cassian_intro() -> void:
	await gfade(1, .6); open(); Sfx.play_music("sad", 1); var b: Vector3 = main.where("cassian"); var f: Vector3 = main.wdir(); var t := actor("cassian", b, b + f * 9, "idle_heavy", "dawnblade"); var y := me(b + f * 14, b); var tb := actor("tobias", rel(b, f, 2.2, 0, 15.5), b, "idle", "shovel", "lantern", 1.0); walk(y, b + f * 7.5, 5, "walk", 1.05); walk(tb, rel(b, f, 2.4, 0, 8.6), 5, "walk", 1.0); shot(rel(b, f, 6, 7, 20), up(b, 8), rel(b, f, 4, 2.4, 13), up(b, 3), 6, 46); gfade(0, 1.2); await wait(5); y.play("idle_staff", 1, .3); tb.play("idle", .8, .3); var H := hy(t)
	shot(rel(b, f, .9, H, 2.7), up(b, H - .04), rel(b, f, .7, H, 2.1), up(b, H - .02), 9, 32); t.play("talk1", .9, .3); await say("z1", .6); shot(rel(b, f, -.9, 1.6, 5), up(b + f * 7.5, 1.72), rel(b, f, -.8, 1.64, 5.4), up(b + f * 7.5, 1.74), 4, 32); await say("z2", .6); shot(rel(b, f, -.7, H, 2.3), up(b, H - .03), rel(b, f, -.6, H, 1.9), up(b, H - .02), 6, 30); await say("z3", 1.0); t.play("idle_heavy", 1, .4); walk(tb, rel(b, f, 1.6, 0, 6.0), 2.2, "walk", .9); await wait(1.0); shot(rel(b, f, .55, H, 1.7), up(b, H - .02), rel(b, f, .5, H, 1.45), up(b, H - .01), 5, 27); await wait(.8); await say("z4", 1.1); tb.play("idle", .8, .3); face(tb, b); shot(rel(b, f, 1.0, 1.55, 4.0), up(tb.global_position, 1.58), rel(b, f, 1.1, 1.57, 4.4), up(tb.global_position, 1.6), 7, 30); await say("z5", 1.2); Sfx.play_music("", .5); shot(rel(b, f, .3, H, 1.5), up(b, H - .02), rel(b, f, .2, H, 1.15), up(b, H), 5, 28); t.play("talk_angry", 1.2, .2); await say("z6", .1); t.play("roar", .9, .2); Fx.pillar(b, Fx.HOLY, 24, 2.4, 2); Fx.light(up(b, 3), Fx.HOLY, 12, 1.6, 26); Sfx.ui("holy", 5); Fx.shake(.8); main.hud.flash(.8); shot(rel(b, f, -4, .7, 6), up(b, 2.4), rel(b, f, -5, .9, 7.5), up(b, 3), 2.5, 52); await wait(2.2); await close()

func cassian_outro(u: Unit) -> void:
	await gfade(1, .8); open(); Sfx.play_music("sad", 1); var b: Vector3 = main.where("cassian"); var f: Vector3 = main.wdir(); u.vanish(); u.visible = false; Field.corpses.erase(u); var t := actor("cassian", b, b + f * 5, "knees_idle"); var y := me(b + f * 3.4, b); var tb := actor("tobias", rel(b, f, 1.3, 0, .9), b, "kneel_idle", "", "lantern", 1.0); shot(rel(b, f, 2.8, 1.3, 3.2), up(b, 1.1), rel(b, f, 2.2, 1.2, 2.6), up(b, 1.15), 8, 36); gfade(0, 1.4); await wait(1.2); shot(rel(b, f, .9, 1.35, 1.9), up(b, 1.36), rel(b, f, .7, 1.38, 1.6), up(b, 1.38), 8, 30); await say("z7", 1.2)
	t.play("death_front", .9, .3); t.anim.seek(1.0, true); await wait(1.6); shot(rel(b, f, -1.4, .6, .2), up(b + f * 3.4, 1.66), rel(b, f, -1.2, .7, .5), up(b + f * 3.4, 1.7), 6, 38); await say("z8", 1.2); y.play("raise", .7, .2); await wait(.8); await say("z9", .3); Sfx.play_music("dead", 1); Sfx.ui("raise", 4); Fx.rise(b); Fx.sigil(b, 5, .8, 3.5, Fx.VOID); Fx.pillar(b, Fx.VOID, 30, 2.4, 3.4); lamp(up(b, 2.0) + f * 1.5, Fx.VOID, 1.6, 10); t.param("soul", Color(.72, .4, 1)); t.fade("undeath", 0.0, 1.0, 3.0); t.play("rise_prone", .65, .1); tb.play("idle", .8, .8); shot(rel(b, f, 2.4, .5, 2.4), up(b, .6), rel(b, f, 1.8, 1.5, 3.0), up(b, 1.6), 5.4, 42); await wait(5.2); t.hold("dreadblade", "R"); t.play("idle_heavy", .85, .5); face(t, tb.global_position); face(tb, b); await wait(.8); shot(rel(b, f, 1.9, 1.6, 2.4), up(b, 1.85), rel(b, f, 1.7, 1.62, 2.1), up(b, 1.88), 5, 32); await say("z10", 1.3); shot(rel(b, f, -.4, 1.6, 2.4), up(tb.global_position, 1.58), rel(b, f, -.2, 1.6, 2.2), up(tb.global_position, 1.6), 5, 32); await say("z11", 1.6); await close(); enlist("d_cassian", b)

# ------------------------------------------------------------------ endings
func choice() -> void:
	await gfade(1, .6); open(); Sfx.play_music("dread", 1); main.atmos.override = Atmos.profile(-1); var p: Vector3 = main.where("flame"); var f: Vector3 = main.wdir(); var y := me(p + f * 5, p); var br := Mats.prop("brazier"); add_child(br); props.append(br); br.global_position = main.world.ground(p); br.scale = Vector3.ONE * 2; lamp(up(p, 3), Fx.HOLY, 7, 18); var e := Fx.flame(up(p, 2.0), .9, self); props.append(e)
	var m := actor("mother", p - f * 3.4, p + f * 9, "float_idle"); m.scale = Vector3.ONE * 1.9; m.param("soul", Color(.72, .45, 1)); m.fade("dissolve", 1.0, 0.0, 2.5); shot(rel(p, f, 2.4, 1.4, 9), up(p, 3), rel(p, f, 1.8, 1.5, 7.8), up(p, 3.1), 9, 46); gfade(0, 1); await say("x1", .6); shot(rel(p, f, -1.2, 1.6, 2.4), up(p + f * 5, 1.7), rel(p, f, -1, 1.64, 2.9), up(p + f * 5, 1.74), 5, 34); await say("x2", .6); shot(rel(p, f, .9, 2.4, 1.8), up(p - f * 3.4, 3.5), rel(p, f, .7, 2.5, 1.2), up(p - f * 3.4, 3.6), 7, 40); await say("x3", .6)
	skipping = false; var c: int = await main.menu.choose("What is the night, without you in it?", ["Put out the light. Kneel to her.", "\"The dead kneel to me. So will you.\""])
	if c == 0: Game.put("flame"); Game.put("end_a"); await ending_a(p, f, y, m, e)
	else: shot(rel(p, f, -.6, 1.62, 3.4), up(p + f * 5, 1.72), rel(p, f, -.5, 1.66, 3.8), up(p + f * 5, 1.75), 4, 30); await say("n1", .5); shot(rel(p, f, .5, 2.6, .4), up(p - f * 3.4, 3.6), rel(p, f, .3, 2.7, -.2), up(p - f * 3.4, 3.7), 5, 42); m.play("roar" if false else "wraith_cast", .6); await say("n2", .2); Sfx.ui("banshee", 5); Fx.shake(1); await close(); main.start_boss("mother")

func ending_a(p: Vector3, f: Vector3, y: Puppet, m: Puppet, e: Node3D) -> void:
	Sfx.play_music("ending", 2); shot(rel(p, f, 4, 1.4, 5.5), up(p + f * 2, 2), rel(p, f, 3.4, 1.3, 5), up(p + f * 2, 1.7), 6, 42); y.play("kneel", .6, .3); await wait(1.4); e.queue_free(); for l in props: if l is OmniLight3D: l.create_tween().tween_property(l, "light_energy", .4, 2.0)
	Sfx.ui("blink"); await wait(1.6); y.play("kneel_idle", 1, .3); await say("a1", 1.0); for r in 6: if not Game.has("fallen%d" % r): Game.put("fallen%d" % r); var a := deg_to_rad(main.world.info.regions[r].ang); main.taint(main.world.at(cos(a) * 400, sin(a) * 400), 280, 60)
	var g: Vector3 = main.where("gate"); shot(up(g, 26) + f * 60, up(main.where("cathedral"), 20), up(g, 44) + f * 110, up(main.where("cathedral"), 18), 11, 50); await say("a2", .8); var h: Vector3 = main.where("harrow"); for i in 7: var q := rel(h, Vector3(0, 0, 1), (i - 3) * 3.0, 0, 6 + (i % 2) * 3); actor(["peasant", "woman", "peasant2"][i % 3], q, q + Vector3(1, 0, 3), "dig" if i % 2 else "shamble", "shovel" if i % 2 else "", "", 1.0)
	shot(h + Vector3(9, 2.2, 16), up(h, 1.4), h + Vector3(4, 2.6, 18), up(h, 1.4), 12, 44); await say("a3", 1.4); var s: Vector3 = main.where("grave"); me(s, s + Vector3(0, 0, 9)); shot(s + Vector3(1.2, 1.5, 3.4), up(s, 1.7), s + Vector3(3, 3.2, 9), up(s, 2.4), 9, 40); await wait(2.6); await say("a4", 2.2); await gfade(1, 3); await credits("You gave her the night, and she kept you in it."); await finish()

func ending_b(u: Unit) -> void:
	await gfade(1, .6); open(); Sfx.play_music("ending", 2); var b: Vector3 = main.world.ground(u.global_position); u.vanish(); u.visible = false; Field.corpses.erase(u); var f: Vector3 = main.wdir(); var m := actor("mother", b, b + f * 9, "knees_idle"); m.scale = Vector3.ONE * 1.8; m.param("soul", Color(.72, .45, 1)); var y := me(b + f * 4.4, b); shot(rel(b, f, 1.6, 1.4, 3.0), up(b, 1.9), rel(b, f, 1.2, 1.5, 2.6), up(b, 2), 6, 38); gfade(0, 1); await wait(.6); await say("n3", .9); shot(rel(b, f, -.9, 1.6, 1.4), up(b + f * 4.4, 1.72), rel(b, f, -.7, 1.64, 1.9), up(b + f * 4.4, 1.75), 6, 32); y.play("raise", .6, .3); await say("n4", .3); Sfx.ui("raise", 5); Fx.sigil(b, 7, .8, 3, Fx.VOID); Fx.pillar(b, Fx.SOUL, 40, 3, 3); m.param("soul", Fx.SOUL); m.fade("undeath", 0.0, 1.0, 2.6); shot(rel(b, f, 4, .8, 6), up(b, 2), rel(b, f, 5.5, 1.2, 8), up(b, 2.6), 5, 44); await wait(3.6)
	await gfade(1, 1.6); Game.put("end_b"); Game.put("flame"); for r in 6: if not Game.has("fallen%d" % r): Game.put("fallen%d" % r); var a := deg_to_rad(main.world.info.regions[r].ang); main.taint(main.world.at(cos(a) * 400, sin(a) * 400), 280, 200)
	for a in cast: a.queue_free()
	cast = []; var p: Vector3 = main.where("plaza") - f * 10; main.atmos.override = Atmos.profile(-1); var th := Mats.prop("bone_throne"); add_child(th); props.append(th); th.scale = Vector3.ONE * 1.35; th.global_position = main.world.ground(p); th.rotation.y = atan2(f.x, f.z); y = me(p, p + f * 9, "throne"); y.global_position = th.global_position + Vector3(0, .95, 0) + f * .2; var k := actor("cassian", rel(p, f, 2.6, 0, 2.4), p + f * 30, "idle_heavy", "dreadblade", "", 1.0); k.param("soul", Color(.72, .4, 1)); actor("elowen", rel(p, f, -2.8, 0, 2.2), p + f * 30, "float_idle", "staff_bone", "", 1.0); actor("hale", rel(p, f, -4.8, 0, 3.4), p + f * 30, "idle_heavy", "dreadblade", "", 1.0); actor("bram", rel(p, f, 4.8, 0, 3.4), p + f * 30, "idle_heavy", "axe", "", 1.0); actor("ysolde", rel(p, f, 6.6, 0, 1.4), p + f * 30, "float_idle", "staff_dread", "", 1.0)
	for i in 28: var q := rel(p, f, (i % 7 - 3) * 2.1, 0, 10 + (i / 7) * 2.3); actor(["guard", "peasant", "skeleton", "woman", "knight"][i % 5], q, p, "kneel_idle", "", "", 0.0 if i % 5 == 2 else 1.0)
	shot(rel(p, f, 0, 9, 30), up(p, 3), rel(p, f, 0, 3.4, 15), up(p, 2.6), 15, 44); gfade(0, 2.4); await say("n5", 1.2)
	var s: Vector3 = main.where("start"); actor("tobias", s + Vector3(2, 0, 3), s + Vector3(9, 0, 5), "dig", "shovel", "", 1.0); shot(s + Vector3(6, 1.7, 8.5), up(s + Vector3(2, 0, 3), 1.1), s + Vector3(4.6, 1.5, 7.6), up(s + Vector3(2, 0, 3), 1.1), 11, 40); await say("n6", 1.4); shot(rel(p, f, .9, 2.35, 3.4), up(p, 2.55), rel(p, f, .7, 2.4, 2.9), up(p, 2.6), 7, 34); await say("n7", 1.6); shot(rel(p, f, 1.6, 1.85, 5.0), up(k.global_position, 1.86), rel(p, f, 1.9, 1.88, 4.4), up(k.global_position, 1.9), 7, 28); await say("n8", 2.6); main.hud.black.color.a = 1.0; Sfx.play_music("", .4); await wait(2.0); await credits("You ate the night, and sat down in its place."); await finish()

func credits(t: String) -> void:
	skipping = false; Sfx.play_music("title", 2); await main.menu.credits(t)
func finish() -> void:
	Game.step = Quest.STEPS.size() - 1; Game.player.global_position = main.world.ground(main.where("plaza")); main.boss_live = ""; await close(false); Field.muster(Game.player.global_position); main.hud.fade(0, 2); Game.save_game(); main.hud.hint("The story is over, but the world is still yours. Free roam continues: shrines, chests, the Titan, and anyone still breathing.", 14)

# ------------------------------------------------------------------ the seven shores
func risers(p: Vector3, f: Vector3, n: int) -> void:
	## the drowned, coming up out of the water one row at a time
	for i in n:
		var a := actor(["woman", "peasant", "peasant2", "priest"][i % 4], rel(p, f, (i % 6 - 2.5) * 2.1 + (i / 6) * .8, 0, 6.5 + (i / 6) * 3.2), p, "idle_zombie", "", "", 1.0); a.param("dye", Color(.5, .72, .78)); a.param("rim", Color(.3, .7, 1, .25)); var y := a.global_position.y; a.global_position.y = y - 2.1
		create_tween().tween_property(a, "global_position:y", y, 2.6 + randf()).set_delay(.4 + (i / 6) * .7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE); Fx.ring(Vector3(a.global_position.x, .06, a.global_position.z), 1.8, Color(.4, .6, .7), 2.0)
func weir() -> void:
	var S: Shore = main.shore; await gfade(1, .5); open(); Sfx.play_music("sad", 1.2); var u := S.dir("weir"); var b := S.spot("weir", -3, 7); var y := me(b - u * 1.9 + Vector3(u.z, 0, -u.x) * .5, b)
	shot(rel(b, u, 7.5, 1.6, 7), up(b, 1.7), rel(b, u, 5.6, 1.5, 5.2), up(b, 1.8), 9, 46); gfade(0, 1.0); await wait(.8); await say("wr1", .7)
	shot(rel(b, u, 1.1, 1.9, 1.7), up(y.global_position, 1.7), rel(b, u, .9, 1.9, 1.4), up(y.global_position, 1.74), 6, 34); await say("wr2", .6)
	shot(rel(b, u, 1.9, 1.9, -5.2), up(b + u * 8, 1.4), rel(b, u, 1.5, 1.9, -4.4), up(b + u * 9, 1.2), 9, 48); await say("wr3", .5); y.play("slash3", .55, .2); await wait(.8)
	for i in 3: Sfx.ui("bell", 5); Fx.shake(.12); Fx.ring(b + Vector3(0, .6, 0), 5.0 + i * 3.0, Color(.5, .7, .8), 1.6); await wait(1.35)
	risers(b, u, 18); shot(rel(b, u, 0, 1.0, 1.2), up(b + u * 10, .9), rel(b, u, 0, 1.7, -2.4), up(b + u * 10, 1.0), 7, 46); await wait(4.6); await say("wr4", .9); await close()
	main.taint(main.where("weir"), 66, 14); S.finish("weir"); Game.give("st9")
	for i in 3: if Game.used() < Game.command(): var e := {"kind": "drowned", "src": ["woman", "peasant", "peasant2"][i], "name": Data.person("peasant").name, "epi": "was in the churchyard at Low Weir", "lv": 0, "kills": 0, "id": Game.next_id}; Game.next_id += 1; Game.roster.append(e); var d := Field.conscript(e, b - u * (3 + i)); Game.raised += 1; Field.raised.emit(d)
	Game.changed.emit(); main.hud.hint("Anybody who would have come up as a zombie now comes up Drowned, if you raise them within sight of the lake. Cold hands: whoever they catch is slowed.", 13)

func last_words(k: String, u: Unit, lines: Array) -> void:
	## the end of somebody who was never going to be yours. lines: [id, 0 them 1 you 2 nobody in sight]
	await gfade(1, .6); open(); Sfx.play_music("sad", 1.2); var b := stage(main.world.ground(u.global_position), 2.2); var f: Vector3 = Game.player.global_position - b; f.y = 0; f = f.normalized() if f.length() > .5 else Vector3.BACK; u.vanish(); u.visible = false; Field.corpses.erase(u)
	var t := actor(k, b, b + f * 5, "knees_idle"); me(b + f * 3.1, b); lamp(up(b, 2.3) + f * 1.6 + Vector3(f.z, 0, -f.x) * 1.8, Color(1, .82, .62), 1.8, 7); shot(rel(b, f, 1.5, .8, 1.7), up(b, 1.12), rel(b, f, 1.1, .95, 1.45), up(b, 1.16), 8, 38); gfade(0, 1); await wait(.8)
	for q in lines:
		match q[1]:
			0: shot(rel(b, f, .7, 1.12, 1.75), up(b, 1.14), rel(b, f, .55, 1.14, 1.45), up(b, 1.16), 7, 33)
			1: shot(rel(b, f, -.8, .95, -1.0), up(b + f * 3.1, 1.66), rel(b, f, -.65, 1.0, -.8), up(b + f * 3.1, 1.7), 6, 38)
			2: t.play("death_front", .9, .3); shot(rel(b, f, 4.5, 2.2, 6), up(b, .8), rel(b, f, 6, 3.6, 8.5), up(b, .8), 9, 44); await wait(1.5)
		await say(q[0], .7)
	await wait(.4)
func fair_end(u: Unit) -> void:
	await last_words("nan", u, [["fb1", 0], ["fb2", 1], ["fb3", 0], ["fb4", 2]]); await close(); Field.ring = Vector3.INF; var S: Shore = main.shore; S.disperse(); S.finish("fair", 1.3); Game.give("ch10"); var p: Vector3 = main.where("nan"); Fx.rise(p); Sfx.at("raise", p, 2); S.serve("b_nan", "Nan Oxley", "lost once", "swift", p); main.taint(p, 40)

func reeve() -> void:
	var S: Shore = main.shore; await gfade(1, .4); open(); Sfx.play_music("dread", .8); var b := S.spot("sawyer", -13, 0); var f := -S.dir("sawyer"); var y := me(b + f * 8, b); for i in 4: actor(["guard", "archer", "archer", "guard"][i], rel(b, f, [-2.2, -1.1, 1.3, 2.3][i], 0, -1.6), y.global_position, "idle_guard", ["sword", "", "", "sword"][i], ["shield", "bow", "bow", "shield"][i])
	var t := actor("guard", b, y.global_position, "idle_guard", "sword"); t.scale = Vector3.ONE * 1.12; shot(rel(b, f, -3.2, 1.3, 9.5), up(b, 1.5), rel(b, f, -2.4, 1.4, 8), up(b, 1.55), 6, 42); gfade(0, .6); await wait(.5); t.play("talk_angry", 1, .3); await say("rv1", .5)
	shot(rel(b, f, -.9, 1.62, 5.4), up(b + f * 8, 1.72), rel(b, f, -.7, 1.66, 6), up(b + f * 8, 1.75), 4, 32); await say("rv2", .6); var H := hy(t); shot(rel(b, f, .8, H, 2.4), up(b, H), rel(b, f, .6, H, 1.9), up(b, H), 6, 32); t.play("talk2", .8, .3); await say("rv3", 1.0); await close()

func captain_end(u: Unit) -> void:
	## the ice goes out
	await last_words("captain", u, [["hb1", 0], ["hb2", 1], ["hb3", 0]]); var S: Shore = main.shore; var c := S.spot("harbour", 6, 18); var v := S.dir("harbour")
	Sfx.ui("ice", 5); Sfx.ui("ward_break", 0); Fx.shake(.8); shot(rel(c, v, -17, 3.2, -15), up(c, 5), rel(c, v, -14, 2.4, -13), up(c, 6), 7, 52)
	for i in 6: Fx.burst(rel(c, v, (i - 2.5) * 5, .3, randf_range(-5, 5)), {"n": 34, "col": Color(.7, .9, 1), "col2": Color(.4, .6, .8), "speed": 8.0, "size": .26, "grav": -10.0, "chunk": true, "add": false, "life": 1.3}); await wait(.28)
	for n in main.world.nodes.get("halcyon", []): n.visible = false
	var b := Mats.prop("halcyon_dead"); main.add_child(b); props.append(b); var at: Transform3D = Transform3D(Basis(Vector3.UP, atan2(v.x, v.z) + 1.29), c + Vector3(0, -5.0, 0)); b.global_transform = at; lamp(up(c, 7) + v * 6, Fx.SOUL, 5, 34); main.hud.flash(.4); create_tween().tween_property(b, "global_position:y", c.y + .15, 3.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK); Fx.soul(up(c, 3), 60); await wait(2.6); await say("hb4", .6)
	var t := actor("captain", c - v * 9, c - v * 20, "idle_staff", "harpoon", "", 1.0); t.param("rim", Fx.rim(.3)); var q := t.global_position; var H := hy(t); shot(rel(q, -v, .8, H, 2.6), up(q, H), rel(q, -v, .6, H, 2.0), up(q, H), 5, 32); await say("hb5", 1.1); await close()
	main.world.remove("halcyon"); Game.give("re12"); main.taint(main.where("harbour"), 60); S.finish("harbour", 1.4); S.place_ship(); main.hud.hint("The Halcyon is yours. Go to the end of any landing on the lake and call her. She will take you to every shore whose ward is broken.", 13)

func sail(from: int, to: int, ev := []) -> int:
	## across the water, with the dead at the ropes
	await gfade(1, .5); open(); Sfx.play_music("sea", 1.5); var S: Shore = main.shore; if S.ship: S.ship.visible = false
	var A: Vector3 = S.mooring(from).origin; var B: Vector3 = S.mooring(to).origin; var h := (B - A); h.y = 0; h = h.normalized(); var mid := (A + B) * .5; mid.y = 0; if from == 6 or to == 6: mid = (A if to == 6 else B).normalized() * 104.0
	elif mid.length() < 92.0: mid = (mid.normalized() if mid.length() > 4 else Vector3(-h.z, 0, h.x)) * 92.0
	var boat := Node3D.new(); main.add_child(boat); props.append(boat); boat.add_child(Mats.prop("halcyon_dead")); main.lake.dress(boat); boat.global_transform = Transform3D(Basis(Vector3.UP, atan2(h.x, h.z)), mid - h * 16 + Vector3(0, -.3, 0)); var y: Puppet
	for q in [["necromancer", Vector3(.2, 1.75, 9.2), 0.0, "idle_staff"], ["captain", Vector3(.0, 1.95, -7.2), 0.0, "idle_staff"], ["skeleton", Vector3(-2.0, 1.62, 3.0), 1.4, "idle_guard"], ["skeleton", Vector3(1.9, 1.62, -1.5), -1.2, "idle"], ["skeleton_archer", Vector3(-1.5, 1.6, -3.5), 2.0, "idle"]]:
		var a := Puppet.new(); boat.add_child(a); a.setup(q[0], Data.ITEMS[Game.worn.staff].m if q[0] == "necromancer" else ("harpoon" if q[0] == "captain" else "")); a.position = q[1]; a.rotation.y = q[2]; a.play(q[3], randf_range(.85, 1.1)); if q[0] == "necromancer": y = a; a.adorn(Data.growth(Game.level)); a.param("dye", Data.ITEMS[Game.worn.shroud].get("dye", Color(1, 1, 1)))
		if q[0] == "captain": a.param("undeath", 1.0); a.param("rim", Fx.rim(.3))
	for l in [[Vector3(0, 6.5, -9), 3.0], [Vector3(0, 5, 6), 1.6]]: var o := OmniLight3D.new(); o.light_color = Fx.SOUL; o.light_energy = l[1]; o.omni_range = 16; o.position = l[0]; boat.add_child(o)
	var T := 12.0; var bob := create_tween(); bob.tween_method(func(k: float): if is_instance_valid(boat): boat.global_position = mid + h * lerpf(-16, 18, k) + Vector3(0, -.3 + sin(k * 9.0) * .13, 0); boat.rotation.z = sin(k * 7.0) * .024, 0.0, 1.0, T); var r := Vector3(h.z, 0, -h.x); if r.dot(mid) > 0: r = -r
	shot(mid + r * -23 + h * 15 + Vector3(0, 2.2, 0), mid - h * 8 + Vector3(0, 6, 0), mid + r * -20 + h * 17 + Vector3(0, 2.8, 0), mid + h * 2 + Vector3(0, 6, 0), 5.6, 52); gfade(0, 1.0); Sfx.ui("bell", -4); await wait(1.2); await say("sa3" if to == 6 else ["sa1", "sa2"].pick_random(), .4); await wait(2.4)
	if not skipping: if tw: tw.kill()
	if not skipping and is_instance_valid(y):
		cam.reparent(boat); cam.fov = 58; cam.position = Vector3(1.9, 4.3, 4.6); cam.look_at(boat.to_global(Vector3(0, 3.6, 16))); var ct := create_tween(); ct.tween_property(cam, "position", Vector3(1.2, 4.1, 5.8), 5.0); await wait(4.4 if ev.is_empty() else 1.6)
	var c := -1
	if not ev.is_empty(): await say(ev[1][2], .3); main.hud.sub_box.visible = false; c = clampi(await main.menu.choose(ev[1][0], ev[1][1]), 0, 1)
	await gfade(1, .5); bob.kill(); if cam.get_parent() != self: cam.reparent(self)
	await close(); return c

func kings() -> void:
	var S: Shore = main.shore; await gfade(1, .5); open(); Sfx.play_music("sad", 1.4); var b := S.spot("kings", 0, -9.5); var f := S.dir("kings"); var y := me(b + f * 3.6, b); var q := actor("queen", b, b + f * 5, "idle"); lamp(up(b, 2.6) + f * 1.8 + Vector3(f.z, 0, -f.x) * 1.6, Color(1, .86, .62), 2.0, 9); var H := hy(q)
	shot(rel(b, f, 4.8, 1.5, 9), up(b, 2.4), rel(b, f, 3.2, 1.6, 7), up(b, 2.0), 9, 46); gfade(0, 1.0); await wait(.6); q.play("talk1", .7, .4); await say("kg1", .6); shot(rel(b, f, -.8, 1.6, .5), up(b + f * 3.6, 1.72), rel(b, f, -.65, 1.62, .8), up(b + f * 3.6, 1.75), 5, 36); await say("kg2", .6)
	shot(rel(b, f, .75, H, 2.1), up(b, H - .04), rel(b, f, .55, H, 1.65), up(b, H - .02), 13, 32); q.play("talk2", .7, .4); await say("kg3", .7); var w := rel(b, f, -11, 0, 2); shot(up(w, 2.2) + f * 5, up(w - f * 4, 1.4), up(w, 2.0) + f * 3, up(w - f * 5, 1.2), 11, 44); await say("kg4", .7); main.hud.sub_box.visible = false
	var c: int = clampi(await main.menu.choose("Which of them will you wake?", Data.KINGS.map(func(k): return "%s.   %s" % [k[1], k[4]])), 0, 2); skipping = fast; y.play("raise", .8, .3); shot(rel(b, f, -2.2, 1.1, 6.4), up(b + f * 3.6, 1.6), rel(b, f, -1.8, 1.2, 5.8), up(b + f * 3.6, 1.7), 4, 40); Sfx.ui("raise", 2); Fx.shake(.4); Fx.sigil(b + f * 3.6, 3, .5, 1.4); await wait(1.8)
	q.play("talk1", .7, .4); shot(rel(b, f, -.6, H, 1.75), up(b, H - .04), rel(b, f, -.5, H, 1.45), up(b, H - .02), 8, 30); await say("kg5", .7); shot(rel(b, f, -.8, 1.6, .5), up(b + f * 3.6, 1.72), rel(b, f, -.65, 1.62, .8), up(b + f * 3.6, 1.75), 4, 34); await say("kg6", .5); shot(rel(b, f, .5, H, 1.5), up(b, H - .03), rel(b, f, 2.2, H + .9, 5.2), up(b, H - .3), 7, 34); await say("kg7", 1.2); await close(); S.crowned(c)

func mercy(k: String) -> void:
	## she throws, and you get to watch all of it
	var S: Shore = main.shore; await gfade(1, .4); open(); Sfx.play_music("dread", 1); var o := S.spot("engine", 0, 2); var b := Basis(Vector3.UP, S.yaw("engine")); var tg: Vector3 = main.where(k); var y := me(o + b * Vector3(5.6, 0, 5.0), o)
	shot(o + b * Vector3(13, 2.4, 13), up(o, 5), o + b * Vector3(10.5, 2.0, 11), up(o, 5.4), 9, 50); gfade(0, .6); if not S.done("engine"): await wait(.6); await say("en1", .5); await say("en2", .4); await say("en3", .5)
	y.play("command", .8, .2); await wait(.7); shot(o + b * Vector3(7.5, 1.0, 9.5), up(o, 6), o + b * Vector3(7.8, 1.0, 10), up(o, 9), 1.6, 58); Sfx.ui("swing", 4); var t2 := create_tween(); t2.tween_method(S._cock, 0.0, 1.0, .75).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); await wait(.6); Sfx.ui("slam", 2); Fx.shake(.5); Fx.dust(o, 3, 20); S.ball.visible = false
	var from := up(o, 14.0); var m := Mats.prop("boulder"); main.add_child(m); props.append(m); m.scale = Vector3.ONE * 1.6; var fl := Fx.flame(from, .9, m); fl.position = Vector3.ZERO; var L := OmniLight3D.new(); L.light_color = Color(1, .5, .2); L.light_energy = 6; L.omni_range = 20; m.add_child(L); var d := tg - from; d.y = 0; d = d.normalized()
	var at := func(q: float) -> Vector3: return from.lerp(tg, q) + Vector3(0, sin(q * PI) * 46.0, 0)
	if not skipping:
		if tw: tw.kill()
		cam.fov = 56; Sfx.ui("dash", 2); var fly := create_tween(); fly.tween_method(func(q: float): if is_instance_valid(m): var p: Vector3 = at.call(q); m.global_position = p; m.rotation.x = q * 14.0; var c := lift(p - d * 13.0 + Vector3(0, 4.5, 0) + Vector3(d.z, 0, -d.x) * 3.0); cam.look_at_from_position(c, p.lerp(tg, .35)), 0.0, .9, 3.3); await wait(3.3)
	m.visible = false; var e := Vector3(-d.z, 0, d.x); shot(up(tg + d * 13 + e * 7, 2.0), up(tg, 2.4), up(tg + d * 14.5 + e * 8, 2.6), up(tg, 2.6), 5, 50); for i in 5: actor(["guard", "knight", "archer", "guard", "priest"][i], tg + Vector3(sin(i * 1.25) * 3.2, 0, cos(i * 1.25) * 3.2), tg - d * 9, ["idle_guard", "idle", "cower", "cower", "idle"][i])
	await wait(.7); main.hud.flash(.5); Fx.shake(1.0); Sfx.ui("explode", 6); Sfx.ui("slam", 5); for i in 4: Fx.flame(tg + Vector3(sin(i * 1.6) * 2.4, .2, cos(i * 1.6) * 2.4), 1.6, main, "state")
	Fx.dust(tg, 5, 40); Fx.burst(up(tg, .5), {"n": 60, "col": Color(1, .55, .2), "col2": Color(.9, .2, .05), "speed": 14.0, "size": .5, "grav": -12.0, "life": 1.2}); for a in cast: if is_instance_valid(a) and a != y and a.global_position.distance_to(tg) < 8: a.play("death_back" if randf() < .5 else "death_front", 1.2, .1, true)
	await wait(1.4); if not Game.has("merc_said"): Game.put("merc_said"); await say("en4", .6)
	else: await wait(.8)
	await close(); S.smash(k); S._cock(0.0); S.ball.visible = true

func last_lamp() -> void:
	## the first of the raised, and the only light left
	var S: Shore = main.shore; await gfade(1, .6); open(); Sfx.play_music("lamp", 1.4); var b := S.spot("isle", 0, 5.4); var f := S.dir("isle"); var y := me(b + f * 7.5, b); walk(y, b + f * 3.3, 3.6, "walk", .95); var t := actor("wren", b, b + f * 5, "idle", "", "", .0); t.param("soul", Color(1, .8, .45)); lamp(up(b, 1.9) + f * 1.7 + Vector3(f.z, 0, -f.x) * 1.7, Color(1, .82, .56), 1.7, 8)
	shot(rel(b, f, 7, 1.3, 13), up(b, 9), rel(b, f, 5, 1.4, 10), up(b, 3.5), 6, 50); gfade(0, 1.0); await wait(2.4); await say("lm1", .5); y.play("idle_staff", 1, .3); var H := hy(t); var them := func(s: float, z := 1.9, d := 9.0) -> void: shot(rel(b, f, .7 * s, H, z), up(b, H - .03), rel(b, f, .55 * s, H, z - .4), up(b, H), d, 33)
	var you := func(d := 5.0) -> void: shot(rel(b, f, -.85, 1.6, .5), up(b + f * 3.3, 1.72), rel(b, f, -.7, 1.62, .8), up(b + f * 3.3, 1.75), d, 35)
	you.call(); await say("lm2", .5); them.call(1.0); t.play("talk1", .8, .4); await say("lm3", .5); if "ch0" in Game.bag: them.call(-1.0, 1.7, 6.0); await say("lms", .9)
	you.call(); await say("lm4", .6); them.call(1.0, 2.3, 13.0); t.play("talk2", .7, .4); await say("lm5", .7); shot(rel(b, f, 4.5, 1.6, 6.5), up(b + f * 1.4, 1.5), rel(b, f, 3.4, 1.6, 5.4), up(b + f * 1.2, 1.55), 12, 40); t.play("talk1", .7, .4); await say("lm6", .8)
	you.call(); await say("lm7", .7); them.call(-1.0, 1.7, 9.0); t.play("idle", .7, .6); await say("lm8", 1.0); main.hud.sub_box.visible = false
	var c: int = await main.menu.choose("The last lamp in the world.", ["Put it out.   (the Long Night is whole, and Wren may rest)", "Leave it burning.   (Wren's Lantern, and the Mother cannot see past it)"]); skipping = fast
	if c == 0:
		them.call(1.0, 1.6, 8.0); await say("lo1", .8); you.call(3.0); y.play("raise", .7, .3); await wait(1.5); Sfx.ui("ward_break", -4); S.douse(); main.hud.flash(.25); main.atmos.override = Atmos.profile(6, {"top": Color(.012, .02, .055), "hor": Color(.06, .085, .17), "st": 2.2, "cov": .04, "au": .12, "fd": .0016, "di": .5, "e": .8}); Sfx.play_music("ending", 2.0)
		face(t, b + f * 20); t.play("idle", .6, .5); face(y, b + f * 40, 1.4); shot(rel(b, f, 1.5, 1.2, -1.3), up(b + f * 6, 2.4), rel(b, f, 1.7, .8, -1.5), up(b + f * 6, 5.6), 8, 62); await wait(4.2); await say("lo2", 1.6); shot(rel(b, f, -.6, H, 1.7), up(b, H + .02), rel(b, f, -.8, H + .1, 2.4), up(b, H), 7, 34); t.fade("dissolve", 0.0, 1.0, 3.0); Fx.burst(up(b, 1), {"n": 70, "col": Color(1, .85, .6), "speed": 1.2, "size": .16, "grav": 1.4, "life": 2.6, "r": .5, "turb": 1.2}); await wait(3.0)
		shot(rel(b, f, 0, 2.0, 9), up(b + f * 3.3, 1.8), rel(b, f, 0, 3.2, 15), up(b, 5), 7, 48); main.taint(main.where("isle"), 78, 12); await say("lo3", 1.0)
	else:
		you.call(3.0); await say("ll1", .5); them.call(1.0, 1.8, 4.0); await say("ll2", .5); you.call(5.0); await say("ll3", .8); them.call(-1.0, 1.7, 7.0); t.play("talk1", .8, .4); await say("ll4", .9); shot(rel(b, f, 6, 1.8, 10), up(b, 5), rel(b, f, 9, 2.6, 16), up(b, 16), 6, 50); await wait(2.6)
	Game.put("isle_kept", c == 1); await close(); S.finish("isle", 2.0); Game.give("re14" if c == 0 else "ch12"); Game.points += 1; Game.toast.emit("+1 skill point", "soul"); Game.changed.emit(); if S.tally() == 7: main.hud.hint("Every shore of the lake is yours.", 8)
func company(n: int, q: Vector3) -> void:
	## three people on the road, who have clearly talked about who goes first
	on = true; await gfade(1, .4); open(); Sfx.play_music("dread", .8); var b := stage(q, 2.6); var f: Vector3 = Game.player.global_position - b; f.y = 0; f = f.normalized() if f.length() > 1 else Vector3.BACK; var y := me(b + f * 7.5, b); var T := []
	for i in 3: var c: Array = Notice.COMPANY[i]; var d: Dictionary = Data.UNITS[c[1]]; T.append(actor(d.m, rel(b, f, (i - 1) * 1.9, 0, -absf(i - 1) * .7), b + f * 8, ["idle_guard", "idle_staff", "idle"][i], d.get("w", "")));
	T[0].add_child(Notice.wick())
	var h := Puppet.new(); add_child(h); cast.append(h); h.setup("warhorse"); h.global_position = main.world.ground(rel(b, f, 3.9, 0, -2.2)); h.rotation.y = atan2(f.x, f.z) + .5; h.play("idle", .9); h.param("livery", Color(.7, .85, 1.2))
	var them := func(i: int, t := 6.0) -> void: var H := hy(T[i]); var o: Vector3 = T[i].global_position; T[i].play("talk1", .95, .3); shot(rel(o, f, .7, H + .02, 2.4), up(o, H), rel(o, f, .5, H + .02, 1.9), up(o, H), t, 33)
	var you := func(t := 4.0) -> void: var o: Vector3 = y.global_position; shot(rel(o, -f, .8, 1.62, 2.7), up(o, 1.72), rel(o, -f, .6, 1.68, 2.2), up(o, 1.76), t, 34)
	shot(rel(b, f, -4.2, 1.1, 10.5), up(b, 1.5), rel(b, f, -3.0, 1.3, 8.6), up(b, 1.5), 6, 44); gfade(0, .6); if n == 0: main.hud.banner("Candlewick, Nock and Bray", "Lost things found. Reasonable rates.", "", 3.6)
	await wait(1.6)
	match n:
		0: them.call(0, 9.0); await say("cw1", .5); you.call(); await say("cw2", .5); them.call(1); await say("cw3", .4); them.call(2); await say("cw4", .6)
		1: them.call(0, 7.0); await say("cw6", .7)
		_: them.call(0, 9.0); await say("cw8", .8); you.call(3.0); await say("cw9", .7); them.call(1); await say("cw10", 1.1)
	await close()

# ------------------------------------------------------------------ the ones who stayed
func meet(a: Puppet) -> Dictionary:
	## you, and somebody who is not running
	on = true; await gfade(1, .4); open(); Sfx.play_music("sad", 1.4); var p := a.global_position; var f: Vector3 = Game.player.global_position - p; f.y = 0; f = f.normalized() if f.length() > .3 else Vector3.BACK
	for k in 16:  # stand where there is room to
		var g := f.rotated(Vector3.UP, (k + 1) / 2 * TAU / 16.0 * (1 if k % 2 == 0 else -1)); var q := p + g * 2.9; var v := Vector2(q.x, q.z)
		if main.world.push(v, .5).distance_squared_to(v) < .001 and absf(main.world.h(q.x, q.z) - p.y) < .9: f = g; break
	a.visible = true; a.rotation.y = atan2(f.x, f.z); a.play("idle", .85, .2); var y := me(p + f * 2.9, p); var H := hy(a); shot(rel(p, f, 3.3, 1.9, 5.2), up(p + f * 1.3, minf(H, 1.3)), rel(p, f, 2.6, 1.7, 4.4), up(p + f * 1.2, minf(H, 1.3)), 7, 42); gfade(0, .9); await wait(1.3)
	return {"a": a, "y": y, "p": p, "f": f, "n": 0}
func line(S: Dictionary, id: String) -> void:
	## the camera goes to whoever is speaking, and never sits in the same place twice
	var a: Puppet = S.a; var y: Puppet = S.y; S.n += 1; var side := 1.0 if S.n % 2 == 0 else -1.0
	if Sfx.lines.get(id, {}).get("who", "") == "Morrow": var o := y.global_position; shot(rel(o, -S.f, .7 * side, 1.6, 2.1), up(o, 1.74), rel(o, -S.f, .55 * side, 1.66, 1.75), up(o, 1.77), 5, 34)
	else: var H := hy(a); var o := a.global_position; a.play(["talk1", "talk2"][S.n % 2], .85, .4); shot(rel(o, S.f, .75 * side, H + .04, 2.1), up(o, H - .05), rel(o, S.f, .55 * side, H + .02, 1.6), up(o, H - .03), 8, 33)
	await say(id, .65)
func jar(L: Array) -> void:
	## she has not got a great deal of choice about where she looks
	await gfade(1, .4); open(); var j: Vector3 = main.brew.jar.global_position + Vector3.UP * .3; var B: Basis = Basis(Vector3.UP, main.brew.yaw - .35); gfade(0, .8)
	for i in L.size(): var s := 1.0 if i % 2 == 0 else -1.0; shot(j + B * Vector3(.5 * s, .12, 1.6 - .2 * i), j, j + B * Vector3(.34 * s, .06, 1.15 - .16 * i), j, 8, 34); await say(L[i], .4)
	await close(true)
func stop_and_talk(a: Puppet, low: bool) -> Dictionary:
	## nobody stops for long. If they are sitting down, they stay sitting down
	open(); var p := a.global_position; var f: Vector3 = Game.player.global_position - p; f.y = 0; f = f.normalized() if f.length() > .3 else Vector3.BACK
	if low: f = Vector3(sin(a.rotation.y), 0, cos(a.rotation.y))
	for k in 16:
		var g := f.rotated(Vector3.UP, (k + 1) / 2 * TAU / 16.0 * (1 if k % 2 == 0 else -1)); var q := p + g * 2.2; var v := Vector2(q.x, q.z)
		if main.world.push(v, .35).distance_squared_to(v) < .001: f = g; break
	if not low: a.rotation.y = atan2(f.x, f.z); a.play("lantern" if a.current == "lantern" else "idle", .9, .25)
	var y := actor("stranger", p + f * 2.2, p, "idle"); y.param("rim", Color(1, .85, .6, .08)); var H := hy(a); shot(rel(p, f, 2.5, 1.75, 3.4), up(p + f * .9, minf(H, 1.35)), rel(p, f, 2.1, 1.68, 3.0), up(p + f * .8, minf(H, 1.35)), 6, 40); await wait(.5)
	return {"a": a, "y": y, "p": p, "f": f, "n": 0, "low": low}
func said(S: Dictionary, id: String) -> void:
	if not Sfx.lines.has(id): return
	var a: Puppet = S.a; var y: Puppet = S.y; S.n += 1; var side := 1.0 if S.n % 2 == 0 else -1.0
	if Sfx.lines[id].who == "Morrow": var o := y.global_position; shot(rel(o, -S.f, .7 * side, 1.6, 1.9), up(o, 1.66), rel(o, -S.f, .55 * side, 1.62, 1.6), up(o, 1.68), 5, 34)
	else:
		var H := hy(a); var o := a.global_position; if not S.low and a.current in ["idle", "idle_guard", "talk1", "talk2", "lantern"]: a.play(["talk1", "talk2"][S.n % 2], .9, .35)
		shot(rel(o, S.f, .75 * side, H + .05, 1.95), up(o, H - .05), rel(o, S.f, .55 * side, H + .02, 1.55), up(o, H - .03), 8, 33)
	await say(id, .4)
func tell(t: String) -> void:
	## the parts that nobody says aloud
	if skipping: return
	var s := clampf(t.length() * .05 + 1.4, 2.6, 9.5); main.hud.subtitle("", t, s); await wait(s)
func wide(S: Dictionary) -> void: var p: Vector3 = S.p; shot(rel(p, S.f, 2.9, 1.5, 2.4), up(p, .9), rel(p, S.f, 2.4, 1.2, 2.9), up(p, 1.05), 6, 44)
func hush_() -> void: Sfx.hush(); main.hud.sub_box.visible = false
func homecoming(v: int) -> void:
	## three weeks later, from a little way off
	var V: Village = main.village; open(); var c := V.mid(v); var g := V.gate(v); var f := c - g; f.y = 0; f = f.normalized(); main.hud.fade(0, 2.0); main.hud.subtitle("", "Three weeks later", 3.5)
	shot(up(g - f * 5.0, 5.2), up(g + f * 22.0, 1.6), up(g + f * 7.0, 3.6), up(c, 1.4), 9, 48); if v == 0 or not Game.has("vil_home"): Game.put("vil_home"); await wait(3.0); await say("vm1", .6)
	else: await wait(5.5)
	var n := 0
	for id in V.folk:
		var a: Puppet = V.folk[id].a; if n >= 3 or not a.visible or a.current in ["idle", "sit", "talk1", "talk2"]: continue
		n += 1; var p := a.global_position; var u := Vector3(sin(a.rotation.y), 0, cos(a.rotation.y)); var s := 1.0 if n % 2 else -1.0; shot(rel(p, u, 1.9 * s, 1.5, 2.9), up(p, 1.05), rel(p, u, 1.3 * s, 1.35, 3.1), up(p, 1.1), 4.5, 42); await wait(3.4)
	await close(true)
func answer(q: String, opts: Array, gap := .0) -> int: main.hud.sub_box.visible = false; skipping = false; var c: int = await main.menu.choose(q, opts); skipping = fast; await wait(gap); return c
func part(S: Dictionary, i: int, c: int) -> void:
	## what you do about them
	var a: Puppet = S.a; var y: Puppet = S.y; var L := "st%d" % i; if i == 5 and c == 0: return
	if c == 0 or i == 1:
		await line(S, L + ("y" if c == 0 else "n")); await line(S, L + ("z" if c == 0 else "x")); if i != 1: await wait(.7); return
		var g: Array = [a]; for k in main.stay.d.get("kids", []): g.append(k.a)
		for k in g: var s: Vector3 = k.global_position; var e: Vector3 = s - S.f * 22.0 + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)); k.play("run", .9, .2); k.rotation.y = atan2(e.x - s.x, e.z - s.z); var w: Tween = k.create_tween(); w.tween_method(func(q: float): k.global_position = main.world.ground(s.lerp(e, q)), 0.0, 1.0, 5.0)
		var o := y.global_position; shot(rel(o, -S.f, 1.3, 2.0, -3.4), up(o - S.f * 6, 1.2), rel(o, -S.f, .9, 2.2, -4.2), up(o - S.f * 8, 1.2), 6, 40); await wait(3.4); return
	y.play("raise", .8, .3); await line(S, L + "n"); var p := a.global_position; Sfx.ui("raise", -2); a.play("bound" if a.anim.has_animation("bound") else "idle", .7, .3); Fx.sigil(p, 4, .4, 1.2); Fx.pillar(p, Fx.SOUL, 12, 1.4, 1.4); main.hud.flash(.5); a.param("rim", Fx.rim(.6)); a.fade("undeath", 0.0, 1.0, 1.2); await wait(1.3); await line(S, L + "x"); await wait(.4)
func lay_down(S: Dictionary, e: Dictionary) -> void:
	## one of yours, given back
	var f: Vector3 = S.f; var p: Vector3 = S.p; var o := rel(p, f, 1.8, 0, .4); var d: Dictionary = Data.UNITS[e.kind]; var b := actor(d.m if d.m != "" else Data.UNITS[e.src].m, o, p + f * 3, "idle", d.get("w", ""), "", 1.0); if not d.get("keepbody", false) and d.m != "": b.param("undeath", .0)
	b.param("soul", Fx.SOUL); var a: Puppet = S.a; a.rotation.y = atan2(o.x - p.x, o.z - p.z); shot(rel(p, f, -2.7, 1.5, 2.6), up(o - f * .2, 1.15), rel(p, f, -2.4, 1.5, 2.2), up(o - f * .2, 1.1), 6, 40); await wait(1.2); await say("st5d", .5)
	var y: Vector3 = S.y.global_position; shot(rel(y, -f, .7, 1.6, 2.1), up(y, 1.74), rel(y, -f, .55, 1.66, 1.75), up(y, 1.77), 5, 34); if not skipping: main.hud.subtitle("Morrow", "%s." % e.name, 2.0)
	await wait(2.2); shot(rel(o, f, .9, 1.5, 3.4), up(o, 1.25), rel(o, f, .7, 1.1, 2.7), up(o, .75), 6, 36); b.play("kneel" if b.anim.has_animation("kneel") else "idle", .7, .4); await wait(1.0); Fx.soul(up(o, 1.0), 40); Sfx.ui("holy", -8); b.fade("dissolve", 0.0, 1.0, 2.0); await wait(2.2); a.rotation.y = atan2(f.x, f.z); await line(S, "st5e")

# ------------------------------------------------------------------ the last service
func sorrel(o: Vector3) -> void:
	## she has been expecting somebody, and is rather busy
	on = true; await gfade(1, .4); open(); Sfx.play_music("sad", 1.2); main.tallow.air(); var f := Vector3.BACK; var S: Shut = main.tallow; if is_instance_valid(S.boss): S.boss.visible = false
	var y := me(o + f * 9.0, o); var a := actor("sorrel", o, o - f * 6, "talk2", "physic"); var H := hy(a); var g := y.global_position
	shot(rel(o, f, 5, 1.2, 25), up(o - f * 16, 13.0), rel(o, f, 3, 1.6, 20), up(o - f * 16, 9.0), 9, 58); gfade(0, 1.4); Sfx.at("bell", o - f * 16 + Vector3.UP * 15, 6, .5); await wait(4.6)
	shot(rel(o, f, 1.4, 1.7, 3.6), up(o, 1.6), rel(o, f, 1.1, 1.7, 2.9), up(o, 1.6), 6, 38); await say("so1", .8)
	shot(rel(g, -f, .8, 1.6, 2.3), up(g, 1.74), rel(g, -f, .6, 1.66, 1.9), up(g, 1.77), 4, 34); await say("so2", .5)
	face(a, o + f * 6); a.play("idle_staff", .85, .4); shot(rel(o, f, .7, H + .05, 1.9), up(o, H - .05), rel(o, f, .45, H + .03, 1.4), up(o, H - .03), 13, 32); await say("so3", .8)
	shot(rel(g, -f, -.8, 1.6, 2.1), up(g, 1.74), rel(g, -f, -.6, 1.66, 1.7), up(g, 1.77), 4, 32); await say("so4", .6)
	shot(rel(o, f, -.6, H + .04, 1.6), up(o, H - .04), rel(o, f, -.45, H + .02, 1.25), up(o, H - .02), 11, 32); await say("so5", .8)
	shot(rel(g, f, 1.2, 1.95, 2.6), up(o, 1.7), rel(g, f, 1.0, 1.95, 2.2), up(o, 1.7), 6, 40); await say("so6", .6); if is_instance_valid(S.boss): S.boss.visible = true
	await close(); S.air()
func sorrel_end(p: Vector3) -> int:
	## the end of the round
	on = true; await gfade(1, .5); open(); Sfx.play_music("softly", 1.0); main.tallow.air(); p = main.deep.near(main.tallow.at(0, 0, 0)); var f := Vector3.BACK; var a := actor("sorrel", p, p + f * 5, "knees_idle"); var y := me(p + f * 2.8, p); var H := hy(a); var g := y.global_position
	shot(rel(p, f, 3.4, 1.9, 6.4), up(p, 1.5), rel(p, f, 2.6, 1.6, 5.2), up(p, 1.4), 7, 42); gfade(0, 1.0); await wait(1.8); shot(rel(p, f, .7, H + .1, 1.9), up(p, H - .05), rel(p, f, .5, H + .08, 1.5), up(p, H - .03), 6, 33); await say("se1", .8)
	shot(rel(g, -f, .7, 1.6, 2.1), up(g, 1.72), rel(g, -f, .55, 1.66, 1.75), up(g, 1.75), 4, 34); await say("se2", .7); shot(rel(p, f, -.6, H + .08, 1.5), up(p, H - .04), rel(p, f, -.42, H + .06, 1.15), up(p, H - .02), 10, 32); await say("se3", .9)
	var c: int = await answer("Doctor Amity Sorrel", ["Pour it out.   (The Last Bottle. All of them will be yours, in the end)", "Leave it on the step, and take her with you.   (They live. She serves you, and costs no command)"])
	if c == 0: shot(rel(g, -f, -.7, 1.6, 2.1), up(g, 1.72), rel(g, -f, -.55, 1.66, 1.75), up(g, 1.75), 5, 34); await say("se4", .8); Sfx.ui("glass", -2); a.fade("dissolve", 0.0, 1.0, 3.0); shot(rel(p, f, 0, 6.0, 12), up(p - f * 10, 5.0), rel(p, f, 0, 9.0, 16), up(p - f * 12, 9.0), 8, 52); await wait(1.4); await say("se5", 1.0)
	else:
		shot(rel(g, -f, -.7, 1.6, 2.1), up(g, 1.72), rel(g, -f, -.55, 1.66, 1.75), up(g, 1.75), 5, 34); await say("se6", .3); y.play("raise", .8, .3); shot(rel(p, f, .5, H + .1, 1.6), up(p, H - .03), rel(p, f, .35, H + .08, 1.2), up(p, H), 6, 32); Sfx.ui("raise", -2); Fx.sigil(p, 4, .4, 1.2); Fx.pillar(p, Fx.SOUL, 12, 1.4, 1.4); main.hud.flash(.5); a.param("rim", Fx.rim(.6)); a.fade("undeath", 0.0, 1.0, 1.2); await wait(1.4); await say("se7", .8)
		shot(rel(p, f, 0, 5.0, 11), up(p - f * 10, 4.0), rel(p, f, 0, 8.0, 15), up(p - f * 12, 8.0), 8, 52); await say("se8", 1.0)
	await close(); return c
func service(o: Vector3) -> void:
	## she has her back to you, and does not turn round for some time
	on = true; await gfade(1, .4); open(); Sfx.play_music("hymn", 1.2); main.nave.air(); var f := Vector3.BACK; var y := me(o + f * 9.0, o); var a := actor("odile", o, o - f * 6, "talk2"); var H := hy(a)
	shot(rel(o, f, 0, 2.4, 33), up(o, 7.0), rel(o, f, 0, 3.6, 24), up(o, 5.0), 9, 60); gfade(0, 1.4); await wait(5.2)
	shot(rel(o, f, 0, 1.7, -1.5), up(o - f * 9 + Vector3(5, 0, 0), 1.8), rel(o, f, 0, 1.7, -2.4), up(o - f * 9 + Vector3(5, 0, 0), 1.8), 5, 48); await wait(2.6)
	shot(rel(o, f, 1.3, 1.75, 3.2), up(o, 1.6), rel(o, f, 1.0, 1.75, 2.6), up(o, 1.6), 5, 36); await say("nv1", .8)
	var g := y.global_position; shot(rel(g, -f, .8, 1.6, 2.3), up(g, 1.74), rel(g, -f, .6, 1.66, 1.9), up(g, 1.77), 5, 34); await say("nv2", .5)
	face(a, o + f * 6); a.play("talk1", .85, .4); shot(rel(o, f, .75, H + .04, 2.1), up(o, H - .05), rel(o, f, .5, H + .02, 1.6), up(o, H - .03), 12, 32); await say("nv3", .8)
	shot(rel(g, -f, -.8, 1.6, 2.1), up(g, 1.74), rel(g, -f, -.6, 1.66, 1.7), up(g, 1.77), 5, 32); await say("nv4", .7)
	shot(rel(o, f, -.75, H + .02, 2.2), up(o, H - .05), rel(o, f, -.6, H + .02, 1.8), up(o, H - .03), 8, 33); a.play("raise", .6, .4); await say("nv5", .7); await close()
func field() -> void:
	## both sides of the hill. The ones at the top are real, and are the ones you are about to fight
	on = true; open(); Sfx.play_music("dawn", 1.0); var B: Battle = main.battle; for u in B.live: u.visible = true
	var f := B.f; var op := B.at(19.6, -1.5); var a := actor("marshal", op, op + f * 9, "idle"); var H := hy(a); var bp := B.at(19.2, 4.6); var b := actor("guard", bp, bp + f * 9, "idle_guard", "sword", "shield"); var HB := hy(b)
	shot(up(B.at(33, 15), 1.2), up(B.at(17, -7), 1.6), up(B.at(29, 11), 2.4), up(B.at(16, -4), 2.2), 9, 46); gfade(0, 1.2); await wait(3.2); await say("bt1", .6)
	shot(rel(bp, f, .55, HB + .02, 1.7), up(bp, HB - .06), rel(bp, f, .4, HB, 1.4), up(bp, HB - .04), 6, 34); await say("bt2", .7)
	a.play("talk2", .6, .5); shot(rel(op, f, -.6, H + .04, 1.75), up(op, H - .06), rel(op, f, -.42, H + .02, 1.35), up(op, H - .04), 10, 34); await say("bt3", .9); await say("bt4", .8)
	Sfx.play_music("dread", 1.0); var yp := B.at(52, 0); var y := me(yp, B.at(20, 0)); shot(up(B.at(45.5, 1.6), .9), up(yp, 1.7), up(B.at(47, 1.1), 1.2), up(yp, 1.76), 6, 36); await wait(.6); await say("bt5", .8)
	y.play("raise", .8, .4); shot(up(B.at(63, 9), 5.2), up(B.at(36, 0), 1.0), up(B.at(66, 7), 7.4), up(B.at(30, 0), 1.0), 8, 52); await wait(.7); Sfx.ui("raise", -2)
	for u in B.levy: if is_instance_valid(u): u.visible = true; u.puppet.play("rise_prone", randf_range(.7, 1.0), 0); Fx.rise(u.global_position)
	await wait(1.6); await say("bt6", 1.4); await close()
	for u in B.levy: if is_instance_valid(u) and not u.dead: u.puppet.play("idle_guard", randf_range(.9, 1.1), .3)
func field_end() -> int:
	## what the marshal has been counting
	on = true; await gfade(1, .5); open(); Sfx.play_music("sad", 1.2); var B: Battle = main.battle; var f := B.f; var p: Vector3 = stage(B.at(26, 2), 2.2); var a := actor("marshal", p, p + f * 5, "knees_idle"); var y := me(p + f * 2.7, p); var g := y.global_position; var H := hy(a)
	shot(rel(p, f, 3.6, 1.7, 7.4), up(p, 1.6), rel(p, f, 2.8, 1.5, 6.2), up(p, 1.5), 8, 42); gfade(0, 1.2); await wait(2.0); shot(rel(p, f, .7, H + .12, 1.8), up(p, H - .05), rel(p, f, .5, H + .08, 1.45), up(p, H - .03), 10, 33); await say("be1", .7)
	shot(rel(g, -f, .7, 1.62, 2.1), up(g, 1.72), rel(g, -f, .55, 1.66, 1.75), up(g, 1.75), 4, 34); await say("be2", .8); shot(rel(p, f, -.6, H + .1, 1.6), up(p, H - .04), rel(p, f, -.45, H + .08, 1.3), up(p, H - .02), 8, 32); await say("be3", 1.0)
	shot(rel(p, f, .45, H + .1, 1.35), up(p, H - .03), rel(p, f, .3, H + .08, 1.1), up(p, H - .02), 12, 32); await say("be4", .8)
	var c: int = await answer("Marshal Oda Renn", ["One hour.   (A Marshal's Gorget, and fewer people in the streets)", "They would open it for you. Rise.   (She serves you, and costs no command)"])
	if c == 0:
		shot(rel(g, -f, -.7, 1.62, 2.1), up(g, 1.72), rel(g, -f, -.55, 1.66, 1.75), up(g, 1.75), 5, 34); await say("be5", 1.0); a.play("idle", .8, .8); H = 1.72; shot(rel(p, f, .5, 1.72, 1.6), up(p, 1.6), rel(p, f, .4, 1.72, 1.35), up(p, 1.62), 7, 33); await say("be6", .7)
		walk(a, p - f * 13.0, 9.0, "walk", 1.0); shot(rel(g, f, 1.3, 2.0, 3.6), up(p - f * 6, 1.6), rel(g, f, 1.0, 2.2, 4.4), up(p - f * 9, 1.8), 9, 40); await wait(3.0); await say("be7", .7); shot(rel(g, -f, .5, 1.7, 1.6), up(g, 1.76), rel(g, -f, .4, 1.72, 1.35), up(g, 1.78), 6, 30); await say("be8", 1.0)
	else:
		shot(rel(g, -f, -.7, 1.62, 2.1), up(g, 1.72), rel(g, -f, -.55, 1.66, 1.75), up(g, 1.75), 5, 34); await say("be9", .1); y.play("raise", .8, .3); shot(rel(p, f, .5, H + .1, 1.7), up(p, H - .03), rel(p, f, .35, H + .08, 1.35), up(p, H), 6, 32); Sfx.ui("raise", -2); Fx.sigil(p, 4, .4, 1.2); Fx.pillar(p, Fx.SOUL, 12, 1.4, 1.4); main.hud.flash(.5); a.param("rim", Fx.rim(.6)); a.fade("undeath", 0.0, 1.0, 1.2); await wait(1.4); await say("be10", 1.0)
	await close(); return c
func after_hours(o: Vector3) -> void:
	## the library, once everybody has gone down to the chapel. Nearly everybody
	on = true; await gfade(1, .4); open(); Sfx.play_music("stacks", 1.2); var K: Stacks = main.stacks; K.air(); for q in K.folk: q.a.visible = false
	var f := Vector3.BACK; var qp := o - f * 1.25; var a := actor("quill", qp, o + f * 5, "idle", "cane"); var H := hy(a); var b := actor("porter", o + f * 2.6 + Vector3(1.5, 0, 0), qp, "idle", "lantern"); var bp := b.global_position; var g := (bp - qp).normalized()
	shot(K.at(6.5, 7.0, 20), K.at(-2, 3.0, -14), K.at(5.0, 6.2, 10), K.at(-1, 3.4, -18), 12, 60); gfade(0, 1.4); await wait(1.8); await say("st1", .8)
	b.play("talk1", .9, .3); shot(rel(qp, f, -2.9, 1.7, 5.4), up(o + Vector3(.5, 0, .6), 1.25), rel(qp, f, -2.4, 1.65, 4.8), up(o + Vector3(.5, 0, .6), 1.3), 7, 38); await say("st2", .5)
	a.play("talk2", .7, .4); shot(rel(qp, f, .5, H + .16, 1.15), up(qp, H - .05), rel(qp, f, .36, H + .12, 1.0), up(qp, H - .03), 9, 44); await say("st3", .7)
	shot(rel(bp, -g, .5, 1.68, 1.9), up(bp, 1.62), rel(bp, -g, .35, 1.68, 1.6), up(bp, 1.64), 6, 33); await say("st4", .5)
	shot(rel(qp, f, -.5, H + .14, 1.15), up(qp, H - .05), rel(qp, f, -.36, H + .1, 1.0), up(qp, H - .03), 9, 44); await say("st5", .9)
	shot(K.at(2.6, 2.4, -12), K.at(0, 8.0, -21), K.at(1.6, 2.2, -13), K.at(0, 8.6, -21), 10, 52); await say("st7", .6); for q in K.folk: q.a.visible = true
	await close(); K.air()
func read_out(o: Vector3) -> int:
	## what it says about you
	on = true; await gfade(1, .5); open(); Sfx.play_music("sad", 1.4); var K: Stacks = main.stacks; K.air(); var f := Vector3.BACK; var qp := o - f * 1.25; var y := me(o + f * 1.45, o, "idle"); var g := y.global_position; var a := actor("quill", qp + Vector3(5.5, 0, 0), qp, "idle", "cane"); var H := hy(a)
	shot(K.at(-3.4, 2.0, -11.6), up(o, 1.4), K.at(-2.8, 1.8, -12.6), up(o, 1.35), 9, 42); gfade(0, 1.2); walk(a, qp + Vector3(.2, 0, 0), 4.6, "walk", .9); await wait(4.7); face(a, g, .5); a.play("idle", .8, .4); await say("sq1", .6)
	shot(rel(g, -f, .75, 1.66, 2.1), up(g, 1.74), rel(g, -f, .6, 1.68, 1.75), up(g, 1.76), 4, 34); await say("sq2", .5); a.play("talk1", .7, .4); shot(rel(qp, f, .5, H + .18, 1.15), up(qp, H - .05), rel(qp, f, .38, H + .14, 1.0), up(qp, H - .03), 9, 44); await say("sq3", .6)
	shot(rel(g, -f, -.75, 1.66, 2.0), up(g, 1.74), rel(g, -f, -.6, 1.68, 1.65), up(g, 1.76), 4, 32); await say("sq4", .9); a.play("idle", .6, .5); shot(rel(o, f, .62, 1.95, .5), up(o + Vector3(.26, 0, .05), 1.3), rel(o, f, .45, 1.78, .42), up(o + Vector3(.27, 0, .1), 1.3), 10, 42); await say("sq5", .8)
	shot(rel(qp, f, -.5, H + .16, 1.15), up(qp, H - .05), rel(qp, f, -.36, H + .1, .98), up(qp, H - .03), 9, 43); await say("sq6", .7); shot(rel(g, -f, .3, 1.7, 1.35), up(g, 1.77), rel(g, -f, .2, 1.72, 1.1), up(g, 1.78), 9, 30); await say("sq7", 1.1)
	var c: int = await answer("Perpetua Quill", ["Put it back.   (A Reader's Ticket, and she will read to you)", "It is mine. So are you.   (She serves you, and costs no command)"])
	if c == 0:
		shot(rel(g, -f, .7, 1.66, 2.0), up(g, 1.74), rel(g, -f, .55, 1.68, 1.7), up(g, 1.76), 4, 33); await say("sq8", .6); shot(rel(qp, f, .46, H + .14, 1.15), up(qp, H - .05), rel(qp, f, .32, H + .1, 1.0), up(qp, H - .03), 7, 43); await say("sq9", .8)
		shot(K.at(0, 2.2, -9), up(o, 1.6), K.at(0, 5.8, 8), up(o, 2.6), 9, 52); await say("sq10", 1.0)
	else:
		y.play("raise", .8, .3); shot(rel(qp, f, .5, H + .16, 1.2), up(qp, H - .05), rel(qp, f, .35, H + .12, 1.0), up(qp, H - .02), 6, 44); await say("sq11", .1); Sfx.ui("raise", -2); Fx.sigil(qp, 3, .4, 1.2); Fx.pillar(qp, Fx.SOUL, 9, 1.2, 1.4); main.hud.flash(.5); a.param("rim", Fx.rim(.6)); a.fade("undeath", 0.0, 1.0, 1.2); await wait(1.4); await say("sq12", .9)
	await close(); K.air(); return c
func service_end(p: Vector3) -> int:
	## the last verse
	on = true; await gfade(1, .5); open(); Sfx.play_music("softly", 1.0); main.nave.air(); p = stage(p, 2.0) if World.I.under < 0 else main.deep.near(main.nave.at(0, 0, -10)); var f := Vector3.BACK; var a := actor("odile", p, p + f * 5, "knees_idle"); var y := me(p + f * 2.8, p); var H := hy(a); var g := y.global_position
	shot(rel(p, f, 3.4, 1.9, 6.0), up(p + f, 1.1), rel(p, f, 2.6, 1.7, 5.0), up(p + f, 1.1), 7, 42); gfade(0, 1.0); await wait(1.6); shot(rel(p, f, .7, H + .1, 1.9), up(p, H - .05), rel(p, f, .5, H + .08, 1.5), up(p, H - .03), 7, 33); await say("nv7", .9)
	shot(rel(g, -f, .7, 1.6, 2.1), up(g, 1.72), rel(g, -f, .55, 1.66, 1.75), up(g, 1.75), 5, 34); await say("nv8", .8); var c: int = await answer("Precentor Odile", ["Let them finish it.", "You will sing for me now. Rise."])
	if c == 0:
		shot(rel(g, -f, -.7, 1.6, 2.1), up(g, 1.72), rel(g, -f, -.55, 1.66, 1.75), up(g, 1.75), 5, 34); await say("nv9", .6); Sfx.play_music("hymn", 1.0); for s in main.nave.choir: if is_instance_valid(s): s.play(["talk1", "talk2"].pick_random(), .5, .6)
		shot(main.nave.at(0, 2.0, -12), main.nave.at(5, 1.9, -23), main.nave.at(0, 2.0, -15), main.nave.at(5, 1.9, -24), 8, 50); await wait(5.0); shot(main.nave.at(0, 3.0, 18), main.nave.at(0, 5.0, -20), main.nave.at(0, 7.0, 21), main.nave.at(0, 6.0, -20), 9, 58); a.fade("dissolve", 0.0, 1.0, 3.0); await wait(4.0); await say("nv10", .8)
	else:
		y.play("raise", .8, .3); shot(rel(p, f, .5, H + .1, 1.6), up(p, H - .03), rel(p, f, .35, H + .08, 1.2), up(p, H), 6, 32); await say("nv11", .1); Sfx.ui("raise", -2); Fx.sigil(p, 4, .4, 1.2); Fx.pillar(p, Fx.SOUL, 12, 1.4, 1.4); main.hud.flash(.5); a.param("rim", Fx.rim(.6)); a.fade("undeath", 0.0, 1.0, 1.2); await wait(1.4); await say("nv12", .9)
	for s in main.nave.choir: if is_instance_valid(s): s.queue_free()
	main.nave.choir.clear(); await close(); main.nave.air(); return c
