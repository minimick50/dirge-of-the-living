class_name Aloft extends Node
## What the living do about it. They take it in turns to be the one who shoots at her

const POSTS := [Vector2(69, 332), Vector2(-434, 129), Vector2(-350, -59), Vector2(-201, -154), Vector2(114, -438), Vector2(254, -230), Vector2(360, -324), Vector2(343, 164)]
const BAGS := [["Fair Weather", 1, 0.0, 330.0], ["Second Opinion", 2, 0.0, 380.0], ["Mister Tuppy", 3, 0.0, 360.0], ["Hold On", 4, 0.0, 360.0], ["The Turnip", 5, 0.0, 390.0]]
var main: Node; var posts: Array = []; var bags: Array = []; var gale := {}; var bolts: Array = []; var mines: Array = []; var fallers: Array = []; var t := 0.0; var busy := false; var ghp := 1.0

func up() -> bool: return main.wyrm.raised()
func posts_left() -> int: return range(POSTS.size()).filter(func(i): return not Game.has("sk%d" % i)).size()
func bags_left() -> int: return range(BAGS.size()).filter(func(i): return not Game.has("sb%d" % i)).size()
func done() -> bool: return Game.has("gale")
func tally() -> int: return POSTS.size() - posts_left() + int(done())
func place() -> void:
	posts = []; bags = []; gale = {}; bolts = []; mines = []; fallers = []; var W: World = main.world; W.remove("wypost"); W.open.erase("wypost"); busy = false; if not up(): return
	for i in POSTS.size():
		if Game.has("sk%d" % i): continue
		var o: Vector3 = W.at(POSTS[i].x, POSTS[i].y); var m := Mats.prop("wy_post"); m.add_to_group("state"); main.add_child(m); m.global_position = o - Vector3(0, .15, 0); m.rotation.y = i * 1.3; var b := Mats.prop("ballista"); b.add_to_group("state"); main.add_child(b); b.global_position = o + Vector3(0, 2.85, 0); b.scale = Vector3.ONE * .86; W.add_circle(o.x, o.z, 1.9, o.y + 2.6, "wypost"); var c: Array = []
		for k in 2: var a := Puppet.new(); a.add_to_group("state"); main.add_child(a); a.setup(["guard_b", "archer"][k], "", "" if k == 0 else "bow"); a.be(randf_range(.1, 1.0)); a.global_position = o + Vector3([-1.0, 1.1][k], 2.52, [-.9, .8][k]).rotated(Vector3.UP, i * 1.3); a.play("idle", 1.0, 0); c.append(a)
		posts.append({"i": i, "p": o + Vector3(0, 4.2, 0), "m": m, "b": b, "crew": c, "hp": 1.0, "cd": randf_range(1, 3), "wind": 0.0, "to": Vector3.ZERO})
		var id := i; main.thing(o, 4.4, "Cut the string", func(): cut(id), func(): return not Game.has("sk%d" % id) and not main.wyrm.on and main.fight_hold <= 0, Color(1, .5, .3))
	for i in BAGS.size(): if not Game.has("sb%d" % i): _bag(i)
	if bags_left() == 0 and not done(): _second()
func _bag(i: int) -> void:
	var g: float = deg_to_rad([0.0, 150.0, 210.0, 270.0, 330.0, 30.0][BAGS[i][1]] + BAGS[i][2]); var R: float = BAGS[i][3]; var o := Vector3(cos(g) * R, 0, sin(g) * R); o.y = main.world.h(o.x, o.z) + 44.0 + 6.0 * (i % 3); var m := Mats.prop("wy_balloon"); m.add_to_group("state"); main.add_child(m); m.global_position = o; var c: Array = []
	for k in 2: var a := Puppet.new(); m.add_child(a); a.setup(["archer_b", "clerk"][k], "", ["bow", ""][k]); a.be(randf_range(.1, 1.0)); a.position = Vector3([-.45, .5][k], .15, 0); a.play("idle_bow" if k == 0 else "idle", 1.0, 0); c.append(a)
	var l := OmniLight3D.new(); l.light_color = Color(1, .7, .35); l.light_energy = 5.0; l.omni_range = 16.0; m.add_child(l); l.position.y = 4.6; bags.append({"i": i, "o": o, "m": m, "crew": c, "hp": 1.0, "cd": 2.0, "f": randf() * 9.0})
func _second() -> void:
	## there was a first one
	var o := Vector3(0, 78, 0); var m := Mats.prop("wy_second"); m.add_to_group("state"); main.add_child(m); m.global_position = o; var a := Puppet.new(); m.add_child(a); a.setup("captain", "", ""); a.position = Vector3(0, .15, .3); a.play("idle_guard", 1.0, 0); var B := []
	for s in [-1, 1]: var b := Mats.prop("ballista"); m.add_child(b); b.position = Vector3(s * 1.5, .75, -.1); b.scale = Vector3.ONE * .5; B.append(b)
	var l := OmniLight3D.new(); l.light_color = Color(1, .66, .3); l.light_energy = 9.0; l.omni_range = 26.0; m.add_child(l); l.position.y = 7.0; gale = {"m": m, "a": a, "b": B, "hp": minf(ghp + .3, 1.0), "on": false, "p": o, "g": 0.0, "cd": 3.0, "n": 0, "half": false, "mt": 6.0, "d": false}
func markers() -> Array:
	if not up() or not main.wyrm.on: return []
	var o := []; var pp: Vector3 = main.wyrm.pos
	for b in bags: if b.hp > 0: o.append({"pos": b.m.global_position, "col": Color(1, .8, .4), "s": 6.0})
	for q in posts: if q.hp > 0 and pp.distance_to(q.p) < 240.0: o.append({"pos": q.p, "col": Color(1, .4, .25), "s": 5.0})
	if not gale.is_empty() and not gale.d: o.append({"pos": gale.m.global_position, "col": Color(1, .55, .15), "s": 9.0})
	return o

# ------------------------------------------------------------------ each frame
func update(dt: float) -> void:
	if not up(): return
	t += dt; var W: Wyrm = main.wyrm; _bolts(dt); _fallers(dt)
	for b in bags: if b.hp > 0: b.m.global_position = b.o + Vector3(sin(t * .13 + b.f) * 7.0, sin(t * .4 + b.f) * 1.6, cos(t * .11 + b.f) * 7.0); b.m.rotation.y = t * .05 + b.f
	if not W.on or W.state != "air": return
	for q in posts:
		if q.hp <= 0: continue
		var d: Vector3 = W.pos - q.p; var L := d.length(); if L > 150.0: continue
		if not Game.has("ws1") and L < 90.0 and not Sfx.speaking(): Game.put("ws1"); main.director.voice("ws1")
		var to: Vector3 = _lead(q.p, 88.0) - q.p; q.b.rotation = Vector3(clampf(-atan2(to.y, Vector2(to.x, to.z).length()), -1.2, .2), atan2(to.x, to.z), 0); q.cd -= dt
		if q.wind > 0:
			q.wind -= dt; if q.wind <= 0: _loose(q.p + d.normalized() * 1.4, 88.0, .08)
		elif q.cd <= 0 and L < 132.0 and main.world.clear(q.p + d.normalized() * 3.0, W.pos, 4.0): q.cd = randf_range(3.2, 4.6); q.wind = .85; Sfx.at("creak", q.p, 8); Fx.light(q.p + Vector3.UP, Color(1, .35, .15), 9, .8, 14); _warn(q.p)
	for b in bags:
		if b.hp <= 0: continue
		var L: float = b.m.global_position.distance_to(W.pos); b.cd -= dt; if L < 75.0 and b.cd <= 0: b.cd = randf_range(1.6, 2.8); var a: Puppet = b.crew[0]; var o := a.global_position + Vector3(0, 1.4, 0); a.play("bow", 1.6, .1, true); a.global_rotation.y = atan2(W.pos.x - o.x, W.pos.z - o.z); get_tree().create_timer(.7, false).timeout.connect(func(): if b.hp > 0 and W.on: _arrow(o))
		if L < 120.0 and not Game.has("ws2") and not Sfx.speaking(): Game.put("ws2"); main.director.voice("ws2")
	if not gale.is_empty() and not gale.d: _duel(dt)
func _lead(o: Vector3, sp: float) -> Vector3: var W: Wyrm = main.wyrm; return W.pos + W.vel * (o.distance_to(W.pos) / sp)
func _warn(p: Vector3) -> void: if Game.hud: var d: Vector3 = p - main.wyrm.pos; Game.hud.hurt_from(atan2(-d.x, -d.z), .8)
func _arrow(o: Vector3) -> void: Proj.fire("arrow", Data.HUMAN, o, _lead(o, 50.0), 50.0, 1.0, null, {}); Sfx.at("bow", o, 0)
func _loose(o: Vector3, sp: float, k: float, spread := 0.0) -> void:
	var to := _lead(o, sp) + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spread; var m := Mats.prop("fx_lance"); Fx.where().add_child(m); m.scale = Vector3(1.6, 1.6, 2.6); m.global_position = o; var v := (to - o).normalized() * sp; m.look_at(o + v, Vector3.UP if absf(v.normalized().y) < .95 else Vector3.RIGHT); var tr := Fx.emitter({"n": 20, "loop": true, "pic": "smoke", "col": Color(1, .7, .4, .5), "speed": .3, "size": .7, "grav": 0.0, "life": .6}); m.add_child(tr); tr.emitting = true; bolts.append({"m": m, "v": v, "t": 3.0, "k": k}); Sfx.at("thunk", o, 6)
func _bolts(dt: float) -> void:
	var W: Wyrm = main.wyrm
	for b in bolts:
		if not is_instance_valid(b.m): b.t = 0.0; continue
		b.t -= dt; var a: Vector3 = b.m.global_position; b.m.global_position += b.v * dt
		if W.on and Geometry3D.get_closest_point_to_segment(W.pos, a, b.m.global_position).distance_to(W.pos) < 3.0: W.hurt(b.k); b.t = 0.0; Fx.burst(W.pos, {"n": 26, "col": Color(1, .8, .5), "speed": 8.0, "size": .3, "grav": -5.0, "life": .5})
		if b.t <= 0: b.m.queue_free()
	bolts = bolts.filter(func(b): return b.t > 0 and is_instance_valid(b.m))
	for n in mines:
		if not is_instance_valid(n.m): n.t = 0.0; continue
		n.t -= dt; n.arm -= dt; n.m.global_position += Vector3(sin(t + n.f), -.8, cos(t * .8 + n.f)) * dt
		if W.on and n.arm <= 0 and n.m.global_position.distance_to(W.pos) < 6.5: n.t = 0.0; W.hurt(.06); Fx.explode(n.m.global_position, 5.0); Sfx.at("explode", n.m.global_position, 4)
		if n.t <= 0: n.m.queue_free()
	mines = mines.filter(func(n): return n.t > 0 and is_instance_valid(n.m))
func burnt(m: Vector3, d: Vector3, L: float, dt: float) -> void:
	## anything made of sticks and silk
	var hit := func(p: Vector3, r: float) -> bool: var q := p - m; var a := q.dot(d); return a > 0 and a < L + 6.0 and (q - d * a).length() < r + a * .05
	for q in posts: if q.hp > 0 and hit.call(q.p - Vector3(0, 1.2, 0), 3.6): q.hp -= dt * 1.25; Fx.burst(q.p, {"n": 8, "pic": "flame", "col": Color(1, .6, .2, .8), "speed": 3.0, "size": 1.0, "grav": 3.0, "life": .6}); if q.hp <= 0: _gone(q)
	for b in bags: if b.hp > 0 and (hit.call(b.m.global_position + Vector3(0, 9.0, 0), 5.4) or hit.call(b.m.global_position + Vector3(0, 1, 0), 2.6)): b.hp -= dt * .8; if b.hp <= 0: _burst(b)
	if not gale.is_empty() and gale.on and not gale.d and (hit.call(gale.m.global_position + Vector3(0, 15.0, 0), 8.4) or hit.call(gale.m.global_position + Vector3(0, 1, 0), 3.4)): gale.hp -= dt * .09; ghp = gale.hp; Fx.burst(gale.m.global_position + Vector3(randf_range(-6, 6), randf_range(9, 20), randf_range(-6, 6)), {"n": 8, "pic": "flame", "col": Color(1, .6, .2, .8), "speed": 3.0, "size": 1.4, "grav": 3.0, "life": .7}); if gale.hp <= 0: _down()
	for n in mines: if hit.call(n.m.global_position, 1.8): n.t = 0.0; Fx.explode(n.m.global_position, 4.0); Sfx.at("explode", n.m.global_position, 0)
func cut(i: int) -> void: for q in posts: if q.i == i and q.hp > 0: Sfx.at("thunk", q.p, 2); _gone(q)
func _gone(q: Dictionary) -> void:
	q.hp = 0.0; Game.put("sk%d" % q.i); Game.gain(60 + 22 * Game.level); Game.souls += 60 + 8 * Game.level; var n := posts_left(); Game.toast.emit("%d post%s left" % [n, "" if n == 1 else "s"] if n > 0 else "There is nobody left down there who will load one", "quest"); Sfx.at("explode", q.p, 4); Fx.explode(q.p, 5.0); q.b.queue_free(); for a in q.crew: if is_instance_valid(a): a.queue_free()
	main.fire(q.p - Vector3(0, 4.0, 0), 1.0); for k in 2: var u := Field.spawn(["guard", "archer"][k], q.p + Vector3(3 - k * 6, 0, 3), Data.HUMAN, maxi(12, Game.level - 2)); u.flee = 14.0; u.worth = .4
	if n == 0: Game.points += 1; Game.toast.emit("+1 skill point", "soul")
	Game.changed.emit()
func _burst(b: Dictionary) -> void:
	b.hp = 0.0; Game.put("sb%d" % b.i); Game.gain(100 + 34 * Game.level); Game.souls += 120 + 12 * Game.level; var m: Node3D = b.m; var a := m.global_position; var g: Vector3 = main.world.ground(a + Vector3(8, 0, 5)); Sfx.at("explode", a, 5); Fx.explode(a + Vector3(0, 9, 0), 9.0); Fx.shake(.5); for k in 3: Fx.flame(Vector3(sin(k * 2.1) * 2.6, 8.0 + k * 2.0, cos(k * 2.1) * 2.6), 3.2, m)
	for c in b.crew: _jump(c, a)
	var tw := m.create_tween(); tw.tween_method(func(k: float): m.global_position = a.lerp(g, k * k * .7 + k * .3); m.rotation.z = sin(k * 9.0) * .3 + k * .5; m.scale = Vector3(1.0 - k * .25, 1.0 - k * .45, 1.0 - k * .25), 0.0, 1.0, 6.0); tw.tween_callback(func(): Fx.explode(g, 5.0); Sfx.at("slam", g, 2); Fx.dust(g, 5, 40); m.queue_free())
	var n := bags_left(); Game.toast.emit("The %s is down.   %s" % [(BAGS[b.i][0] as String).trim_prefix("The "), "%d still up" % n if n > 0 else "That is all of them"], "quest"); if n == 4: main.director.voice("ws4")
	elif n == 2: main.director.voice("ws3")
	if n == 0 and not done(): get_tree().create_timer(7.0, false).timeout.connect(func(): if gale.is_empty(): _second(); Game.toast.emit("Something very large has come up over the lake", "quest"))
	Game.save_game()
func _jump(c: Node3D, a: Vector3) -> void:
	## the Captain had insisted on it. They had all laughed
	var o := c.global_position; c.get_parent().remove_child(c); main.add_child(c); c.add_to_group("state"); c.global_position = o; if c is Puppet: c.play("wave", 1.6, .2); var m := MeshInstance3D.new(); var q := SphereMesh.new(); q.radius = 1.7; q.height = 2.0; q.is_hemisphere = true; q.radial_segments = 14; q.rings = 6; m.mesh = q; var mt := StandardMaterial3D.new(); mt.albedo_color = Color(.96, .7, .3); mt.cull_mode = BaseMaterial3D.CULL_DISABLED; m.material_override = mt; c.add_child(m); m.position.y = 3.2; fallers.append({"n": c, "v": Vector3(a.x, 0, a.z).normalized().rotated(Vector3.UP, randf_range(-1, 1)) * randf_range(2, 4), "t": 0.0, "c": m})
func _fallers(dt: float) -> void:
	for f in fallers:
		if not is_instance_valid(f.n): f.t = 99.0; continue
		f.t += dt; var p: Vector3 = f.n.global_position; var y: float = main.world.h(p.x, p.z)
		if p.y > y + .1: p += (f.v + Vector3(sin(t * 1.3) * .8, -5.4 if f.t > .7 else -11.0, 0)) * dt; p.y = maxf(p.y, y); f.n.global_position = p; f.c.scale = Vector3.ONE * clampf(f.t * 1.4 - .3, .05, 1.0)
		elif f.t < 90.0:
			f.t = 97.0; if is_instance_valid(f.c): f.c.queue_free()
		else: p += f.v.normalized() * 4.6 * dt; f.n.global_position = main.world.ground(p); f.n.rotation.y = atan2(f.v.x, f.v.z); if f.n is Puppet: f.n.play("run", 1.3); if f.t > 104.0: f.n.queue_free()
	fallers = fallers.filter(func(f): return f.t < 104.0 and is_instance_valid(f.n))

# ------------------------------------------------------------------ the Second Wind
func _duel(dt: float) -> void:
	var W: Wyrm = main.wyrm; var G := gale; var o: Vector3 = G.m.global_position; var L := o.distance_to(W.pos)
	if not G.on:
		G.m.global_position = Vector3(sin(t * .06) * 40.0, 78.0 + sin(t * .3) * 2.0, cos(t * .06) * 40.0); G.p = G.m.global_position; if L < 110.0 and not Sfx.speaking(): G.on = true; Sfx.play_music("gale", .8); main.director.voice("ws5"); main.hud.banner("The Second Wind", "Captain Harriet Gale, of the College Balloon Corps", "", 3.0)
		return
	main.fight_hold = 3.0; G.g += dt * (.2 if not G.half else .3); var c := Vector3(sin(G.g) * 95.0, 74.0 + sin(G.g * 2.3) * 16.0, cos(G.g * .8) * 95.0); var y: float = main.world.h(o.x, o.z) + 26.0; c.y = maxf(c.y, y); G.m.global_position = o.lerp(c, 1.0 - exp(-dt * .5)); G.m.rotation.y = lerp_angle(G.m.rotation.y, atan2(W.pos.x - o.x, W.pos.z - o.z), 1.0 - exp(-dt * 1.2)); G.m.rotation.z = sin(t * .9) * .04
	for b in G.b: b.rotation.x = clampf(-atan2(W.pos.y - o.y, Vector2(W.pos.x - o.x, W.pos.z - o.z).length()), -1.1, .8)
	G.cd -= dt; G.mt -= dt
	if G.cd <= 0 and L < 190.0:
		var n := 2 if not G.half else 3; G.cd = 3.2 if not G.half else 2.7; Sfx.at("creak", o, 10); Fx.light(o + Vector3(0, 2, 0), Color(1, .35, .15), 14, .8, 22); _warn(o)
		for k in n: get_tree().create_timer(.75 + k * .28, false).timeout.connect(func(): if not gale.is_empty() and not gale.d and W.on: _loose(gale.m.global_position + Vector3(0, 1.4, 0), 96.0, .06, 1.5 * k))
	if G.mt <= 0 and L < 160.0:
		G.mt = 7.5 if not G.half else 5.5; Sfx.at("fizz", o, 6)
		for k in 4 if not G.half else 6: var m := Mats.prop("dg_light"); m.scale = Vector3.ONE * 2.6; Fx.where().add_child(m); var a: Vector3 = W.pos + W.vel * randf_range(1.0, 2.2) + Vector3(randf_range(-16, 16), randf_range(-3, 14), randf_range(-16, 16)); a.y = maxf(a.y, main.world.h(a.x, a.z) + 8.0); m.global_position = o; m.create_tween().tween_property(m, "global_position", a, 1.1).set_ease(Tween.EASE_OUT); var l := OmniLight3D.new(); l.light_color = Color(1, .4, .15); l.light_energy = 4.0; l.omni_range = 14.0; m.add_child(l); mines.append({"m": m, "t": 14.0, "f": k * 1.7, "arm": 2.4})
	if G.hp < .5 and not G.half: G.half = true; main.director.voice("ws6"); Fx.shake(.4)
func bar() -> Array:
	## for the top of the screen
	return [clampf(gale.hp, 0, 1), "The Second Wind", "Captain Harriet Gale"] if not gale.is_empty() and gale.on and not gale.d and main.wyrm.on else []
func _down() -> void:
	## it is only down
	var G := gale; G.d = true; G.hp = 0.0; busy = true; main.wyrm.dodge = 20.0; for n in mines: n.t = 0.0
	var m: Node3D = G.m; var a := m.global_position; var g: Vector3 = main.world.ground(a * .4); Sfx.at("explode", a, 8); Fx.explode(a + Vector3(0, 15, 0), 14.0); Fx.shake(1.0); Fx.slow(.4, .6); for k in 5: Fx.flame(Vector3(sin(k * 1.3) * 4.0, 13.0 + k * 2.2, cos(k * 1.3) * 4.0), 5.0, m)
	Sfx.play_music("softly", 1.0); main.director.voice("ws7"); var tw := m.create_tween(); tw.tween_method(func(k: float): m.global_position = a.lerp(g, k * k * .8 + k * .2); m.rotation.z = sin(k * 11.0) * .35 + k * .4; m.scale = Vector3(1.0 - k * .3, 1.0 - k * .5, 1.0 - k * .3), 0.0, 1.0, 9.0)
	await get_tree().create_timer(5.6, false).timeout; if gale.is_empty(): return
	var W: Wyrm = main.wyrm
	if W.kept():
		G.a.visible = false; main.director.voice("ws9"); if W.on: Sfx.at("wyrm", W.pos, 0, 1.2)
		Game.toast.emit("She has gone and caught her", "quest"); await get_tree().create_timer(4.5, false).timeout; Game.give("ch44"); Game.toast.emit("Somebody has left marigolds at your gate. There is a note. It says: thank you for bringing her", "quest")
	else:
		await get_tree().create_timer(3.6, false).timeout; var e := {"kind": "b_wenna", "src": "archer", "name": "Captain Harriet Gale", "epi": "said that it was only down", "lv": 0, "kills": 12, "id": Game.next_id, "bound": "gale", "body": "captain", "vary": .4}; Game.next_id += 1; Game.roster.append(e); Game.raised += 1; Game.toast.emit("Captain Gale is yours, and costs no command", "soul"); Sfx.ui("raise", 2); main.director.voice("ws10")
	await get_tree().create_timer(1.6, false).timeout; if is_instance_valid(m): Fx.explode(m.global_position, 9.0); Sfx.at("slam", m.global_position, 6); m.queue_free()
	Game.put("gale", int(Game.flags.get("wyrm", 1))); Game.gain(int(Data.need(Game.level) * 1.2)); Game.points += 2; Game.souls += 1500; Game.toast.emit("+2 skill points, +1500 souls", "soul"); gale = {}; busy = false; Game.changed.emit(); Game.save_game(); await get_tree().create_timer(5.0, false).timeout; main.hud.banner("The sky is yours", "There is nobody else up here", "", 3.4); main.director.voice("ws8")
