class_name Quiet extends Node
## What the dead do in the places you have taken, when nobody is telling them to do anything.
## They keep whatever they find in the ground for you. It would not occur to them to keep it for themselves.

const FULL := 420.0  # seconds before a town has saved up all that it is going to
var main: Node; var out := {}; var think := 0.0; var talk := 4.0

func reset() -> void: out.clear()
func taken(t: String) -> bool:
	var c: Vector3 = main.where(t); return Game.has("fallen%d" % int(Data.QUIET[t].land)) and main.raid.on.is_empty() and not main.village.lives(t) and main.world.corrupt(c.x, c.z) > .5 and (main.life.towns.get(t, {"live": []}).live as Array).is_empty()
func saved(t: String) -> int: return int(clampf((Game.time - float(Game.flags.get("qt_" + t, Game.time - FULL))) / FULL, 0, 1) * (70 + 14 * Game.level))
func place() -> void:
	for t: String in Data.QUIET:
		var c: Vector3 = main.where(t) + Data.QUIET[t].pot; var s: Vector2 = main.world.settle(Vector2(c.x, c.z), .9); var p: Vector3 = main.world.at(s.x, s.y); main.places["pot_" + t] = p
		main.thing(p, 2.8, func(): return "Take what they have saved for you   (%d souls)" % saved(t), func(): take(t), func(): return out.has(t) and saved(t) >= 20, Color(.4, 1, .75))
func take(t: String) -> void:
	var n := saved(t); Game.flags["qt_" + t] = Game.time; Game.souls += n; Game.toast.emit("+%d souls" % n, "soul"); Sfx.at("soul_in", out[t].pot.global_position); Fx.soul(out[t].pot.global_position + Vector3.UP * 1.4, 24); Game.changed.emit(); _pot(t)
func _pot(t: String) -> void:
	var on: bool = saved(t) >= 20; out[t].pot.visible = on
	out[t].l.visible = on

func update(dt: float) -> void:
	think -= dt; talk -= dt; var p: Vector3 = Game.player.global_position
	if think <= 0:
		think = 1.0
		for t: String in Data.QUIET:
			var d: float = main.where(t).distance_to(p)
			if out.has(t) and (d > 125.0 or not taken(t)): for a in out[t].who: a.p.queue_free()
			if out.has(t) and (d > 125.0 or not taken(t)): out[t].pot.queue_free(); out[t].l.queue_free(); for g in out[t].g: g.queue_free()
			if out.has(t) and (d > 125.0 or not taken(t)): out.erase(t)
			elif not out.has(t) and d < 88.0 and taken(t): _wake(t)
			elif out.has(t): _pot(t)
	for t in out: for a in out[t].who: if a.r > 0.0: _walk(a, dt)
	if talk <= 0:
		talk = randf_range(5.0, 9.0); var L := []; for t in out: for a in out[t].who: if not a.say.is_empty() and a.p.global_position.distance_to(p) < 13.0: L.append(a)
		if not L.is_empty() and main.fight_hold <= 0 and not Sfx.speaking(): var a: Dictionary = L.pick_random(); main.hud.shout(a.p, a.say[a.n % a.say.size()]); a.n += 1
func _wake(t: String) -> void:
	var Q: Dictionary = Data.QUIET[t]; var c: Vector3 = main.where(t); var W := []
	for q in Q.who:
		var a := Puppet.new(); a.add_to_group("state"); main.add_child(a); a.setup(q[0], q[1]); var o: Vector3 = c + Vector3(q[4], 0, q[5]); var r: float = q[6]; var s: Vector2 = main.world.settle(Vector2(o.x, o.z), .5) if r == 0.0 else Vector2(o.x, o.z); a.global_position = main.world.at(s.x, s.y); a.rotation.y = deg_to_rad(q[7]); a.param("undeath", 1.0); a.param("rim", Fx.rim(.24)); a.param("soul", Fx.SOUL if q[0] != "wraith" else Color(.4, .85, 1.0)); a.play(q[2], q[3], 0); a.anim.advance(randf() * 3.0); a.scale = Vector3.ONE * randf_range(.95, 1.04)
		W.append({"p": a, "c": Vector3(s.x, 0, s.y), "r": r, "a": deg_to_rad(q[7]), "v": q[3] * (1.9 if a.is_hound else 1.0), "say": q[8], "n": randi() % 3})
	var pot := Mats.prop("soul_brazier"); pot.add_to_group("state"); main.add_child(pot); pot.global_position = main.places["pot_" + t]; pot.scale = Vector3.ONE * .7; var l := OmniLight3D.new(); l.light_color = Fx.SOUL; l.light_energy = 1.6; l.omni_range = 6; l.add_to_group("state"); main.add_child(l); l.global_position = pot.global_position + Vector3.UP * 1.5
	var G_ := []
	for q in Q.lamps: var g := OmniLight3D.new(); g.light_color = Color(.8, .92, .95); g.light_energy = 2.2; g.omni_range = 9; g.light_volumetric_fog_energy = .4; g.add_to_group("state"); main.add_child(g); G_.append(g); g.global_position = main.world.ground(c + Vector3(q[0], 0, q[1])) + Vector3.UP * 3.4
	out[t] = {"who": W, "pot": pot, "l": l, "g": G_}; _pot(t)
	if not Game.has("qt_met"): Game.put("qt_met"); main.director.voice("qt1"); get_tree().create_timer(5.5, false).timeout.connect(func(): if not main.director.on: main.director.voice("qt2"))
func _walk(a: Dictionary, dt: float) -> void:
	## round and round, going round whatever is in the way
	a.a += a.v * 1.1 / a.r * dt; var q: Vector2 = main.world.push(Vector2(a.c.x + sin(a.a) * a.r, a.c.z + cos(a.a) * a.r), .4); var n: Vector3 = main.world.at(q.x, q.y); var v := n - (a.p.global_position as Vector3); v.y = 0
	if v.length() > .003: a.p.rotation.y = lerp_angle(a.p.rotation.y, atan2(v.x, v.z), 1.0 - exp(-dt * 4.0))
	a.p.global_position = n
func markers() -> Array:
	var o := []
	for t in out: if saved(t) >= 20: o.append({"pos": main.places["pot_" + t], "col": Color(.4, 1, .75), "s": 5.0})
	return o
