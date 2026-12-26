class_name Toil extends Node
## The dead have hands. Most of them have never been asked to use them for anything but the one thing

# what each kind of servant is good for, besides the obvious
const GOOD := {
	"strong": {"zombie": 1, "drowned": 1, "revenant": 2, "gatereaper": 2, "plague": 1, "abomination": 5, "gravewarden": 5, "golem": 5, "d_hale": 3, "d_bram": 3, "d_cassian": 3, "b_nan": 2, "b_marshal": 2, "b_aldric": 3, "gravebear": 4, "undertaker": 2, "catcher": 1, "ratking": 2},
	"ghost": {"wraith": 1, "gloam": 1, "dirge": 1, "d_elowen": 1, "d_ysolde": 1, "b_odile": 1, "b_maud": 1},
	"nose": {"bone_hound": 1, "gravebear": 1, "piper": 1},
	"dry": {"skeleton": 1, "skeleton_archer": 1, "drowned": 1, "marrowbolt": 1, "shade": 1, "chalk": 1, "leech": 1},
	"aim": {"skeleton_archer": 1, "marrowbolt": 2, "d_bram": 2, "b_wenna": 1, "crower": 1},
	"fire": {"cinder": 1, "d_cassian": 1}}
# what it is, what it wants, how much of it, how long it takes them
const JOB := {
	"rubble": ["Fallen stone", "strong", 4, 6.5, "somebody strong"], "grille": ["A locked strongroom", "ghost", 1, 3.0, "somebody who does not need the door"], "mound": ["Turned earth", "nose", 1, 5.0, "a good nose"],
	"well": ["A deep well", "dry", 1, 7.0, "somebody who does not breathe"], "cage": ["Somebody in a cage", "aim", 2, 2.6, "a good shot, or two fair ones"], "thorns": ["Old briars", "fire", 1, 5.5, "somebody who is on fire"], "plate": ["A stone with footprints", "many", 10, 3.5, "a crowd"]}
const HAS := {"rubble": 0, "grille": 1, "thorns": 2}  # which of a land's three cellars is behind it
var main: Node; var sites: Array = []; var busy := {}; var think := 0.0

func place() -> void:
	sites = []; busy = {}
	for q in JSON.parse_string(FileAccess.get_file_as_string("res://data/toil.json")):
		var S := {"id": q.id, "k": q.k, "r": int(q.r), "at": main.world.at(q.x, q.z), "yaw": float(q.yaw), "n": [], "crew": [], "t": 0.0, "since": 0.0}; sites.append(S); _build(S)
func done(S: Dictionary) -> bool: return Game.has(S.id)
func _put(S: Dictionary, n: String, off := Vector3.ZERO, y := 0.0, s := 1.0) -> MeshInstance3D: var m := Mats.prop(n); m.add_to_group("state"); main.add_child(m); m.global_transform = Transform3D(Basis(Vector3.UP, S.yaw + y).scaled(Vector3.ONE * s), S.at + Basis(Vector3.UP, S.yaw) * off); S.n.append(m); return m
func _wall(S: Dictionary, r: float, h := 2.0) -> void: main.world.add_circle(S.at.x, S.at.z, r, S.at.y + h, S.id)
func front(S: Dictionary, d: float, side := 0.0) -> Vector3: return main.world.ground(S.at + Basis(Vector3.UP, S.yaw) * Vector3(side, 0, d))
func _build(S: Dictionary) -> void:
	main.world.open.erase(S.id); var was := done(S)
	match S.k:
		"rubble": if not was: for i in 5: _put(S, "dg_rubble", Vector3(sin(i * 2.5) * 1.1, -.1 + .35 * float(i == 4), cos(i * 2.5) * .9), i * 1.3, 1.5 + .3 * (i % 2))
		"grille":
			_put(S, "strongroom"); var d := _put(S, "strong_door", Vector3(-.95, .1, 1.62), 1.9 if was else 0.0); S["door"] = d; for b in [[-2.1, -.6, .35, 2.3], [2.1, -.6, .35, 2.3], [0, -2.8, 2.4, .35]]: var p: Vector3 = S.at + Basis(Vector3.UP, S.yaw) * Vector3(b[0], 0, b[1]); main.world.add_box(p.x, p.z, b[2], b[3], S.yaw, S.at.y + 4.0, "tk" + S.id)
			if not was: var p: Vector3 = S.at + Basis(Vector3.UP, S.yaw) * Vector3(0, 0, 1.6); main.world.add_box(p.x, p.z, 2.2, .4, S.yaw, S.at.y + 4.0, S.id)
		"mound": if not was: _put(S, "mound")
		"well": _put(S, "well"); main.world.add_circle(S.at.x, S.at.z, 1.25, S.at.y + 1.0, "tk" + S.id)
		"cage":
			_put(S, "cage_post"); main.world.add_circle(S.at.x, S.at.z, .35, S.at.y + 6.0, "tk" + S.id); S["cage"] = _put(S, "cage", Vector3(1.95, 5.65, 0)); if was: _lie(S)
			else: var a := Puppet.new(); a.add_to_group("state"); main.add_child(a); a.setup(Data.CAGED[S.r][2]); a.param("undeath", .55); a.global_position = S.at + Basis(Vector3.UP, S.yaw) * Vector3(1.95, 2.62, 0); a.rotation.y = S.yaw + .6; a.play("cower", .25, 0); a.anim.advance(.6); a.anim.active = false; S["man"] = a
		"thorns": if not was: _put(S, "briars"); _put(S, "briars", Vector3.ZERO, 1.9, .8)
		"plate": var m := _put(S, "old_plate"); if was: m.position.y -= .3; _put(S, "chest", Vector3(0, .02, 0), PI)
	if S.k in ["rubble", "thorns"]: _put(S, "cellar_hatch", Vector3.ZERO, 0.0); if not was: _wall(S, 2.7 if S.k == "thorns" else 2.4)
	if S.k == "mound" and not was: _wall(S, .9, .8)
	main.thing(front(S, 2.4) if S.k == "grille" else (front(S, 0.0) if S.k in ["plate", "mound"] else front(S, 2.6)), 4.2, func(): return ask(S), func(): begin(S), func(): return not done(S) and not busy.has(S.id), Color(.78, .92, .5))
	if HAS.has(S.k): var c: int = S.r * 3 + int(HAS[S.k]); main.thing(front(S, 1.9), 3.2, func(): return "Go down   (%s)" % Data.CELLARS[c][0] if not Game.has("cellar%d" % c) else "Go down   (%s, again)" % Data.CELLARS[c][0], func(): main.deep.enter("cellar", c), func(): return done(S), Color(.5, .95, .8) if not Game.has("cellar%d" % c) else Color(0, 0, 0, 0))
func _lie(S: Dictionary) -> void: var c: MeshInstance3D = S.cage; c.global_transform = Transform3D(Basis(Vector3.UP, S.yaw) * Basis(Vector3.BACK, 1.5), S.at + Basis(Vector3.UP, S.yaw) * Vector3(.4, .55, .5))

# ------------------------------------------------------------------ asking
func worth(u: Unit, what: String) -> int:
	if u.dead or u.busy > 2.0 or u.post != Vector3.INF or u.temp and what != "many" and what != "dry": return 0
	if what == "many": return 1
	var n := int(GOOD[what].get(u.kind, 0)); return maxi(n, 1) if what == "fire" and str(u.entry.get("gift", "")) == "fire" or what == "fire" and u.trait_ == "fire" else n
func able(S: Dictionary) -> Array:
	var what: String = JOB[S.k][1]; var A: Array = Field.allies().filter(func(u): return worth(u, what) > 0 and u.flat(S.at) < 60.0); A.sort_custom(func(a, b): return worth(a, what) > worth(b, what)); return A
func power(A: Array, what: String) -> int: return A.reduce(func(n, u): return n + worth(u, what), 0)
func ask(S: Dictionary) -> String:
	var J: Array = JOB[S.k]; var n := power(able(S), J[1]); if S.k == "cage": S["seen"] = 1
	return "%s   (set them to it)" % J[0] if n >= int(J[2]) else ("%s   (it wants %s%s)" % [J[0], J[4], "" if int(J[2]) == 1 else ".  You have %d of %d" % [n, J[2]]])
func begin(S: Dictionary) -> bool:
	var J: Array = JOB[S.k]; var A := able(S); if done(S) or busy.has(S.id): return false
	if power(A, J[1]) < int(J[2]):
		Sfx.ui("deny"); if not Game.has("tl_met"): Game.put("tl_met"); main.director.voice("tl1"); main.hud.hint("Each kind of servant is good for something besides fighting. The strong ones shift stone, wraiths go through doors, hounds dig, skeletons do not breathe, archers do not miss, and some things only want a crowd.\nCome back with the right one. Places like this are marked on your map once you have seen them.", 14)
		return false
	main.player.act("command", 1.2); Sfx.at("order", main.player.global_position, -3); var crew := []; var n := 0
	for u: Unit in A:
		if n >= int(J[2]): break
		n += worth(u, J[1]); crew.append(u)
	for i in crew.size():
		var u: Unit = crew[i]; var a := i * TAU / crew.size() + .4; var r := 0.0
		match S.k:
			"plate": r = 1.1 if i % 3 == 0 else 2.0
			"rubble": r = 2.9
			"thorns": r = 3.1
			"well": r = 1.9
			"mound": r = 1.7
		u.post = front(S, cos(a) * r, sin(a) * r) if S.k != "grille" and S.k != "cage" else (front(S, 2.6, 0.0) if S.k == "grille" else front(S, 9.5, (i - .5) * 2.0)); u.target = null; u.think = 0.0
	S.crew = crew; S.t = 0.0; S.since = 0.0; busy[S.id] = S; return true

# ------------------------------------------------------------------ and watching them do it
func update(dt: float) -> void:
	think -= dt
	if think <= 0: think = .5; _notice()
	for id in busy.keys():
		var S: Dictionary = busy[id]; var J: Array = JOB[S.k]; S.since += dt; S.crew = S.crew.filter(func(u): return is_instance_valid(u) and not u.dead)
		if S.crew.is_empty() or power2(S, J[1]) < int(J[2]) and S.k != "plate" or main.player.global_position.distance_to(S.at) > 90.0 or S.since > 45.0: stop(S); Game.toast.emit("They have given it up", "warn"); continue
		var there: Array = S.crew.filter(func(u): return u.flat(u.post) < 1.0 and not u.ok(u.target)); if there.size() < S.crew.size() and S.since < 9.0 or there.is_empty(): continue
		var was: float = S.t; S.t += dt; var tick := int(S.t / .8) != int(was / .8)
		for u: Unit in there: if S.k != "cage": u.turn(S.at, dt)
		match S.k:
			"rubble": if tick: for u in there: _swing(u, ["claw1", "claw2"].pick_random(), .8); Fx.dust(S.at + Vector3(randf_range(-1.5, 1.5), .6, randf_range(-1.5, 1.5)), 1.0, 14); Sfx.at("hit_metal", S.at, -8, .5); Fx.shake(.08); if S.t > 3.0 and S.n.size() > 0 and is_instance_valid(S.n[0]): _away(S.n.pop_front())
			"mound": if tick: for u in there: _swing(u, "claw1", .7); Fx.burst(S.at + Vector3(0, .2, 0), {"n": 14, "pic": "smoke", "col": Color(.3, .22, .15, .9), "speed": 3.0, "size": .5, "grav": -7.0, "life": .8, "add": false, "spread": 40.0}); Sfx.at("growl", S.at, -14, 1.5)
			"well":
				var u: Unit = there[0]
				if was < 1.0 and S.t >= 1.0: u.puppet.visible = false; Sfx.at("slam", S.at, -12, 1.9); Fx.burst(S.at + Vector3(0, 1.0, 0), {"n": 26, "col": Color(.6, .8, .9, .8), "speed": 3.6, "size": .16, "grav": -9.0, "life": .8, "add": false, "spread": 24.0}); get_tree().create_timer(2.4, false).timeout.connect(func(): if busy.has(S.id): Sfx.at("whisper", S.at, -6, .7))
			"cage": if was < .9 and S.t >= .9: for u: Unit in there: u.turn(S.at, 1.0); _swing(u, "bow" if u.kind != "marrowbolt" else "xbow", .9); Sfx.at("bow", u.global_position, -4); Proj.fire("bonearrow", Data.UNDEAD, u.eye(), S.at + Basis(Vector3.UP, S.yaw) * Vector3(1.95, 5.2, 0), 30.0, 0.0, null, {})
			"grille": if was < .8 and S.t >= .8: var u: Unit = there[0]; Fx.soul(u.eye(), 16); u.puppet.visible = false; Sfx.at("whisper", S.at, -4)
			"thorns": if tick: for u in there: _swing(u, "spout" if u.kind == "cinder" else "cast", .9); for i in 2: var a := randf() * TAU; Fx.burst(S.at + Vector3(sin(a) * 2.0, .5, cos(a) * 2.0), {"n": 12, "col": Color(1, .5, .15), "speed": 2.0, "size": .5, "grav": 2.4, "life": .8}); Sfx.at("fire", S.at, -8, 1.2)
			"plate": if tick: S.n[0].position.y -= .035; Sfx.at("quake", S.at, -16, 1.4)
		if S.t >= float(J[3]): _finish(S)
func power2(S: Dictionary, what: String) -> int: return S.crew.reduce(func(n, u): return n + (1 if what == "many" else maxi(1, int(GOOD[what].get(u.kind, 1)))), 0)
func _swing(u: Unit, an: String, sp: float) -> void: u.puppet.play(an, sp * randf_range(.9, 1.1), .12, true); u.busy = .75
func _away(m: MeshInstance3D) -> void: var p := m.global_position; var a := randf() * TAU; Fx.dust(p, 1.4, 18); Sfx.at("crumble", p, -4, .7); var tw := m.create_tween(); tw.tween_property(m, "global_position", p + Vector3(sin(a) * 2.6, -1.3, cos(a) * 2.6), .7).set_ease(Tween.EASE_IN); tw.tween_callback(m.queue_free)
func stop(S: Dictionary) -> void:
	for u in S.crew: if is_instance_valid(u): u.post = Vector3.INF; u.puppet.visible = true; u.think = 0.0
	S.crew = []; busy.erase(S.id)
func _finish(S: Dictionary) -> void:
	var crew: Array = S.crew.duplicate(); var who: Unit = crew[0]; stop(S); Game.put(S.id); main.world.remove(S.id); Game.gain(20 + 9 * Game.level); Sfx.ui("quest", -6); var r: int = S.r; if not Game.has("tl_done"): Game.put("tl_done"); main.director.voice("tl2")
	match S.k:
		"rubble":
			for m in S.n.duplicate(): if is_instance_valid(m) and m.mesh == Mats.prop_mesh("dg_rubble"): _away(m)
			Game.toast.emit("There are steps under it", "quest")
		"thorns":
			for i in 2: var m: MeshInstance3D = S.n[i]; var tw := m.create_tween(); tw.tween_property(m, "scale", Vector3(1, .02, 1), 1.6); tw.tween_callback(m.queue_free)
			Fx.explode(S.at, 2.4); Game.toast.emit("They go up all at once. There is a door in the ground.", "quest")
		"grille":
			Sfx.at("chest", S.at, 0, .6); create_tween().tween_property(S.door, "rotation:y", S.yaw + 1.9, 1.3).set_ease(Tween.EASE_OUT); who.global_position = front(S, .4); Fx.soul(who.eye(), 16); Game.toast.emit("It opens from the inside. Nobody had thought of that.", "quest")
		"mound":
			for m in S.n: if is_instance_valid(m): _away(m)
			_give(Data.BURIED[r], S)
		"well": who.puppet.visible = true; Fx.burst(S.at + Vector3(0, 1.0, 0), {"n": 26, "col": Color(.6, .8, .9, .8), "speed": 3.6, "size": .16, "grav": -9.0, "life": .8, "add": false, "spread": 24.0}); _give(Data.WELLS[r], S)
		"cage":
			var c: MeshInstance3D = S.cage; var p0 := c.global_position; var a: Puppet = S.man; a.visible = false; a.queue_free(); var tw := create_tween(); tw.tween_property(c, "global_position:y", S.at.y + 2.9, .5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); tw.tween_callback(func(): Fx.dust(Vector3(p0.x, S.at.y, p0.z), 2.0, 30); Fx.shake(.4); Sfx.at("hit_metal", S.at, 4, .5); _lie(S); _caged(S))
		"plate":
			for i in 4: Fx.dust(S.at + Vector3(sin(i * 1.6), .3, cos(i * 1.6)), 1.2, 14)
			var b := _put(S, "chest", Vector3(0, -.9, 0), PI); b.create_tween().tween_property(b, "position:y", S.at.y + .02, 1.6); Sfx.at("quake", S.at, -6); var it: String = Data.STOOD[r]; get_tree().create_timer(1.8, false).timeout.connect(func(): Sfx.at("chest", S.at); Fx.soul(S.at + Vector3.UP, 30); Game.give(it); Game.changed.emit())
	Game.changed.emit(); Game.quest_changed.emit()
func _caged(S: Dictionary) -> void:
	var q: Array = Data.CAGED[S.r]; var u := Field.spawn(q[2], front(S, .6, 2.3), Data.HUMAN, maxi(Game.level, 1), {"name": q[0], "epi": q[1], "kills": 16}); u.worth = 0.0; u.take(1e9, null, {"nb": true}); Game.toast.emit("%s, who %s" % [q[0], q[1]], "quest"); Game.toast.emit("They have been waiting up there for somebody to ask", "")
func _give(q: Array, S: Dictionary) -> void:
	Game.toast.emit(q[0], "quest")
	match q[1]:
		"souls": var n := int(q[2] * (1.0 + Game.level * .06)); Game.souls += n; Fx.soul(S.at + Vector3.UP, 30); Game.toast.emit("+%d souls" % n, "soul")
		"skill": Game.points += int(q[2]); Game.toast.emit("+%d skill point" % q[2], "soul")
		"command": Game.flags["cmd_bonus"] = int(Game.flags.get("cmd_bonus", 0)) + int(q[2]); Game.toast.emit("+%d command" % q[2], "soul")
		"item": Game.give(q[2])
		"dog" when Game.roster.any(func(z): return str(z.get("bound", "")) == "dog%d" % S.r): Game.souls += 400
		"dog": var e := {"kind": "bone_hound", "src": "hound", "name": q[2], "epi": "was a good dog, and still is", "lv": 0, "kills": 8, "id": Game.next_id, "bound": "dog%d" % S.r}; Game.next_id += 1; Game.roster.append(e); Field.conscript(e, front(S, .5)); Game.toast.emit("%s is yours, and costs no command" % q[2], "soul")
		"bodies": for i in int(q[2]): var u := Field.spawn(["guard", "woman", "archer", "guard", "peasant"][i % 5] if i % 5 != 1 else "peasant", front(S, 3.4 * cos(i * 1.2), 3.4 * sin(i * 1.2)), Data.HUMAN, Game.level); u.worth = 0.0; u.take(1e9, null, {"nb": true})
func _notice() -> void:
	## you have to have seen a place before it is on your map
	var p: Vector3 = main.player.global_position
	for S in sites: if not Game.has("s" + S.id) and absf(S.at.x - p.x) < 34 and absf(S.at.z - p.z) < 34: Game.put("s" + S.id); if not Game.has("tl_seen"): Game.put("tl_seen"); main.hud.hint("Something here wants a pair of hands you do not have. Walk up to it and see what it would take.", 9)
func markers() -> Array:
	var p: Vector3 = main.player.global_position; return sites.filter(func(S): return Game.has("s" + S.id) and not done(S) and S.at.distance_to(p) < 110.0).map(func(S): return {"pos": S.at, "col": Color(.78, .92, .5), "s": 5.0})
