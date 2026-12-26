class_name Proj extends Node3D
## arrows, bolts, spears of bone

var team := 0; var vel := Vector3.ZERO; var dmg := 1.0; var by: Node; var kind := ""; var life := 3.0; var pierce := 0; var hit := []; var r := .55; var splash := 0.0; var homing: Node = null; var opts := {}; var col := Fx.SOUL; var trail: GPUParticles3D; var grav := 0.0; var body: Node3D
const COL := {"holy": Color(1, .76, .34), "arcane": Color(.42, .68, 1), "spirit": Color(.35, .9, .9), "void": Color(.66, .32, 1), "flask": Color(1, .45, .1), "vial": Color(.6, .9, .25), "lime": Color(.92, .9, .84)}
static func fire(k: String, t: int, from: Vector3, to: Vector3, speed: float, d: float, who: Node, o := {}) -> Proj:
	var p := Proj.new(); p.kind = k; p.team = t; p.dmg = d; p.by = who; p.opts = o; Field.root.add_child(p); p.global_position = from; var v := (to - from); p.vel = (v.normalized() if v.length() > .01 else Vector3.FORWARD) * speed; p.pierce = o.get("pierce", 0); p.splash = o.get("splash", 0.0); p.r = o.get("r", .55); p.life = o.get("life", 2.6); p.homing = o.get("home", null); p.build(); return p
func build() -> void:
	if kind in ["arrow", "bonearrow"]:
		var m: Node3D = Puppet.scene("res://assets/weapons/arrow.glb").instantiate(); Mats.dress(m); m.rotation.x = -PI / 2; add_child(m); grav = 3.0
		if kind == "bonearrow": trail = Fx.emitter({"n": 14, "loop": true, "col": Color(Fx.SOUL, .5), "speed": .2, "size": .1, "grav": 0.0, "life": .3}); add_child(trail)
	elif kind == "quarrel":
		var m: Node3D = Puppet.scene("res://assets/weapons/arrow.glb").instantiate(); Mats.dress(m); m.rotation.x = -PI / 2; m.scale = Vector3(2.0, .85, 2.0); add_child(m); grav = 1.0; trail = Fx.emitter({"n": 16, "loop": true, "col": Color(1, .85, .6, .4) if team == Data.HUMAN else Color(Fx.SOUL, .6), "speed": .1, "size": .12, "grav": 0.0, "life": .28}); add_child(trail)
	elif kind in ["hawk", "crow", "vial", "lime"]:
		var m: Node3D = Puppet.scene("res://assets/weapons/%s.glb" % ("limesack" if kind == "lime" else kind)).instantiate(); Mats.dress(m); add_child(m); body = m; col = COL.get(kind, Color(.5, .4, .3)); if kind in ["hawk", "crow"]: m.rotation.y = PI; m.scale = Vector3.ONE * 1.5
		else: grav = 9.0; m.position.y = -.05
	elif kind == "lance":
		var m := Mats.prop("fx_lance"); add_child(m); m.scale = Vector3.ONE * opts.get("size", 1.0); trail = Fx.emitter({"n": 22, "loop": true, "pic": "wisp", "col": Color(Fx.SOUL, .7), "speed": .7, "size": .5, "grav": .4, "life": .55}); add_child(trail); var l := OmniLight3D.new(); l.light_color = Fx.SOUL; l.light_energy = 1.6; l.omni_range = 6; add_child(l)
	else:
		col = COL.get(kind, Fx.SOUL); var m := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = .13 * opts.get("size", 1.0); s.height = s.radius * 2; s.radial_segments = 10; s.rings = 6; m.mesh = s; var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.albedo_color = col * 3.0; m.material_override = mt; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); trail = Fx.emitter({"n": 26, "loop": true, "col": col, "speed": .5, "size": .34 * opts.get("size", 1.0), "grav": .3, "life": .45, "r": .06}); add_child(trail)
		if opts.get("lit", true): var l := OmniLight3D.new(); l.light_color = col; l.light_energy = 1.3; l.omni_range = 5; add_child(l)
	if kind == "flask": grav = 9.0
	if trail: trail.emitting = true
	look()
func look() -> void: if vel.length() > .1: var d := vel.normalized(); look_at(global_position + d, Vector3.UP if absf(d.y) < .98 else Vector3.RIGHT)
func _process(dt: float) -> void:
	dt = minf(dt, .05)
	if Field.paused: return
	life -= dt; vel.y -= grav * dt
	if body and grav > 0: body.rotation.x += dt * 9.0
	elif body: body.scale.x = .9 + .7 * absf(sin(life * 13.0))
	if homing and is_instance_valid(homing) and not homing.dead: var w: Vector3 = (homing.global_position + Vector3(0, 1.1, 0) - global_position).normalized() * vel.length(); vel = vel.lerp(w, 1.0 - exp(-dt * opts.get("turn", 3.5)))
	var L := vel.length() * dt; var n := maxi(1, int(L / .45)); var d := vel * dt / n
	for i in n:
		global_position += d; var p := global_position
		if opts.has("worn") and Game.main.crypt.on and Game.main.crypt.shot(p): end(); return
		if team == Data.HUMAN and Game.main.wyrm.pricked(p): Game.main.wyrm.hurt(.022); end(); return
		for u in Field.foes_of(team):
			if u in hit: continue
			var q: Vector3 = u.global_position; var y := p.y - q.y; var sc: float = u.tall
			if y > -.3 and y < 2.1 * sc and Vector2(p.x - q.x, p.z - q.z).length() < r + u.radius: strike(u); if gone(): return
		if World.I.inside(p.x, p.y, p.z): end(); return
	look()
	if life <= 0: end()
func gone() -> bool: return is_queued_for_deletion()
func strike(u: Node) -> void:
	hit.append(u)
	if not is_instance_valid(by): by = null  # an arrow outlives its archer
	if opts.get("head", false) and u is Unit and u.born == Data.HUMAN and global_position.y > u.global_position.y + 1.42 * u.tall and not u.puppet.is_hound: opts = opts.duplicate(); opts["crit"] = true; u.take(dmg * 2.0, by, opts); opts["crit"] = false; spark()  # through the eye
	elif splash <= 0: u.take(dmg, by, opts); spark()
	if splash > 0 or pierce <= 0: end()
	else: pierce -= 1; dmg *= .92
func spark() -> void:
	if kind in ["arrow", "bonearrow", "hawk", "crow"]: return
	if kind == "lance": Fx.bone(global_position, 6)
	else: Fx.burst(global_position, {"n": 12, "col": col, "speed": 4.0, "size": .22, "grav": -1.0, "life": .4})
func end() -> void:
	if gone(): return
	if not is_instance_valid(by): by = null
	if by == Game.player and Game.main.nave.on: Game.main.nave.struck(global_position)
	if opts.has("worn"): Game.main.crypt.struck(global_position, .6, 1.0)
	if splash > 0: Field.harm(global_position, team, splash, dmg, by, opts); Fx.ring(global_position, splash, col, .45); Fx.dome(global_position, splash * .7, col, .32); Fx.burst(global_position, {"n": 20, "pic": "flame", "col": Color(col, .8), "speed": 5.0, "size": .9, "grav": 1.0, "life": .5, "damp": 4.0}); Fx.light(global_position, col, 4, .3, splash * 2)
	else: spark()
	if opts.has("on_end"): opts.on_end.call(global_position, vel)
	queue_free()
