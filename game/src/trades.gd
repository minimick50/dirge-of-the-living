class_name Trades
## What some of them can do besides hit you. The same thing, afterwards, does it for you

static func work(u: Unit, d: float) -> bool:
	match u.def.trade:
		"collect":
			var c := Field.corpse_near(u.global_position, 9.0); u.skill_t = 1.5
			if c == null or c.def.get("boss", false) or c.has_meta("hooked"): return false
			u.skill_t = randf_range(7, 10); u.turn(c.global_position, 1.0); u.busy = u.puppet.play("thrust", .85, .1, true); u.hit_t = -1; Fx.telegraph(c.global_position, 1.0, .7, Color(.8, .65, .4) if u.team == Data.HUMAN else Fx.SOUL); c.set_meta("hooked", true); var body := [c]
			u.later(.7, func():
				if not is_instance_valid(body[0]) or body[0].gone: return
				var p: Vector3 = body[0].global_position; Fx.beam(u.eye(), p + Vector3.UP * .4, Color(.6, .5, .35), .05, .4); Sfx.at("body", p, -3)
				if u.born == Data.HUMAN:
					body[0].claimed = true; body[0].vanish(); u.heal(u.mhp * .15); if u.visible: Game.toast.emit("The cart-man has taken one away", "")
				else: var s := Field.spawn("shade", p + Vector3(.6, 0, .4), u.team, Game.level); s.life = 18.0; s.appear(); Fx.rise(s.global_position))
			return true
		"quicklime":
			var c := Field.corpse_near(u.global_position, 14.0); u.skill_t = 2.0
			if c == null or c.def.get("boss", false): return false
			u.skill_t = randf_range(7, 10); u.turn(c.global_position, 1.0); u.busy = u.puppet.play("slash3", .8, .1, true); u.hit_t = -1; var to := c.global_position; u.later(.5, func(): lob(u, to)); return true
		"rats":
			var kin := "rat" if u.team == Data.HUMAN else "deadrat"; u.skill_t = 2.0
			if Field.units.filter(func(q): return q.kind == kin and q.team == u.team and not q.dead).size() > 5: return false
			u.skill_t = randf_range(9, 12); u.busy = u.puppet.play("summon", 1.2, .1, true); u.hit_t = -1; Sfx.at("rats", u.global_position, -3)
			u.later(.6, func(): for i in 3: var a := i * 2.1 + randf(); var r := Field.spawn(kin, u.global_position + Vector3(sin(a), 0, cos(a)) * 1.5, u.team, u.lv); r.awake = true; r.target = u.target; r.appear())
			return true
		"sew":
			if u.hp > u.mhp * .45: u.skill_t = 1.0; return false
			u.skill_t = 14.0; u.busy = u.puppet.play("cast", .62, .1, true); u.hit_t = -1; Fx.mark(u, 2.1, Fx.HOLY if u.team == Data.HUMAN else Fx.SOUL, 1.5)
			u.later(1.4, func(): if u.puppet.current == "cast": u.heal(u.mhp * .45); Sfx.at("heal", u.global_position, -6); Fx.burst(u.eye(), {"n": 16, "col": Fx.HOLY if u.born == Data.HUMAN else Fx.SOUL, "speed": 2.0, "size": .2, "grav": 2.0, "life": .8}))
			return true
		"bellow":
			if d > 9.0: return false
			u.skill_t = randf_range(10, 14); u.busy = u.puppet.play("roar", 1.0, .1, true); u.hit_t = -1; Fx.telegraph(u.global_position, 8.0, .6, Color(1, .6, .3) if u.team == Data.HUMAN else Fx.SOUL); Sfx.at("monster", u.global_position, 3, .8)
			u.later(.6, func():
				Fx.ring(u.global_position, 8.0, Color(1, .7, .4) if u.team == Data.HUMAN else Fx.SOUL, .5); Fx.shake(.3); Fx.dust(u.global_position, 2.0, 16)
				for q in Field.within(u.global_position, u.team, 8.0):
					if not q is Unit or q.def.get("boss", false): continue
					if u.team == Data.HUMAN: q.lull(1.3)
					else: q.flee = maxf(q.flee, 1.8); q.hit_t = -1; q.busy = 0)
			return true
	return false
static func lob(u: Unit, to: Vector3) -> void:
	var from := u.eye(); var s := 14.0; var k := from.distance_to(to) / s; Proj.fire(u.def.proj, u.team, from, to + Vector3.UP * (4.5 * k * k + .2), s, u.hit(), u, {"splash": u.def.splash, "on_end": burst.bind(u.def.proj, u.team, u.hit(), u.born), "lit": false}); Sfx.at("swing", u.global_position, -6)
static func burst(p: Vector3, _v: Vector3, kind: String, team: int, hurt: float, _born: int) -> void:
	Sfx.at("glass" if kind == "vial" else "crumble", p, -4)
	if kind == "vial": Miasma.at(p, team, 2.9, 4.5, {"hurt": hurt}); return
	Miasma.at(p, team, 3.0, 3.0, {"hurt": hurt, "lime": true})
	if team == Data.HUMAN: for c in Field.corpses_in(p, 3.2): if not c.def.get("boss", false): c.claimed = true; c.vanish()
static func answer(u: Unit, by: Node) -> void:
	## one blow in two, and then his own
	if not is_instance_valid(by) or not by is Node3D or u.cd < -90.0: return
	if u.flat((by as Node3D).global_position) > u.def.rng + 1.2: return
	u.turn(by.global_position, 1.0); u.later(.16, func(): if is_instance_valid(by) and not by.dead and u.flat(by.global_position) < u.def.rng + 1.6: u.busy = u.puppet.play("thrust", 2.1, .05, true); u.hit_t = -1; Sfx.at("hit_metal", u.global_position, -3, 1.3); Fx.burst(u.eye(), {"n": 8, "col": Color(1, .9, .6), "speed": 4.0, "size": .1, "grav": -4.0, "life": .3}); by.take(u.hit() * u.def.parry, u, {"nb": true}))
