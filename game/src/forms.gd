class_name Forms
## What each spell becomes once it listens. cast() answers 1 when it has done everything itself, 0 when the plain spell should still happen, -1 when it could not

static func room(k: String) -> bool: return Game.used() + int(Data.UNITS[k].get("cost", 1)) <= Game.command()
static func up(c: Unit) -> bool:
	## one more of yours, for nothing, if there is room
	if not is_instance_valid(c) or c.gone or c.claimed or c.def.get("boss", false) or not c.def.has("raise") or not room(c.def["raise"]): return false
	Field.raise(c, true); return true
static func shell(p: Player, k: float, t := 12.0) -> void: p.act("summon", 1.4); p.shield = Game.max_hp() * k; p.shield_t = t; Sfx.at("bone_up", p.global_position); p.ribs(1.0, t); Fx.bone(p.global_position + Vector3.UP, 20)
static func on_floor(p: Player, x: Vector3) -> Vector3: return Game.main.deep.near(x) if Game.main.deep.on else World.I.ground(x)

static func cast(p: Player, s: String, r: int, pw: float) -> int:
	if Data.SKILLS[s].t == 3: return Plague.cast(p, s, r, pw)
	var f := Game.form(s); var full := Game.full(s); var team := p.team; var at := p.global_position
	match s + (str(f) if f > 0 else ""):
		"lance1", "lance2":
			p.act("bolt", 1.3 if f == 1 else .95); p.after(.2 if f == 1 else .3, func():
				var o := {"pierce": 12, "r": .7, "leech": Game.stat("leech"), "sp": "lance", "size": .8}; if Game.rank("splinter") > 0: o["on_end"] = p.shards
				var d := p.aim_point - p.hand(); var hurt := 26.0 * pw * (1 + .18 * (r - 1)); Sfx.at("lance", p.hand(), -3, 1.0 if f == 1 else .7); p.kick += Vector2(.022 * f, randf_range(-.008, .008))
				if f == 1:
					var n := 5 if full else 3; for i in n: Proj.fire("lance", team, p.hand(), p.hand() + d.rotated(Vector3.UP, (i - (n - 1) / 2.0) * .11), 34, hurt * .55, p, o.duplicate())
				else: o.merge({"size": 2.1, "r": 1.0, "nail": 2.8, "knock": 0.0, "nail_burst": 36.0 * pw if full else 0.0}, true); Proj.fire("lance", team, p.hand(), p.aim_point, 42, hurt * 2.3, p, o); Fx.shake(.15))
			return 1
		"blast1", "blast2":
			var c := Field.corpse_near(p.ground_aim(26), 7.0); if c == null: c = Field.corpse_near(at, 9.0)
			if c == null: Game.toast.emit("No corpse near your aim", "warn"); p.cds[s] = .5; return -1
			p.act("command", 1.5); var hurt := 52.0 * pw * (1 + .2 * (r - 1)); c.claimed = true; var L: Array = [c]
			if f == 1: for q in Field.corpses_in(c.global_position, 9.0).slice(0, 7): if not q.def.get("boss", false): q.claimed = true; L.append(q)
			for i in L.size(): var body: Unit = L[i]; p.after(.25 + i * .17, func(): if is_instance_valid(body): pop(p, body, hurt * (1.0 if i == 0 and f == 1 else (.6 if f == 1 else .7)), f == 1 and full))
			if f == 2: var q := c.global_position; for i in (3 if full else 2): p.after(.45 + i * .16, func(): var u := Field.spawn("shade", q + Vector3(sin(i * 2.1), 0, cos(i * 2.1)) * 1.2, team, Game.level); u.life = 15.0; u.appear(); Fx.rise(u.global_position))
			return 1
		"armor1": shell(p, .35 + .1 * r); p.thorn = 2 if full else 1; return 1
		"armor2":
			shell(p, .22 + .07 * r); for u in Field.allies(): if u.flat(at) < 18: u.hush = 7.0 + r; Fx.bone(u.eye(), 8); Fx.ring(u.global_position, 1.3, Fx.SOUL, .5); if full: u.heal(u.mhp * .25)
			return 1
		"prison1", "prison2":
			var q := p.ground_aim(22); p.act("raise", 1.6); p.after(.35, func(): _prison(p, q, 3.0 + r, pw, f, full)); return 1
		"storm1": p.act("raise", 1.2); p.storm_t = 11.0 if full else 7.0; Sfx.at("storm", at, 2); p.swirl(); return 1
		"storm2":
			var q := p.ground_aim(20); p.act("raise", 1.2); Sfx.at("storm", q, 2); _weather(p, q, 8.0, 13.0 * pw * (1 + .25 * (r - 1))); if full: p.storm_t = 7.0; p.swirl()
			return 1
		"wall1", "wall2": p.act("raise", 1.6); _wall(p, r, pw, f, full); return 1
		"frenzy2":
			var q := p.ground_aim(28); var i := 0
			for u in Field.allies():
				if u.def.get("rng", 2.0) > 10.0 or u.def.get("fly", false) or u.flat(q) > 40: continue
				var to := on_floor(p, q + Vector3(sin(i * 2.4), 0, cos(i * 2.4)) * (1.0 + sqrt(i) * 1.1)); i += 1; var who: Unit = u; p.after(.1 + (i % 5) * .07, func(): if is_instance_valid(who) and not who.dead: who.leap(to, 2.6, 1.7); if full: who.later(.7, func(): for v in Field.within(who.global_position, team, 2.8): if v is Unit and not v.def.get("boss", false): v.root_t = maxf(v.root_t, 1.8)))
			return 0
		"host1":
			p.act("summon", .9); Sfx.at("quake", at, 2); Fx.sigil(at, 9, .7, 1.5); Fx.shake(.5); var n := 6 if full else 4
			for i in n: var a := i * TAU / n + p.facing; p.after(.3 + i * .14, func(): var u := Field.spawn("oldguard", at + Vector3(sin(a), 0, cos(a)) * 3.4, team, Game.level); u.life = 24.0 + 3.0 * r; u.busy = 1.1; u.puppet.position.y = -2.1; u.create_tween().tween_property(u.puppet, "position:y", 0.0, .9); Fx.rise(u.global_position))
			return 1
		"march1":
			p.act("command", .9); Sfx.at("bell", at, 3, .55); Fx.ring(at, 20, Fx.VOID, 1.2)
			for u in Field.allies(): u.heal(u.mhp * (.1 + .06 * r)); u.hush = 4.0 + r
			for u in Field.within(at, team, 20.0):
				if not u is Unit: continue
				u.curse = maxf(u.curse, 8.0); u.curse_k = maxf(u.curse_k, .28); Fx.mark(u, 2.0 * u.tall, Fx.VOID, 8.0); if full and not u.def.get("boss", false) and randf() < .35: u.flee = 3.0
			return 1
		"march2":
			var back := 0
			for l in Field.lost.duplicate():
				if Game.time - float(l[1]) > (120.0 if full else 30.0) or Game.roster.has(l[0]) or not room(l[0].kind): continue
				Field.lost.erase(l); Game.roster.append(l[0]); var u := Field.conscript(l[0], at + Field.spot(back + 2, p.facing)); u.hp = u.mhp * .6; Fx.rise(u.global_position); back += 1
			if back > 0: Game.toast.emit("%d of them heard you, and came back" % back, "soul"); Game.changed.emit()
			return 0
		"terror2":
			p.act("raise", 1.4); p.after(.35, func():
				Sfx.at("banshee", at, 3, .7); var fw := Vector3(-sin(p.yaw), 0, -cos(p.yaw)); Fx.apparition(World.I.ground(at + fw * 11.0) + Vector3.UP * 5.2, p.yaw, 7.5); Fx.ring(at, 13, Fx.VOID, 1.0); Fx.shake(.3); var t := 2.2 + .5 * r + (1.8 if full else 0.0)
				for u in Field.within(at, team, 13): if u is Unit and not u.def.get("boss", false): u.busy = 0; u.hit_t = -1; u.root_t = maxf(u.root_t, t); u.busy = t; u.target = null; u.puppet.play("cower" if u.puppet.anim.has_animation("cower") else u.def.get("idle", "idle"), .3, .3); if full: u.curse = maxf(u.curse, t + 2.0); u.curse_k = maxf(u.curse_k, .3))
			return 1
		"puppet1", "puppet2":
			if p.aim_unit == null or p.aim_unit.def.get("boss", false) or p.aim_unit.get("champ") != "": Game.toast.emit("Aim at a living soldier" if p.aim_unit == null else "Their will is stronger than yours", "warn"); p.cds[s] = .5; return -1
			p.act("command", 1.2); var L: Array = [p.aim_unit]; var c: Vector3 = p.aim_unit.global_position; var near: Array = Field.within(c, team, 14.0).filter(func(q): return q is Unit and q != p.aim_unit and not q.def.get("boss", false) and q.champ == ""); near.sort_custom(func(a, b): return a.flat(c) < b.flat(c))
			if f == 1: L.append_array(near.slice(0, 2 if full else 1))
			for u in L: u.charm_away(9.0 + 6.0 * r + (6.0 if f == 2 and full else 0.0)); u.busy = 0; Fx.beam(p.hand(), u.eye(), Fx.VOID, .12, .7); if f == 2: u.goodbye = true; if full: u.dmg *= 1.5
			Sfx.at("whisper", c, 3); return 1
		"candle1", "candle2":
			var q := p.ground_aim(16) if f == 2 else at; p.act("raise", 1.4); p.after(.3, func(): Game.main.necro.candle(q, 6.0 + 2.0 * r, 7.0 * pw * (1 + .25 * (r - 1)), f, full)); return 1
		"hand": _hand(p, p.ground_aim(26), 190.0 * pw * (1 + .25 * (r - 1))); return 1
		"rising": return _rising(p, 24.0 + 6.0 * r)
		"lich":
			p.act("roar", 1.0); p.lich_t = 11.0 + 3.0 * r; Fx.pillar(at, Fx.VOID, 14, 1.8, 1.6); Fx.sigil(at, 7, .6, 1.4, Fx.VOID); Fx.shake(.4); Sfx.at("banshee", at, 2, .6); p.crowned(true); if not Game.has("lh_met"): Game.put("lh_met"); Game.director.voice("lh1")
			return 1
	return 0

static func pop(p: Player, c: Unit, hurt: float, feed := false) -> void:
	var q := c.global_position; Fx.explode(q, 6.0); Sfx.at("explode", q, 2); Fx.stop(.05); p.kick += Vector2(.024, 0); Field.harm(q, p.team, 6.0, hurt, p, {"knock": 9.0}); c.remove(); if feed: p.heal(Game.max_hp() * .03); p.ess = minf(Game.max_ess(), p.ess + 5.0)
static func nailed(u: Unit, o: Dictionary, by: Node) -> void:
	## it goes through him and into the ground
	var t: float = o.nail; o.nail = 0.0; o.pierce = 0; if not u.def.get("boss", false): u.root_t = maxf(u.root_t, t); u.busy = 0; u.hit_t = -1
	var q := u.global_position; var m := Mats.prop("fx_lance"); Fx.where().add_child(m); m.global_position = q + Vector3(0, 1.3, 0); m.rotation = Vector3(-1.25, randf() * TAU, 0); m.scale = Vector3.ONE * 1.9; var tw := m.create_tween(); tw.tween_interval(t); tw.tween_property(m, "position:y", q.y - 2.2, .4); tw.tween_callback(m.queue_free); Fx.dust(q, 1.0, 10); Sfx.at("hit_metal", q, 0, .6)
	var b: float = o.get("nail_burst", 0.0); if b <= 0: return
	await Fx.get_tree().create_timer(1.1, false).timeout; if not is_instance_valid(m) or not is_instance_valid(by): return
	Fx.explode(q, 4.5); Fx.bone(q + Vector3.UP, 26); Sfx.at("explode", q, 0, 1.2); Field.harm(q, Data.UNDEAD, 4.5, b, by, {"knock": 8.0}); m.queue_free()
static func _prison(p: Player, q: Vector3, t: float, pw: float, f: int, full: bool) -> void:
	Sfx.at("bone_up", q); var R := 5.0
	if f == 2:
		Fx.ring(q, 13, Fx.SOUL, .5, 0)
		for u in Field.within(q, p.team, 13.0):
			if not u is Unit or u.def.get("boss", false) or u.tall > 1.6: continue
			var a := u.global_position as Vector3; var b := q + (a - q).normalized() * minf(a.distance_to(q), 2.6); var who: Unit = u; Fx.beam(a + Vector3.UP, q + Vector3.UP, Fx.SOUL, .08, .4); u.create_tween().tween_method(func(k: float): var w := a.lerp(b, k); who.global_position = World.I.walk(who.global_position, Vector2(w.x - who.global_position.x, w.z - who.global_position.z), who.radius), 0.0, 1.0, .34)
		await Fx.get_tree().create_timer(.36, false).timeout; if not is_instance_valid(p): return
	if f == 2: p.cage(q, R, t)
	for u in Field.within(q, p.team, R): u.take(14.0 * pw, p); if u is Unit: u.root_t = t * (.4 if u.def.get("boss", false) else 1.0); if f == 2 and full: u.curse = maxf(u.curse, t); u.curse_k = maxf(u.curse_k, .33)
	if f != 1: return
	var n := Node3D.new(); Fx.where().add_child(n); n.global_position = q; for i in 22: var a := i / 22.0 * TAU; var w := q + Vector3(sin(a), 0, cos(a)) * R; p.spike(Vector3(sin(a) * R, World.I.h(w.x, w.z) - q.y, cos(a) * R) if not Game.main.deep.on else Vector3(sin(a) * R, 0, cos(a) * R), a + PI * (.72 if i % 2 else .86), .34, 3.0 + .5 * (i % 2), t, n)
	Fx.dust(q, R, 24); Fx.shake(.3); Fx.sigil(q, R, .3, t * .8, Color(.9, .25, .15)); n.create_tween().tween_property(n, "rotation:y", TAU * t * .3, t); var gone := 0.0
	while gone < t:
		await Fx.get_tree().create_timer(.5, false).timeout; gone += .5; if not is_instance_valid(n) or not is_instance_valid(p): return
		for u in Field.within(q, p.team, R): u.take(9.0 * pw, p, {"nb": true, "dot": true}); Fx.blood(u.eye())
	if full: for c in Field.corpses_in(q, R + .8): up(c)
	n.queue_free()
static func _weather(p: Player, q: Vector3, t: float, hurt: float) -> void:
	var n: Node3D = p.swirl(Fx.where()); n.global_position = q; n.scale = Vector3.ONE * .1; n.create_tween().tween_property(n, "scale", Vector3.ONE, .5); var k := 0.0; var l := OmniLight3D.new(); l.light_color = Fx.SOUL; l.light_energy = 2.4; l.omni_range = 10; l.position.y = 2; n.add_child(l)
	while t > 0:
		await Fx.get_tree().process_frame; if not is_instance_valid(n) or not is_instance_valid(p): return
		if Fx.get_tree().paused: continue
		var dt := minf(p.get_process_delta_time(), .05); t -= dt; k -= dt; n.rotation.y += dt * 7.0; if t < .5: n.scale = Vector3.ONE * maxf(t * 2.0, .02)
		if k <= 0: k = .35; Field.harm(q, p.team, 6.5, hurt, p, {"knock": -1.2, "nb": true}); Fx.bone(q + Vector3(randf_range(-4, 4), 1, randf_range(-4, 4)), 5)
	n.queue_free()
static func _wall(p: Player, r: int, pw: float, f: int, full: bool) -> void:
	var yaw := p.yaw; var fw := Vector3(-sin(yaw), 0, -cos(yaw)); var life := 5.0 + 2.0 * r; var team := p.team; Fx.shake(.3); Sfx.at("bone_up", p.global_position, 2)
	if f == 1:
		for j in (3 if full else 1):
			var d := fw.rotated(Vector3.UP, [0.0, .42, -.42][j]); var id := "rib%d_%d" % [Time.get_ticks_msec(), j]
			for i in 13 + 2 * r:
				var q := World.I.ground(p.global_position + d * (2.2 + i * 1.05)); p.after(i * .035, func():
					for s in [1, -1]: p.spike(q + d.rotated(Vector3.UP, PI / 2) * .5 * s, atan2(d.x, d.z) + PI / 2 * s, .3, 2.2 + .9 * absf(sin(i * 1.7)), life)
					Field.harm(q, team, 1.5, 34.0 * pw, p, {"knock": 10.0, "nb": true}); Fx.dust(q, .9, 5); if i % 4 == 0: Sfx.at("bone_up", q, -6))
				if i > 1: World.I.add_circle(q.x, q.z, .6, q.y + 2.4, id)
			p.get_tree().create_timer(life, false).timeout.connect(func(): World.I.remove(id); World.I.open.erase(id))
		return
	var c := p.ground_aim(18); var sd := Vector3(fw.z, 0, -fw.x); var n := 6 + r; var id := "rib%d" % Time.get_ticks_msec(); var L: Array = []; life = 3.2
	for i in n:
		var q := World.I.ground(c + sd * (i - (n - 1) / 2.0) * 1.05); var m := Mats.prop("fx_rib"); Fx.where().add_child(m); var h := 4.4 + .6 * (i % 2); m.scale = Vector3.ONE * h; m.global_position = q + Vector3(0, -h * 1.1, 0); m.rotation = Vector3(-.06, atan2(fw.x, fw.z), 0); m.create_tween().tween_property(m, "position:y", q.y - .12, .16).set_trans(Tween.TRANS_BACK); L.append(m); World.I.add_circle(q.x, q.z, .62, q.y + 3.2, id); Field.harm(q, team, 1.3, 12.0 * pw, p, {"knock": 7.0})
	await p.get_tree().create_timer(life, false).timeout; World.I.remove(id); World.I.open.erase(id); if not is_instance_valid(p): return
	for m in L: if is_instance_valid(m): var tw: Tween = m.create_tween(); tw.tween_property(m, "rotation:x", 1.42, .34).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); tw.tween_interval(1.2); tw.tween_property(m, "position:y", m.position.y - 1.4, .5); tw.tween_callback(m.queue_free)
	await p.get_tree().create_timer(.34, false).timeout; if not is_instance_valid(p): return
	Sfx.at("slam", c + fw * 2.4, 4); Fx.shake(.6); var hit := []
	for i in n:
		for k in [1.2, 3.0, 4.6]:
			var q: Vector3 = c + sd * (i - (n - 1) / 2.0) * 1.05 + fw * k; if i % 2 == 0: Fx.dust(World.I.ground(q), 1.4, 8)
			for u in Field.within(q, team, .9): if not u in hit: hit.append(u); u.take(62.0 * pw, p, {"nb": true}); if u is Unit and full and not u.def.get("boss", false) and not u.dead: u.root_t = maxf(u.root_t, 2.6); u.busy = 0; u.hit_t = -1
static func _hand(p: Player, q: Vector3, hurt: float) -> void:
	p.act("summon", .8); q = World.I.ground(q); if not Game.has("hd_met"): Game.put("hd_met"); Game.director.voice("hd1")
	var yaw := p.yaw + PI; var fw := Vector3(sin(yaw), 0, cos(yaw)); var foot := World.I.ground(q - fw * 5.4); var m := Mats.prop("fx_hand"); Fx.where().add_child(m); m.scale = Vector3(12.6, 9.2, 11.0); m.global_position = foot + Vector3(0, -8.8, 0); m.rotation = Vector3(-.12, yaw, 0); Fx.sigil(foot, 3.4, .5, 2.0); Fx.sigil(q, 7.5, .4, 1.4); Sfx.at("quake", foot, 5); Fx.shake(.7); for i in 5: Fx.dust(foot + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), 2.4, 12)
	var l := OmniLight3D.new(); l.light_color = Fx.SOUL; l.light_energy = 4.0; l.omni_range = 14; Fx.where().add_child(l); l.global_position = foot + Vector3(0, 1.2, 0) - fw * 2.0
	var tw := m.create_tween(); tw.tween_property(m, "position:y", foot.y - .7, .62).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK); tw.tween_property(m, "rotation:x", -.34, .4).set_ease(Tween.EASE_IN_OUT); tw.tween_property(m, "rotation:x", 1.42, .24).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func():
		Fx.shake(1.0); Fx.stop(.09); Sfx.at("slam", q, 8, .6); Sfx.at("explode", q, 3, .6); Fx.ring(q, 9, Fx.SOUL, .7); Fx.dust(q, 6, 34); Fx.bone(q + Vector3.UP, 30); for i in 6: Fx.dust(q + Vector3(sin(i * 1.05), 0, cos(i * 1.05)) * 5.0, 2.6, 10)
		if is_instance_valid(p): for u in Field.within(q, p.team, 7.5): u.take(hurt, p, {"nb": true, "knock": 13.0}); if u is Unit and not u.def.get("boss", false) and not u.dead: u.root_t = maxf(u.root_t, 2.2))
	tw.tween_interval(1.5); tw.tween_property(m, "position:y", foot.y - 5.0, 1.1).set_ease(Tween.EASE_IN); tw.parallel().tween_property(l, "light_energy", 0.0, 1.0); tw.tween_callback(m.queue_free); tw.tween_callback(l.queue_free)
static func _rising(p: Player, t: float) -> int:
	var L := Field.corpses_in(p.global_position, 30.0).filter(func(c): return c.def.has("raise") and not c.def.get("boss", false)); if L.size() < 2: Game.toast.emit("There is nobody here to get up", "warn"); p.cds["rising"] = .5; return -1
	p.act("raise", .7); Sfx.at("bell", p.global_position, 4, .5); Sfx.at("quake", p.global_position, 2); Fx.shake(.6); Fx.ring(p.global_position, 30, Fx.SOUL, 1.6); Fx.sigil(p.global_position, 8, .6, 1.6); if not Game.has("up_met"): Game.put("up_met"); Game.director.voice("up1")
	for i in mini(L.size(), 24):
		var c: Unit = L[i]; c.claimed = true; p.after(.4 + i * .07, func():
			if not is_instance_valid(c) or c.gone: return
			var e := {"kind": c.def["raise"], "src": c.kind if c.kind != "civ" else "peasant", "body": c.def.m, "vary": c.person.get("vary", 0.0), "name": c.person.get("name", ""), "epi": "", "lv": 0, "kills": 0}; var u := Unit.new(); Field.root.add_child(u); u.setup(e.kind, Data.UNDEAD, Game.level, {}, e, c); u.global_position = c.global_position; u.rotation.y = c.rotation.y; u.home = u.global_position; u.temp = true; u.life = t; Field.units.append(u); u.arise(c); Field.corpses.erase(c); Fx.rise(u.global_position); Sfx.at("raise", u.global_position, -9))
	return 1
static func again(k: String, at: Vector3, left: float) -> void:
	## nobody has told it that it may stop
	await Fx.get_tree().create_timer(.9, false).timeout; if not is_instance_valid(Field.root) or not is_instance_valid(Game.player): return
	var u := Field.spawn(k, at, Data.UNDEAD, Game.level); u.life = left; u.def["again"] = true; u.appear(); Fx.rise(at)
static func catching(u: Unit) -> void:
	## it goes to whoever is standing nearest
	var L: Array = Field.within(u.global_position, Data.UNDEAD, 10.0).filter(func(q): return q is Unit and q != u and q.curse <= 0); L.sort_custom(func(a, b): return a.flat(u.global_position) < b.flat(u.global_position))
	for q in L.slice(0, 3): q.curse = 10.0; q.curse_k = u.curse_k; q.hex = 1; Fx.beam(u.eye(), q.eye(), Fx.VOID, .1, .5); Fx.mark(q, 2.0 * q.tall, Fx.VOID, 10.0)
	if Game.full("curse"): Fx.ring(u.global_position, 4.5, Fx.VOID, .5); Field.harm(u.global_position, Data.UNDEAD, 4.5, 26.0 * Game.power(), Game.player, {"nb": true})
