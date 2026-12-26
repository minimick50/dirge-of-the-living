class_name Miasma extends Node3D
## Something in the air. Yours makes the living ill. Theirs mends the living, and burns whatever is not

var team := 0; var r := 4.0; var life := 6.0; var hurt := 0.0; var o := {}; var beat := 0.0; var smoke: GPUParticles3D; var had := {}; var drift := Vector3.ZERO; var lamp: OmniLight3D

static func at(p: Vector3, t: int, radius: float, secs: float, opts := {}) -> Miasma:
	## opts: follow (somebody it stays round), drift, hunt, mend (how well it mends its own side), hurt, lime
	var m := Miasma.new(); m.team = t; m.r = radius; m.life = secs; m.o = opts; m.hurt = opts.get("hurt", 0.0); m.drift = opts.get("drift", Vector3.ZERO); Field.root.add_child(m); m.global_position = World.I.ground(p); m.build(); return m
func col() -> Color: return Color(.93, .92, .86) if o.has("lime") else (Color(1, .8, .42) if team == Data.HUMAN else Fx.ROT)
func build() -> void:
	var c := col(); var own := team == Data.UNDEAD and not o.has("lime"); var k := .75 if own else .55
	smoke = Fx.emitter({"n": int(clampf(r * 11.0, 22, 80)), "loop": true, "pic": "smoke", "col": Color(c.r * k, c.g * k, c.b * k, .62 if own else .42), "col2": Color(c.r * .3, c.g * .36, c.b * .25, 0), "speed": .4, "size": 2.6, "grav": .22, "add": false, "life": 2.6, "disc": r * .85, "turb": .6, "grow": true}); add_child(smoke); smoke.position.y = .4; smoke.emitting = true
	if o.has("lime"): Fx.ring(global_position, r, c, .9); return
	var w := Fx.emitter({"n": int(clampf(r * 4.0, 8, 30)), "loop": true, "pic": "wisp", "col": Color(c, .5), "speed": .7, "size": .9, "grav": .5, "life": 2.0, "disc": r * .8, "turb": 1.0}); add_child(w); w.position.y = .3; w.emitting = true
	var g := Fx.emitter({"n": int(clampf(r * 7.0, 14, 54)), "loop": true, "col": Color(c, .95), "speed": .6, "size": .12, "grav": .8, "life": 1.9, "disc": r * .9, "turb": .9}); add_child(g); g.position.y = .2; g.emitting = true
	var l := OmniLight3D.new(); l.light_color = c; l.light_energy = 1.7; l.omni_range = r * 1.7; add_child(l); l.position.y = 1.7; lamp = l
	Fx.ring(global_position, r, c, .9)
func _process(dt: float) -> void:
	dt = minf(dt, .05)
	if Field.paused: return
	life -= dt
	if life <= 0:
		if smoke.emitting:
			for q in get_children(): if q is GPUParticles3D: q.emitting = false
			if lamp: lamp.create_tween().tween_property(lamp, "light_energy", 0.0, 1.5)
		if life < -3.0: queue_free()
		return
	var f: Variant = o.get("follow")
	if f != null and is_instance_valid(f): global_position = World.I.ground((f as Node3D).global_position)
	elif o.has("hunt"):
		var n: Node = null; var bd := 400.0
		for u in Field.foes_of(team): if u is Unit and u.sick == 0 and u.global_position.distance_squared_to(global_position) < bd: bd = u.global_position.distance_squared_to(global_position); n = u
		if n: var w: Vector3 = n.global_position - global_position; w.y = 0; if w.length() > 1.0: global_position = World.I.ground(global_position + w.normalized() * 2.6 * dt)
	elif drift.length_squared() > .01: global_position = World.I.ground(global_position + drift * dt); drift = drift.lerp(Vector3.ZERO, 1.0 - exp(-dt * .9))
	beat -= dt
	if beat <= 0: beat = .5; breathe()
func breathe() -> void:
	var p := global_position
	for u in Field.within(p, team, r):
		if o.has("lime"):
			if u is Unit: u.curse = maxf(u.curse, .8); u.curse_k = maxf(u.curse_k, .12)
			u.take(hurt * .16, null, {"nb": true, "dot": true}); continue
		if team == Data.HUMAN:
			if u is Player and Game.face("beak"): continue
			u.take(hurt * .2, null, {"nb": true, "dot": true})
			if randf() < .4: Fx.burst(u.global_position + Vector3.UP * 1.1, {"n": 4, "col": Fx.HOLY, "speed": 1.2, "size": .14, "grav": 1.6, "life": .6, "r": .3})
		elif u is Unit and Game.time - float(had.get(u.get_instance_id(), -9.0)) > 1.4: had[u.get_instance_id()] = Game.time; u.ail(1)
	if o.has("lime"): return
	if team == Data.HUMAN:
		for u in Field.units: if u.team == team and not u.dead and u.flat(p) < r: u.heal(u.mhp * .03)
		return
	var k: float = .012 * Game.rank("immune") * float(o.get("mend", 1.0))
	if k <= 0: return
	for u in Field.allies(): if u.flat(p) < r: u.heal(u.mhp * k)
	var pl: Player = Game.player; if Vector2(pl.global_position.x - p.x, pl.global_position.z - p.z).length() < r: pl.heal(Game.max_hp() * k * .5)
