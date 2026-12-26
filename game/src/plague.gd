class_name Plague
## The fourth school. It was only an illness. They happen.

static func bite() -> float: return 2.4 * Game.power() * (1.0 + .18 * maxi(Game.rank("miasma") - 1, 0)) * (1.0 + .1 * Game.rank("brew")) * (1.0 + Game.stat("rot")) * (1.3 if Game.path("plague") > 0 else 1.0) * (1.2 if Game.face("beak") else 1.0)
static func ill(p: Vector3, r: float) -> Array: return Field.within(p, Data.UNDEAD, r).filter(func(u): return u is Unit and u.sick > 0)
static func passed(u: Unit) -> void:
	## the last thing that they did was give it to somebody
	var n: int = Game.rank("carrier")
	if n > 0:
		var L: Array = Field.within(u.global_position, Data.UNDEAD, 6.5).filter(func(q): return q is Unit and q != u and not q.dead and not q.def.has("stone")); L.sort_custom(func(a, b): return a.sick < b.sick or a.sick == b.sick and a.flat(u.global_position) < b.flat(u.global_position))
		for q in L.slice(0, n): Fx.beam(u.eye(), q.eye(), Fx.ROT, .05, .5); q.ail(maxi(u.sick - 1, 1))
	if u.def.has("vermin") or u.def.get("boss", false): return
	if Field.black > 0 and Forms.up(u): return
	if Field.black > 0 or Game.path("plague") == 2 and randf() < .2: var s := Field.spawn("shade", u.global_position + Vector3(.7, 0, .3), Data.UNDEAD, Game.level); s.life = 22.0; s.appear(); Fx.rise(s.global_position)

static func cast(p: Player, s: String, r: int, pw: float) -> int:
	var f := Game.form(s); var full := Game.full(s); var at := p.global_position; var way := Vector3(-sin(p.yaw), 0, -cos(p.yaw))
	match s:
		"miasma":
			p.act("cast", 1.3); Sfx.at("breath", at, 2)
			p.after(.3, func():
				if f == 2: Miasma.at(at, p.team, 5.2, 9.0, {"follow": p, "mend": 2.0 if full else 1.0})
				else: Miasma.at(p.global_position + way * 3.6, p.team, 6.4 if f == 1 else 4.3, 13.0 if f == 1 else 6.5, {"drift": way * 4.2} if f != 1 or not full else {"hunt": true})
				if f != 2: Fx.burst(p.hand(), {"n": 26, "pic": "smoke", "col": Color(.42, .56, .14, .5), "col2": Color(.2, .26, .1, 0), "speed": 7.0, "size": 1.2, "grav": .2, "add": false, "life": .9, "dir": way, "spread": 22.0, "damp": 4.0, "grow": true}))
			return 1
		"swarm":
			p.act("summon", 1.4); Sfx.at("rats", at, 2); var hurt := 11.0 * pw * (1 + .18 * (r - 1))
			if f == 1:
				for i in (2 if full else 1): p.after(.3 + i * .2, func(): var u := Field.spawn("ratking", World.I.ground(p.global_position + way.rotated(Vector3.UP, (i - .5) * 1.1) * 2.6), p.team, Game.level); u.dmg *= 1 + .18 * (r - 1); u.appear(); Fx.dust(u.global_position, 1.4, 16); Sfx.at("rats", u.global_position, 0, .55))
				return 1
			for i in (6 if f == 2 else 1): var d := way if f != 2 else Vector3(sin(i * TAU / 6), 0, cos(i * TAU / 6)); p.after(.25, func(): Rats.loose(p.global_position + d * 1.4, d, hurt * (.7 if f == 2 else 1.0), 16 if f == 2 else 44, 1.5 if f == 2 else 2.4, f == 2 and full))
			return 1
		"lancet":
			var L := ill(at, 24.0)
			if L.is_empty(): Game.toast.emit("Nobody near you is sick", "warn"); p.cds[s] = .5; return -1
			p.act("command", 1.4); Sfx.at("devour", at, 0, 1.3); Fx.ring(at, 24, Fx.ROT, .7); var back := 0.0
			for u: Unit in L:
				var k := u.sick; var hurt := bite() * k * 7.0 * (1 + .2 * (r - 1)) * (.5 if f == 2 else 1.0); u.sick_t = 0.0; var where := u.global_position; Fx.burst(u.eye(), {"n": 10 + 6 * k, "col": Fx.ROT, "col2": Color(.3, .3, .05), "speed": 5.0, "size": .26, "grav": -5.0, "life": .7}); u.take(hurt, p, {"nb": true}); back += hurt
				if f == 1 and (u.dead or u.gone): Fx.ring(where, 8.0 if full else 4.5, Fx.ROT, .5); for q in Field.within(where, p.team, 8.0 if full else 4.5): if q is Unit: q.ail(2 if full else 1)
				if f == 2: Fx.beam(u.eye(), p.hand(), Fx.ROT, .07, .6); u.curse = maxf(u.curse, 6.0); u.curse_k = maxf(u.curse_k, .2)
			if f == 2: p.heal(minf(back * .3, Game.max_hp() * .4)); p.ess = minf(Game.max_ess(), p.ess + 4.0 * L.size()); if full: for u in Field.allies(): if u.flat(at) < 18: u.heal(u.mhp * .15)
			Fx.shake(.2); return 1
		"crows": p.act("raise", 1.2); Sfx.at("crows", at, 3); var q := p.ground_aim(26); p.after(.3, func(): Crows.call_(q, 9.0 * pw * (1 + .22 * (r - 1)), f, full)); return 1
		"cart":
			p.act("command", 1.0); Sfx.at("bell", at, 3, 1.25); p.after(.35, func(): Hearse.send(p, way, 58.0 * pw * (1 + .2 * (r - 1)), 4 + 2 * r, f, full)); return 1
		"black":
			p.act("raise", .8); Sfx.at("crows", at, 0, .6); Sfx.at("bell", at, 4, .45); Field.black = 11.0 + 3.0 * r; Fx.ring(at, 40, Fx.ROT, 1.6); Fx.shake(.5); return 1
	return 0

# ------------------------------------------------------------------ a very great many
class Rats extends Node3D:
	var way := Vector3.FORWARD; var hurt := 1.0; var wide := 2.4; var life := 2.3; var mm := MultiMesh.new(); var own := PackedVector3Array(); var hits := {}; var gives := false; var ran := 0.0; var t := 0.0
	static func loose(p: Vector3, d: Vector3, h: float, n: int, w: float, g: bool) -> void:
		var q := Rats.new(); q.way = d; q.hurt = h; q.wide = w; q.gives = g; Field.root.add_child(q); q.global_position = World.I.ground(p); q.mm.transform_format = MultiMesh.TRANSFORM_3D; q.mm.mesh = Mats.prop_mesh("fx_rat"); q.mm.instance_count = n
		for i in n: q.own.append(Vector3(randf_range(-w, w) * .8, randf() * TAU, randf_range(-3.6, .4)))
		var m := MultiMeshInstance3D.new(); m.multimesh = q.mm; m.top_level = true; m.custom_aabb = AABB(Vector3.ONE * -9000, Vector3.ONE * 18000); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.add_child(m); q.lay(); var l := OmniLight3D.new(); l.light_color = Fx.ROT; l.light_energy = 1.6; l.omni_range = 6; q.add_child(l); l.position.y = 1.2; var d_ := Fx.emitter({"n": 26, "loop": true, "pic": "smoke", "col": Color(.4, .46, .2, .4), "col2": Color(.2, .22, .1, 0), "speed": .6, "size": 1.1, "grav": .4, "add": false, "life": .8, "disc": w, "grow": true}); q.add_child(d_); d_.emitting = true
	func _process(dt: float) -> void:
		dt = minf(dt, .05)
		if Field.paused: return
		life -= dt; t += dt; var n := Field.nearest(global_position + way * 3.0, Data.UNDEAD, 9.0)
		if n and not hits.has(n): var w: Vector3 = n.global_position - global_position; w.y = 0; way = way.lerp(w.normalized(), 1.0 - exp(-dt * 3.0)).normalized()
		global_position = World.I.ground(global_position + way * 12.0 * dt * clampf(life * 1.6, .0, 1.0)); ran += 12.0 * dt; lay()
		for u in Field.within(global_position, Data.UNDEAD, wide):
			if hits.has(u): continue
			hits[u] = true; u.take(hurt, Game.player, {"nb": true, "poison": 3.0}); if u is Unit: u.ail(1); Fx.blood(u.eye())
			if gives: Game.player.heal(Game.max_hp() * .02)
		if life <= 0: queue_free()
	func lay() -> void:
		var yaw := atan2(way.x, way.z); var side := Vector3(way.z, 0, -way.x); var out := clampf(t * 4.0, .1, 1.0) * clampf(life * 2.5, .01, 1.0)
		for i in own.size():
			var q := own[i]; var p := global_position + side * (q.x + sin(t * 7.0 + q.y) * .22) + way * (q.z * minf(t * 1.6, 1.0)); p.y = World.I.h(p.x, p.z) + absf(sin(t * 17.0 + q.y)) * .09; mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw + sin(t * 9.0 + q.y) * .3).scaled(Vector3.ONE * out * (1.25 + .5 * fposmod(q.y, 1.0))), p))

# ------------------------------------------------------------------ and what comes after them
class Crows extends Node3D:
	var birds: Array = []; var hurt := 1.0; var f := 0; var full := false; var life := 10.0; var beat := .4; var t := 0.0; var done := {}; const R := 6.5
	static func call_(p: Vector3, h: float, form: int, whole: bool) -> void:
		var c := Crows.new(); c.hurt = h; c.f = form; c.full = whole; Field.root.add_child(c); c.global_position = World.I.ground(p); var l := OmniLight3D.new(); l.light_color = Color(.55, .75, .7); l.light_energy = 2.0; l.omni_range = 11; c.add_child(l); l.position.y = 5.0; var fe := Fx.emitter({"n": 40, "loop": true, "col": Color(.05, .05, .08, .9), "speed": 1.4, "size": .22, "grav": -.8, "add": false, "life": 2.4, "r": 3.6, "turb": 1.2}); c.add_child(fe); fe.position.y = 3.6; fe.emitting = true; Fx.ring(c.global_position, R, Color(.5, .7, .65), .8)
		for i in (26 if form == 1 and whole else 14): var b: Node3D = Puppet.scene("res://assets/weapons/crow.glb").instantiate(); c.add_child(b); Mats.dress(b); b.scale = Vector3.ONE * randf_range(1.7, 2.5); c.birds.append({"b": b, "a": randf() * TAU, "r": randf_range(1.6, R), "h": randf_range(1.2, 4.6), "v": randf_range(1.6, 3.2) * (1 if i % 2 else -1), "p": randf() * TAU})
	func _process(dt: float) -> void:
		dt = minf(dt, .05)
		if Field.paused: return
		life -= dt; t += dt; var lift := clampf(1.0 - t * .8, 0, 1) * 9.0 + clampf(1.0 - life * .8, 0, 1) * 12.0
		for q in birds:
			q.a += q.v * dt; var dive := maxf(0.0, sin(t * 1.7 + q.p)) ** 4.0; var b: Node3D = q.b; b.position = Vector3(sin(q.a) * q.r, lerpf(q.h, .7, dive) + lift, cos(q.a) * q.r); b.rotation = Vector3(-.2 + dive * .7, q.a + (PI / 2 if q.v > 0 else -PI / 2), -.45 * signf(q.v)); var s := b.scale.y; b.scale.x = s * (.55 + .5 * absf(sin(t * 11.0 + q.p)))
		if f == 1: var n := Field.nearest(global_position, Data.UNDEAD, 22.0); if n: var w: Vector3 = n.global_position - global_position; w.y = 0; if w.length() > .6: global_position = World.I.ground(global_position + w.normalized() * minf(w.length() * 2.0, 6.0) * dt)
		if life <= 0: queue_free(); return
		beat -= dt; if beat > 0: return
		beat = .5; if randf() < .35: Sfx.at("crows", global_position, -9, randf_range(.95, 1.2))
		for u in Field.within(global_position, Data.UNDEAD, R): u.take(hurt * randf_range(.7, 1.2) * (1.0 if birds.size() < 20 else 1.5), Game.player, {"nb": true, "dot": true, "chill": .8}); if u is Unit and randf() < .3: Fx.blood(u.eye())
		if t < 1.5: return
		for c in Field.corpses_in(global_position, R):
			if done.has(c) or c.def.get("boss", false): continue
			done[c] = true; Fx.burst(c.global_position + Vector3.UP * .4, {"n": 8, "col": Color(.05, .05, .07), "speed": 2.0, "size": .2, "grav": -.6, "add": false, "life": 1.2}); Game.souls += 6 + Game.level; Game.player.ess = minf(Game.max_ess(), Game.player.ess + 6)
			if f == 2:
				var pl: Player = Game.player; var a := randf() * TAU; var to := Forms.on_floor(pl, pl.global_position + Vector3(sin(a), 0, cos(a)) * 2.6); Fx.beam(c.global_position + Vector3.UP, to + Vector3.UP * 2.0, Color(.1, .1, .14), .3, .8); c.global_position = World.I.ground(to); Fx.dust(c.global_position); if full: Forms.up(c)
			return

# ------------------------------------------------------------------ and the cart
class Hearse extends Node3D:
	var way := Vector3.FORWARD; var hurt := 1.0; var room := 6; var speed := 9.0; var left := 34.0; var f := 0; var full := false; var got := 0; var hits := {}; var horse: Puppet; var ring := .0; var again := false; var stopped := false
	static func send(p: Player, d: Vector3, h: float, n: int, form: int, whole: bool, back := false) -> void:
		var c := Hearse.new(); c.way = d; c.hurt = h * (2.0 if form == 1 else 1.0); c.room = n; c.f = form; c.full = whole; c.again = back; c.speed = 19.0 if form == 1 else (6.5 if form == 2 else 10.0); c.left = 46.0 if form == 1 else 32.0; Field.root.add_child(c)
		c.global_position = World.I.ground(p.global_position - d * 7.0 + Vector3(d.z, 0, -d.x) * 1.6); var m := Mats.prop("tc_cart"); c.add_child(m); c.horse = Puppet.new(); c.add_child(c.horse); c.horse.setup("steed"); c.horse.position.z = 2.7; c.horse.param("soul", Fx.SOUL * .4); c.horse.param("rim", Fx.rim(.25)); c.horse.play("run", 1.1); var l := OmniLight3D.new(); l.light_color = Fx.ROT; l.light_energy = 2.2; l.omni_range = 7; c.add_child(l); l.position = Vector3(0, 2.2, .6); Fx.rise(c.global_position); Fx.dust(c.global_position, 2.0, 20); c.look_at(c.global_position - d)
	func _process(dt: float) -> void:
		dt = minf(dt, .05)
		if Field.paused or stopped: return
		var p := global_position + way * speed * dt; left -= speed * dt; ring -= dt; global_position = World.I.ground(p); var g := World.I.grad(p.x, p.z); var slope := g.x * way.x + g.y * way.z; global_basis = Basis(Vector3.UP, atan2(way.x, way.z)) * Basis(Vector3.RIGHT, -atan(slope) + sin(left * 2.6) * .025) * Basis(Vector3.BACK, sin(left * 1.7) * .03)
		if ring <= 0: ring = .9; Sfx.at("bell", global_position, -8, 1.5); Fx.dust(global_position, .9, 6)
		for u in Field.within(global_position + way * 1.8, Data.UNDEAD, 2.1): if not hits.has(u): hits[u] = true; u.take(hurt, Game.player, {"knock": 13.0}); Sfx.at("slam", global_position, -5)
		if f != 1 and got < room: for c in Field.corpses_in(global_position, 5.0): if got < room and not c.def.get("boss", false): got += 1; c.claimed = true; Fx.beam(c.global_position + Vector3.UP * .4, global_position + Vector3.UP * 1.6, Fx.ROT, .05, .5); c.vanish(); Sfx.at("body", global_position, -6)
		if left > 0 and not World.I.inside(p.x + way.x * 3.6, p.y + 1.0, p.z + way.z * 3.6): return
		stopped = true; tip()
	static func out_(q: Vector3, form: int, whole: bool) -> void:
		if Field.root == null: return
		var u := Field.spawn("shade", q, Data.UNDEAD, Game.level); u.life = 50.0 if form == 2 and whole else 25.0; u.appear(); Fx.rise(q)
		if form == 2: u.dmg *= 1.5; u.mhp *= 1.5; u.hp = u.mhp
	func tip() -> void:
		horse.play("idle", 1.0, .2); Sfx.at("crate", global_position, 0); Fx.dust(global_position, 2.0, 22)
		if f != 1:
			for i in maxi(got, 3):
				var a := i * 2.4; var q := Forms.on_floor(Game.player, global_position - way * 2.4 + Vector3(sin(a), 0, cos(a)) * (1.0 + .5 * sqrt(i))); get_tree().create_timer(.2 + i * .1, false).timeout.connect(Hearse.out_.bind(q, f, full))
		elif full and not again: Hearse.send(Game.player, -way, hurt / 2.0, room, f, full, true)
		var tw := create_tween(); tw.tween_interval(1.4); tw.tween_property(self, "scale", Vector3(1, .02, 1), .6).set_ease(Tween.EASE_IN); tw.tween_callback(func(): Fx.dust(global_position, 2.2, 26); queue_free())
