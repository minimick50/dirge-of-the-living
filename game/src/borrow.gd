class_name Borrow extends Node
## You kneel down where you are, and get up as somebody else

# the three things each of them can do, how high the eye is, how far back it stands, and how much quicker they are with you in them
const KITS := {
	"hound": [["Bite", "Pounce", "Leap"], 1.05, 4.0, 1.12], "ghoul": [["Claw", "Feed", "Go under"], 1.6, 4.5, 1.14], "soldier": [["Sword", "Shield  (hold)", "Rush"], 1.7, 4.7, 1.1], "archer": [["Draw  (hold)", "A rain of them", "Vault"], 1.66, 3.5, 1.08],
	"wraith": [["Cast", "Scream", "Through"], 1.75, 4.9, 1.12], "knight": [["Great blade", "Split the ground", "Charge"], 1.85, 5.1, 1.15], "brute": [["Swing", "Throw", "Come down"], 2.9, 7.4, 1.2], "rider": [["Lance", "Ride them down", "Jump"], 2.6, 6.4, 1.1],
	"burner": [["Fire", "A pool of it", "Dash"], 1.8, 5.0, 1.12], "caster": [["Cast", "Burst", "Dash"], 1.7, 4.8, 1.1]}
const CDS := {"hound": [.42, 4.0, 1.1], "ghoul": [.62, 5.0, 3.0], "soldier": [.5, .3, 3.4], "archer": [.35, 8.0, 2.0], "wraith": [.55, 7.0, 2.2], "knight": [.95, 6.0, 4.0], "brute": [1.0, 5.0, 6.0], "rider": [.7, 5.0, 2.0], "burner": [2.1, 7.0, 2.2], "caster": [.6, 6.0, 2.2]}
const POWER := 1.55
const REACH := 34.0

var main: Node; var u: Unit; var arch := ""; var home := Vector3.ZERO; var home_y := 0.0; var bar: KitBar; var cd := [0.0, 0.0, 0.0]; var act_t := 0.0; var face_t := 0.0; var combo := 0; var vel := Vector3.ZERO
var hop := {}; var dash := {}; var sunk := -1.0; var draw := -1.0; var guard := 0.0; var up := 0.0; var fov := 0.0; var quiet := 0.0; var look: Unit; var kills := 0; var since := 0.0; var bound := false; var ring_: MeshInstance3D

func _ready() -> void: Field.died.connect(_died)
func on() -> bool: return u != null
func known() -> bool: return Game.has("borrow")
static func arch_of(q: Unit) -> String:
	var pr: String = q.def.get("proj", "")
	if q.horse: return "rider"
	if q.puppet.is_hound: return "hound"
	if q.def.has("spout"): return "burner"
	if pr in ["bonearrow", "quarrel", "arrow"]: return "archer"
	if q.def.get("fly", false): return "wraith"
	if pr != "": return "caster"
	if q.tall >= 1.4 or q.radius >= .8: return "brute"
	if q.def.get("keepbody", false) and "claw1" in q.def.atk: return "ghoul"
	if "shield" in str(q.def.get("off", "")) or "tower" in str(q.def.get("off", "")): return "soldier"
	return "knight"
func refused() -> String:
	## why not, if not
	if not known(): return "You do not know how"
	if main.village.on >= 0 or main.stacks.on or main.below.on or main.tallow.on and main.tallow.pulling: return "Not in here"
	if main.director.on or main.dying or main.player.dead or main.player.at_game or main.wyrm.on: return "Not now"
	if main.deep.on and main.deep.kind in ["hall", "echo", "nave"]: return "This one is yours to do"
	return ""
func seek() -> Unit:
	## whichever of yours you are looking at. If it is none of them, whoever is nearest
	var c: Camera3D = main.player.cam; var o := c.global_position; var f := -c.global_basis.z; var b: Unit = null; var bd := .16
	for q: Unit in Field.allies():
		if q == u or q.gone or q.kind in ["shade", "deadrat"]: continue
		var d := q.eye() - o; var L := d.length(); if L > REACH + 6.0: continue
		var a := acos(clampf(f.dot(d / maxf(L, .1)), -1, 1)); if a < bd: bd = a; b = q
	return b
func near_() -> Unit:
	var b: Unit = null; var bd := 14.0
	for q: Unit in Field.allies(): var d := q.flat(main.player.global_position); if q != u and d < bd and not q.kind in ["shade", "deadrat"]: bd = d; b = q
	return b
func press() -> void:
	## the one key for all of it: in, across, and back
	if bound: main.crypt.ask_out(); return
	var t := seek()
	if on():
		if t: hop_to(t)
		else: back()
		return
	var no := refused(); if no != "": Game.toast.emit(no, "warn"); Sfx.ui("deny", -10); return
	if t == null: t = near_()
	if t == null: Game.toast.emit("There is none of yours near enough", "warn"); Sfx.ui("deny", -10); return
	take(t)
func hop_to(t: Unit) -> void: var h := home; var y := home_y; var from := u.eye(); _off(); _on(t); home = h; home_y = y; Fx.beam(from, t.eye(), Fx.SOUL, .1, .5)

func take(t: Unit, body := true) -> void:
	var p: Player = main.player; p.dismount(); p.drain_stop(); p.storm_t = minf(p.storm_t, .01); home = p.global_position; home_y = p.facing; p.away = true; p.vel_now = Vector3.ZERO; p.act_t = 0; p.lock_t = 0
	p.puppet.top_level = true; p.puppet.global_transform = Transform3D(Basis(Vector3.UP, home_y), home); p.puppet.visible = body; p.tree.active = false; p.puppet.current = ""; p.puppet.play("kneel_idle", 1.0, .4)
	if body: Fx.sigil(home, 2.6, .5, 1.6); p.ribs(1.0, 900.0); Fx.beam(home + Vector3(0, 1.4, 0), t.eye(), Fx.SOUL, .14, .7)
	Fx.slow(.4, .22); Sfx.ui("borrow", -2); _on(t); since = Game.time
	if Game.has("borrow") and not Game.has("bw_tip") and not main.director.fast: Game.put("bw_tip"); main.hud.hint("You are wearing %s. Your own body is quite safe: it is kneeling where you left it, and nobody can touch it.\nZ takes you back. Z while you are looking at another of them takes you straight across." % _name(t), 13)
func _name(t: Unit) -> String: return str(t.entry.get("name", t.def.n))
func _on(t: Unit) -> void:
	u = t; arch = arch_of(t); t.worn = true; t.target = null; t.busy = 0; t.hit_t = -1; t.run_t = 0; cd = [0.0, 0.0, 0.0]; act_t = 0; combo = 0; vel = Vector3.ZERO; hop = {}; dash = {}; sunk = -1.0; draw = -1.0; guard = 0.0; up = 0.0; quiet = 2.0
	t.puppet.param("rim", Color(.35, 1.0, .7, .42 if t.tall < 1.4 else .26)); if ring_ == null: ring_ = _halo()
	if bar == null or not is_instance_valid(bar): bar = KitBar.new(); main.hud.play.add_child(UI.anchor(bar, .5, 1, .5, 1, -310, -208, 310, -62))
	var K: Array = KITS[arch][0]; var sig: String = SIGN.get(t.kind, ""); bar.show_(_name(t), t.entry.get("epi", "") if t.entry.get("epi", "") != "" else t.def.n, [["LMB", K[0]], ["RMB", sig if sig != "" else K[1]], ["Space", K[2]]], "" if bound else "Z   back to yourself")
const SIGN := {"d_hale": "Shout them down", "d_elowen": "Benediction", "d_bram": "Fall on them", "d_ysolde": "The long word", "d_cassian": "Put it out"}
func _halo() -> MeshInstance3D:
	var m := MeshInstance3D.new(); var q := TorusMesh.new(); q.inner_radius = .62; q.outer_radius = .68; q.rings = 28; q.ring_segments = 6; m.mesh = q; var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.albedo_color = Color(.2, .8, .52, .7); mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.material_override = mt; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; main.add_child(m); return m
func _off() -> void:
	if draw >= 0: fov = 0.0
	if is_instance_valid(u) and not u.gone:
		u.worn = false; u.busy = 0; u.think = .2; u.puppet.position.y = 0.0 if u.horse == null else .74 * u.base
		if not u.dead: u.global_position = World.I.ground(u.global_position); u.rim_now(); u.idle()
	u = null; hop = {}; dash = {}
	if ring_: ring_.queue_free(); ring_ = null
func back(quick := false) -> void:
	if not on() and not main.player.away: return
	var p: Player = main.player; var from: Vector3 = u.eye() if is_instance_valid(u) else p.global_position; _off(); bound = false; p.away = false; p.global_position = World.I.ground(home); p.facing = home_y; p.puppet.top_level = false; p.puppet.transform = Transform3D(Basis(Vector3.UP, home_y), Vector3.ZERO); p.puppet.visible = true; p.puppet.current = ""; p.tree.active = not p.dead; p.vel_now = Vector3.ZERO; p.invuln = maxf(p.invuln, 1.2); p.speed_now = 0
	for c in p.puppet.get_children(): if c is MeshInstance3D: c.queue_free()
	if bar: bar.hide_()
	if quick: return
	Fx.slow(.4, .2); Sfx.ui("borrow", -4, .8); Fx.bone(home + Vector3.UP, 16); Fx.beam(from, home + Vector3(0, 1.4, 0), Fx.SOUL, .12, .6)
func lost() -> void:
	## you were in there when it stopped
	var n := _name(u) if is_instance_valid(u) else "They"
	if bound: main.crypt.fell(); return
	back(); var p: Player = main.player; p.hp = maxf(p.hp - Game.max_hp() * .15, 1.0); p.hurt = .8; p.act("hit", 1.0); Fx.shake(.5); Sfx.at("hurt", p.global_position); Game.toast.emit("%s went out from under you" % n, "warn")

# ------------------------------------------------------------------ each frame
func _ready_for(i: int) -> bool: return cd[i] <= 0.0
func drive(dt: float) -> void:
	var p: Player = main.player
	if not is_instance_valid(u) or u.dead or u.gone: lost(); return
	for i in 3: cd[i] -= dt
	act_t -= dt; face_t -= dt; quiet -= dt; u.busy = minf(u.busy, .32) - dt
	if quiet <= 0 and u.hp < u.mhp: u.hp = minf(u.mhp, u.hp + u.mhp * .035 * dt)
	p.aim(); p.near = _near(); p.near_corpse = null; var v := Input.get_vector("left", "right", "up", "down") if p.control else Vector2.ZERO
	if p.bot.has("dir"): v = p.bot.dir
	var dir := Vector3(v.x, 0, v.y).rotated(Vector3.UP, p.yaw)
	if p.control: _hands(p, dir, dt)
	if not is_instance_valid(u) or u == null: return
	_move(p, dir, dt); if u == null: return
	p.global_position = World.I.ground(u.global_position); p.facing = u.rotation.y; p.speed_now = Vector2(vel.x, vel.z).length()
	if ring_: ring_.global_position = World.I.ground(u.global_position) + Vector3(0, .08, 0); ring_.scale = Vector3.ONE * maxf(u.radius * 1.9, .9); ring_.visible = sunk < 0
	var c: Array = CDS[arch]; bar.tell(u.hp / u.mhp, [1.0 - cd[0] / c[0] if draw < 0 else clampf(draw / .9, .02, .999), 1.0 - cd[1] / c[1], 1.0 - cd[2] / c[2]])
func _near() -> Dictionary:
	## there are not many things in the world that a dog can do up
	var t: Dictionary = main.nearest_thing(main.player.global_position); return t if t.has("worn") else {}
func _step(to: Vector3, ghostly := false) -> Vector3:
	## where they end up, if they try to go there
	var a := u.global_position; var d := Vector2(to.x - a.x, to.z - a.z); var q := World.I.walk(World.I.ground(a), d, u.radius * (.5 if ghostly else 1.0), u.def.get("fly", false)) if not ghostly else World.I.ground(to)
	if ghostly and World.I.under < 0 and (World.I.h(to.x, to.z) < -.7 or World.I.region_at(to.x, to.z) != World.I.region_at(a.x, a.z) and not World.I.may_cross(Vector2(to.x, to.z)) and Vector2(to.x, to.z).length() > 84.0): q = World.I.ground(a)
	return main.crypt.hold(a, q, ghostly) if main.crypt.on else q
func _move(p: Player, dir: Vector3, dt: float) -> void:
	var a := u.global_position
	if not hop.is_empty():
		hop.t += dt; var k := minf(hop.t / hop.T, 1.0); var q: Vector3 = (hop.a as Vector3).lerp(hop.b, k); vel = (hop.b - hop.a) / hop.T; u.global_position = Vector3(q.x, lerpf(hop.a.y, hop.b.y, k) + sin(k * PI) * hop.h, q.z)
		if k >= 1.0: var f: Callable = hop.f; hop = {}; u.global_position = World.I.ground(u.global_position); f.call()
		return
	if not dash.is_empty():
		dash.t -= dt; var d: Vector3 = dash.v * dt; var q := _step(a + d, dash.through); u.global_position = q; vel = dash.v
		if dash.r > 0:
			for w in Field.within(q, Data.UNDEAD, dash.r): if not w in dash.hit: dash.hit.append(w); _hurt(w, dash.m, {"knock": dash.k}); Sfx.at("hit_metal", q, -4)
		if dash.t <= 0 or q.distance_to(a) < d.length() * .2 and not dash.through: var th: bool = dash.through; dash = {}; if th: _surface()
		return
	var sp: float = u.def.spd * KITS[arch][3] * (1.22 if p.key("sprint") and guard <= 0 and draw < 0 else 1.0) * minf(dir.length(), 1.0) * (1.0 + p.stat_spd() * .5); if arch == "ghoul" and sunk < 0: sp *= 1.15
	if u.root_t > 0 or u.busy > .02: sp = 0.0
	if act_t > 0: sp *= {"hound": .8, "knight": .3, "brute": .25, "burner": .2}.get(arch, .5)
	if guard > 0 or draw >= 0: sp *= .45
	if u.curse > 0: sp *= .7
	if sunk >= 0: sp = 9.5 * minf(dir.length(), 1.0)
	vel = vel.lerp(dir.normalized() * sp if sp > 0 else Vector3.ZERO, 1.0 - exp(-dt * (12.0 if arch != "brute" else 7.0))); var q := _step(a + vel * dt, sunk >= 0); var real := Vector2(q.x - a.x, q.z - a.z).length() / maxf(dt, .001); u.global_position = q
	if face_t > 0 or draw >= 0 or guard > 0: var w: Vector3 = p.aim_point - q; u.rotation.y = lerp_angle(u.rotation.y, atan2(w.x, w.z), 1.0 - exp(-dt * 18.0))
	elif vel.length() > .4: u.rotation.y = lerp_angle(u.rotation.y, atan2(vel.x, vel.z), 1.0 - exp(-dt * 12.0))
	if sunk >= 0:
		sunk += dt; if randf() < dt * 22.0: Fx.dust(q, .7, 3)
		if sunk > 2.6 or not p.key("dodge") and sunk > .35: _surface()
		return
	if act_t > 0 or draw >= 0 or u.busy > 0: return
	if guard > 0: u.puppet.play("walk" if real > .4 else "block", .7 if real > .4 else .25, .12); return
	if real > .5: u.moved(real)
	else: u.rest()

# ------------------------------------------------------------------ what your hands do, whosever they are
func _hands(p: Player, dir: Vector3, dt: float) -> void:
	if p.tap("use") and not p.near.is_empty() and p.use_cd <= 0: p.use_cd = .7; p.near.call.call(); return
	if p.tap("order_attack"): _order("attack")
	if p.tap("order_follow"): _order("follow")
	if p.tap("order_hold"): _order("hold")
	if not hop.is_empty() or not dash.is_empty() or sunk >= 0 or u.busy > 0: guard = 0.0; draw = -1.0; fov = 0.0; return
	if arch == "soldier":
		if p.key("alt") and act_t <= 0: guard += dt; up = guard
		else: guard = 0.0
	if arch == "archer": _bow(p, dt)
	elif p.key("attack") and _ready_for(0) and act_t <= .05 and guard <= 0: cd[0] = CDS[arch][0]; _strike(p)
	if arch != "soldier" and p.key("alt") and _ready_for(1) and act_t <= .05 and draw < 0: if _special(p): cd[1] = CDS[arch][1] * Game.cdr()
	if p.tap("dodge") and _ready_for(2) and act_t <= .2: cd[2] = CDS[arch][2]; _away(p, dir)
func _order(o: String) -> void: var p: Player = main.player; Field.tell(o, World.I.ground(u.global_position) if o != "attack" else p.ground_aim(42), p.aim_unit if o == "attack" else null); Sfx.at("order", u.global_position, -5); Game.toast.emit({"attack": "They go", "follow": "They come to you", "hold": "They stay"}[o], "")
func fwd() -> Vector3: return Vector3(sin(u.rotation.y), 0, cos(u.rotation.y))
func _aimed(p: Player) -> Vector3: var w := p.aim_point - u.global_position; w.y = 0; return w.normalized() if w.length() > .2 else fwd()
func turn_to(d: Vector3) -> void: u.rotation.y = atan2(d.x, d.z); face_t = .3
func play(n: String, sp := 1.0, hold_ := .75) -> void: act_t = u.puppet.play(n, sp, .07, true) * hold_
func after(t: float, f: Callable) -> void: var me := [u]; get_tree().create_timer(t, false, true).timeout.connect(func(): if is_instance_valid(me[0]) and me[0] == u and not me[0].dead: f.call())
func _hurt(w: Node, m: float, o := {}) -> void:
	quiet = 4.0; o = o.duplicate(); o["nb"] = true; var had: bool = not w.dead; w.take(u.hit() * POWER * m, u, o); main.player.ess = minf(Game.max_ess(), main.player.ess + .8); main.player.combat = maxf(main.player.combat, 3.0); if had and w.dead: Fx.stop(.05)
func blow(r: float, arc: float, m: float, o := {}) -> int:
	## everybody in front of them, out to there
	if u == null: return 0
	r *= maxf(1.0, u.tall * .8) if arch != "brute" else u.tall / 1.45; var f := fwd(); var n := 0
	for w in Field.within(u.global_position, Data.UNDEAD, r):
		var d: Vector3 = w.global_position - u.global_position; d.y = 0; if d.length() > .9 + u.radius and d.normalized().dot(f) < cos(deg_to_rad(arc * .5)): continue
		_hurt(w, m, o); n += 1
	if n > 0: Sfx.at("hit_flesh" if arch in ["hound", "ghoul"] else "hit_metal", u.global_position, -2); main.player.kick += Vector2(.012, randf_range(-.01, .01)) * m; Fx.stop(.025)
	main.crypt.struck(u.global_position + f * r * .6, r * .7, m); return n
func _strike(p: Player) -> void:
	turn_to(_aimed(p)); if arch in ["hound", "ghoul", "soldier", "knight"]:
		var q: Node3D = p.aim_unit if p.aim_unit else Field.nearest(u.global_position, Data.UNDEAD, 5.0); var d := u.flat(q.global_position) if is_instance_valid(q) else 0.0
		if d > 1.7 and d < 4.8: vel = fwd() * clampf((d - 1.7) * 12.0, 0.0, 15.0)  # half a step in, without being asked
	combo += 1; var v := {"poison": 4.0} if arch == "ghoul" or u.def.has("venom") else {}
	match arch:
		"hound": play("claw1" if combo % 2 else "claw2", 2.1, .6); Sfx.at("growl", u.global_position, -10, 1.3); after(.13, func(): blow(2.4 + u.radius * .8, 130, .85))
		"ghoul": play("claw1" if combo % 2 else "claw2", 1.55, .62); after(.27, func(): blow(2.3, 140, 1.1, v))
		"soldier":
			var i := combo % 3; play(["slash3", "slash1", "slash2"][i], [1.3, 1.6, 1.6][i], .62); Sfx.at("swing", u.global_position, -7); if i == 0: cd[0] += .18
			var k := 1.0; if up < 0: k = 2.2; up = 0.0
			after([.36, .25, .24][i], func(): blow(2.7, 130, [1.7, 1.0, 1.0][i] * k, {"knock": 3.0 if i == 0 else 0.0}))
		"knight": play("heavy" if combo % 2 else "slash3", 1.25 if combo % 2 else 1.2, .72); Sfx.at("swing", u.global_position, -4, .75); after(.6 if combo % 2 else .4, func(): blow(3.6, 170, 1.75 if combo % 2 else 1.35, {"knock": 6.0}); Fx.shake(.16))
		"brute": play(["claw1", "claw2", "slash3"][combo % 3], 1.15, .72); Sfx.at("monster", u.global_position, -9, 1.1); after(.42, func(): var n := blow(4.4, 170, 1.3, {"knock": 9.0}); Fx.shake(.22 if n == 0 else .4); Fx.dust(u.global_position + fwd() * 2.6, 1.6, 12))
		"rider": play("ride", 1.0, .3); u.lance.rotation.x = PI / 2 + .04; Sfx.at("swing", u.global_position, -4); after(.16, func(): blow(3.8, 70, 1.5, {"knock": 7.0}))
		"burner": u.spout(); act_t = 1.5
		_:
			var c: String = u.def.atk[combo % u.def.atk.size()]; play(c, 1.5, .6); after(.24, func(): _bolt(p, 1.1))
func _bolt(p: Player, m: float) -> void:
	var k: String = u.def.get("proj", "spirit"); if k in ["vial", "lime", "flask"]: Trades.lob(u, p.aim_point if p.aim_unit == null else p.aim_unit.global_position); return
	Proj.fire(k, Data.UNDEAD, u.eye() + fwd() * .6, p.aim_point, 24.0, u.hit() * POWER * m, u, {"home": p.aim_unit, "turn": 4.0, "leech": u.def.get("leech", 0.0), "lit": true, "worn": true}); Sfx.at("cast_small", u.global_position, -5); quiet = 3.0
func _bow(p: Player, dt: float) -> void:
	## pull it back, breathe out, and let it go
	if p.key("attack") and _ready_for(0):
		if draw < 0: draw = 0.0; u.puppet.play(u.def.atk[0], 1.5, .1, true); Sfx.at("bow", u.global_position, -18, .6)
		draw = minf(draw + dt, .9); fov = lerpf(fov, -20.0, 1.0 - exp(-dt * 6.0)); if draw > .62: u.puppet.anim.speed_scale = 0.0
	elif draw >= 0:
		var k := clampf(draw / .9, .15, 1.0); draw = -1.0; cd[0] = CDS.archer[0]; act_t = .3; face_t = .4; u.puppet.anim.speed_scale = 1.8; var from := u.eye() + Vector3(0, .15, 0) + fwd() * .5; var to := p.aim_point
		if p.aim_unit: to = _along(p, from.distance_to(p.aim_unit.global_position))
		var L := from.distance_to(to); var sp := lerpf(26.0, 62.0, k); to.y += 1.5 * pow(L / sp, 2.0); Proj.fire("bonearrow", Data.UNDEAD, from, to, sp, u.hit() * POWER * lerpf(.55, 2.5, k * k), u, {"head": k > .6, "pierce": 1 if k > .95 else 0, "knock": 5.0 * k, "worn": true}); Sfx.at("bow", u.global_position, -2, 1.15 - .25 * k); quiet = 3.0; p.kick += Vector2(.014 * k, 0)
	else: fov = lerpf(fov, 0.0, 1.0 - exp(-dt * 8.0))
func _along(p: Player, L: float) -> Vector3: var o := p.cam.global_position; var f := -p.cam.global_basis.z; return o + f * (L + o.distance_to(u.eye()) * .8)  # exactly where the cross is
func _special(p: Player) -> bool:
	var f := _aimed(p); turn_to(f); var a := u.global_position
	if SIGN.has(u.kind):
		u.target = p.aim_unit if p.aim_unit else Field.nearest(a, Data.UNDEAD, 24.0); if u.target == null and u.kind in ["d_bram", "d_ysolde"]: return false
		if u.kind == "d_bram": var t: Vector3 = u.target.global_position; leap(t, 3.4, .62, func(): _land(5.4, 2.6, 9.0)); u.puppet.play("heavy", 1.15, .1, true); return true
		var ok_: bool = u.signature(); act_t = u.busy * .8; u.busy = 0; quiet = 4.0; return ok_
	match arch:
		"hound":
			var t: Vector3 = a + f * 8.0; if p.aim_unit and p.aim_unit.global_position.distance_to(a) < 11.0: t = p.aim_unit.global_position - f * .8
			play("claw1", 1.0, .5); Sfx.at("growl", a, -2, .9); leap(t, 1.5, .42, func(): _land(1.8, 1.9, 0.0); for w in Field.within(u.global_position, Data.UNDEAD, 1.8): if w is Unit and not w.def.get("boss", false): w.lull(1.7))
		"ghoul":
			var t: Unit = p.aim_unit if p.aim_unit is Unit and u.flat(p.aim_unit.global_position) < 3.4 else Field.nearest(a, Data.UNDEAD, 2.8) as Unit
			if t == null: Game.toast.emit("Nobody close enough to bite", ""); cd[1] = .4; return false
			turn_to((t.global_position - a).normalized()); play("claw2", .9, .9); t.root_t = 1.3; var m := [t]; Sfx.at("devour", a, 1)
			for i in 3: after(.35 + i * .28, func(): if is_instance_valid(m[0]) and not m[0].dead: _hurt(m[0], .9, {"poison": 6.0}); u.hp = minf(u.mhp, u.hp + u.mhp * .1); Fx.blood(m[0].eye()))
		"archer":
			var t := p.ground_aim(40.0); play("bow", 2.0, .4); Sfx.at("bow", a, -2, .8); Fx.telegraph(t, 4.8, .8, Fx.SOUL)
			for i in 20: after(.55 + i * .06, func(): var q := t + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).limit_length(1.0) * 4.6; var W := Field.within(t, Data.UNDEAD, 4.6); q = W.pick_random().global_position + Vector3(randf_range(-.7, .7), 0, randf_range(-.7, .7)) if not W.is_empty() and i % 3 == 0 else q; Proj.fire("bonearrow", Data.UNDEAD, q + Vector3(randf_range(-2, 2), 15, randf_range(-2, 2)), q, 36.0, u.hit() * POWER * .75, u, {"r": 1.0}))
		"wraith":
			play("wraith_cast", 1.0, .6); Sfx.at("banshee", a, 3); Fx.ring(a, 8.0, Color(.4, .85, 1.0), .6); Fx.shake(.2); for w in Field.within(a, Data.UNDEAD, 8.0): _hurt(w, 1.2, {"leech": .5}); if w is Unit and not w.def.get("boss", false): w.flee = 2.6; w.busy = 0
			main.crypt.scream(a, 8.0)
		"knight":
			play("heavy", 1.3, .8); after(.58, func():
				Fx.shake(.4); Sfx.at("slam", u.global_position, 0); var g := fwd(); var o := u.global_position; var seen := []
				for i in 6: after(i * .07, func(): var q := World.I.ground(o + g * (2.0 + i * 2.1)); Fx.bone(q, 8); main.player.spike(q, u.rotation.y + PI, .25, 2.2, .5, Fx.where()); Fx.light(q + Vector3.UP, Fx.SOUL, 3, .3, 6); main.crypt.struck(q, 1.6, 1.4); for w in Field.within(q, Data.UNDEAD, 1.5): if not w in seen: seen.append(w); _hurt(w, 1.7, {"knock": 8.0})))
		"brute": _throw(p.ground_aim(26.0))
		"rider": u.lance.rotation.x = PI / 2 + .04; Sfx.at("whinny", a, -3); dash = {"t": 1.25, "v": f * 15.0, "through": false, "r": 1.8, "m": 1.9, "k": 11.0, "hit": []}; u.horse.play("run", 2.0)
		"burner":
			var t := p.ground_aim(15.0); play("bash" if u.puppet.anim.has_animation("bash") else "thrust", 1.2, .7); Fx.telegraph(t, 3.8, .5, Fx.SOUL); after(.5, func(): Fx.explode(t, 3.0); Sfx.at("fire", t, 0); for i in 6: after(i * .5, func(): Fx.flame(t + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), .8, Fx.where()); for w in Field.within(t, Data.UNDEAD, 3.8): _hurt(w, .6, {"dot": true})))
		_:
			if u.def.has("toll"): u.toll(); act_t = u.busy * .7; u.busy = 0
			else: play("cast" if not u.puppet.is_hound else "roar", 1.3, .7); after(.35, func(): var q := p.ground_aim(20.0); Fx.ring(q, 4.5, Fx.SOUL, .5); Fx.light(q + Vector3.UP, Fx.SOUL, 6, .4, 10); Sfx.at("curse", q, -2); for w in Field.within(q, Data.UNDEAD, 4.5): _hurt(w, 1.7, {"knock": 5.0}))
	return true
func _throw(t: Vector3) -> void:
	## there is always something
	play("heavy" if u.puppet.anim.has_animation("heavy") else "claw1", 1.2, .8); var m := Mats.prop("rock0"); m.scale = Vector3.ONE * 1.5; Fx.where().add_child(m); var me := [m, u]; m.global_position = u.eye() + Vector3(0, 1.0, 0); m.visible = false; after(.35, func():
		if not is_instance_valid(m): return
		m.visible = true; var a := u.eye() + Vector3(0, 1.2, 0) + fwd(); var T := clampf(a.distance_to(t) / 21.0, .35, 1.1); Sfx.at("swing", a, 0, .6); var tw := m.create_tween(); tw.tween_method(func(k: float): m.global_position = a.lerp(t, k) + Vector3(0, sin(k * PI) * 3.2, 0); m.rotation = Vector3(k * 9.0, k * 4.0, 0), 0.0, 1.0, T)
		tw.tween_callback(func(): Fx.dust(t, 2.4, 26); Fx.shake(.5); Sfx.at("slam", t, 2); Fx.ring(t, 4.4, Fx.SOUL, .4); main.crypt.struck(t, 4.0, 3.0); m.queue_free(); if u == me[1] and is_instance_valid(u): for w in Field.within(t, Data.UNDEAD, 4.4): _hurt(w, 2.0, {"knock": 9.0})))
func leap(to: Vector3, h: float, T: float, f: Callable) -> void:
	## over whatever is in the way that is not too high, and not into anything that is
	var a := u.global_position; var n := 14; var b := a
	for i in range(1, n + 1):
		var k := float(i) / n; var q := a.lerp(to, k); var y: float = World.I.h(q.x, q.z) + sin(k * PI) * h + .25
		if World.I.inside(q.x, y, q.z, u.radius * .6) or World.I.under < 0 and (World.I.h(q.x, q.z) < -.7 or World.I.region_at(q.x, q.z) != World.I.region_at(a.x, a.z) and not World.I.may_cross(Vector2(q.x, q.z)) and Vector2(q.x, q.z).length() > 84.0): break
		b = q
	var s := World.I.push(Vector2(b.x, b.z), u.radius); var e := World.I.at(s.x, s.y); if main.crypt.on: e = main.crypt.land(a, e)
	hop = {"t": 0.0, "T": T, "a": a, "b": e, "h": h, "f": func(): f.call(); if main.crypt.on and u: main.crypt.landed()}; if (e - a).length() > .3: turn_to((Vector3(e.x, a.y, e.z) - a).normalized())
func _land(r: float, m: float, k: float) -> void: blow(r, 360, m, {"knock": k} if k > 0 else {}); Fx.dust(u.global_position, r * .5, 14)
func _away(p: Player, dir: Vector3) -> void:
	var f := dir.normalized() if dir.length() > .2 else (fwd() if arch != "archer" else -fwd()); var a := u.global_position; u.invuln = maxf(u.invuln, .3)
	match arch:
		"hound": u.puppet.play("run", 1.4, .05, true); act_t = .1; Sfx.at("dash", a, -8, 1.3); leap(a + f * 7.6, 1.9, .5, func(): Fx.dust(u.global_position, .6, 6))
		"ghoul": sunk = 0.0; u.invuln = 3.0; act_t = 0; Sfx.at("dig", a, 0); Fx.rise(a); Fx.dust(a, 1.0, 16); u.puppet.play("rise_prone", .01, .1, true); u.puppet.create_tween().tween_property(u.puppet, "position:y", -2.1 * u.tall, .22)
		"wraith": Sfx.at("blink", a, -2, .8); Fx.soul(u.eye(), 18, Color(.4, .85, 1.0)); u.puppet.param("dissolve", .55); dash = {"t": .3, "v": f * 25.0, "through": true, "r": 0.0, "m": 0.0, "k": 0.0, "hit": []}
		"archer": u.puppet.play("dodge", 1.1, .05, true); act_t = .1; Sfx.at("dash", a, -8, 1.2); leap(a + f * 5.6, 1.4, .46, func(): Fx.dust(u.global_position, .6, 6))
		"brute": Sfx.at("monster", a, -3, .9); u.puppet.play("claw2", .8, .1, true); var t := p.ground_aim(9.0) if dir.length() < .2 else a + f * 8.0; leap(t, 4.6, .8, func(): _land(6.0, 1.8, 12.0); Fx.shake(.8); Fx.ring(u.global_position, 6.0, Fx.SOUL, .5); Sfx.at("slam", u.global_position, 3))
		"rider": u.horse.play("roar", 1.6, .1, true); Sfx.at("whinny", a, -8, 1.1); leap(a + f * 10.0, 2.4, .7, func(): Fx.dust(u.global_position, 1.2, 12); u.horse.current = "")
		"soldier", "knight": var big := arch == "knight"; u.puppet.play("bash" if not big else "run", 1.0 if not big else 1.8, .06, true); turn_to(f); Sfx.at("dash", a, -3, .8); dash = {"t": .42 if big else .34, "v": f * (18.0 if big else 17.0), "through": false, "r": 1.6 if big else 1.3, "m": 1.5 if big else 1.1, "k": 11.0 if big else 8.0, "hit": []}
		_: u.puppet.play("dodge", 1.1, .05, true); Sfx.at("dash", a, -6); dash = {"t": .3, "v": f * 17.0, "through": false, "r": 0.0, "m": 0.0, "k": 0.0, "hit": []}
func _surface() -> void:
	## up again, on the other side of it
	var w := sunk >= 0; sunk = -1.0; var s := World.I.settle(Vector2(u.global_position.x, u.global_position.z), u.radius); u.global_position = World.I.at(s.x, s.y); if main.crypt.on: u.global_position = main.crypt.land(u.global_position, u.global_position)
	if not w: u.puppet.param("dissolve", 0.0); Fx.soul(u.eye(), 14, Color(.4, .85, 1.0)); return
	u.invuln = .3; u.puppet.create_tween().tween_property(u.puppet, "position:y", 0.0, .16); play("claw1", 1.3, .5); Fx.rise(u.global_position); Fx.dust(u.global_position, 1.6, 26); Sfx.at("dig", u.global_position, 2, 1.2); Fx.shake(.25); blow(3.0, 360, 1.6, {"knock": 7.0})

# ------------------------------------------------------------------ what is done to them, and what they do
func soak(a: float, by: Node, o: Dictionary) -> float:
	## a good deal less gets through while you are in there. Nothing at all does, if there is a shield in the way of it
	quiet = 5.0; a *= .62
	if guard > 0 and by and is_instance_valid(by) and by is Node3D and not o.get("dot", false):
		var d: Vector3 = by.global_position - u.global_position; d.y = 0
		if d.normalized().dot(fwd()) > .1:
			Sfx.at("block", u.global_position, 1, 1.2 if guard < .3 else .95); Fx.burst(u.eye() + fwd() * .6, {"n": 14, "col": Color(1, .9, .6), "speed": 5.0, "size": .12, "grav": -4.0, "life": .3})
			if guard < .32:  # just as it landed
				up = -1.0; Fx.stop(.07); Fx.shake(.25); if by is Unit and d.length() < 5.0: by.lull(1.5); by.hit_t = -1
				Game.flags["parried"] = int(Game.flags.get("parried", 0)) + 1; main.crypt.parried(); return 0.0
			return a * .12
	if Game.hud and by and is_instance_valid(by) and by is Node3D: var w: Vector3 = by.global_position - u.global_position; Game.hud.hurt_from(atan2(-w.x, -w.z), clampf(a / u.mhp * 6.0, .3, 1.0))
	if not o.get("dot", false): Fx.shake(clampf(a / u.mhp * 2.0, .08, .4))
	return a
func _died(w: Node, by: Node) -> void:
	if not on() or by != u or w.team != Data.HUMAN: return
	kills += 1; if u.entry.has("kills"): u.credit()
	var k := "bk_" + arch; Game.flags[k] = int(Game.flags.get(k, 0)) + 1
	if int(Game.flags[k]) == 10: Game.points += 1; Game.toast.emit("Ten, as %s.   +1 skill point" % {"hound": "a hound", "ghoul": "one of the slow ones", "soldier": "a soldier", "archer": "an archer", "wraith": "a ghost", "knight": "a knight", "brute": "something large", "rider": "a rider", "burner": "a cinderman", "caster": "somebody else's prayer"}[arch], "soul"); Sfx.ui("quest", -4)
func tally() -> int: return KITS.keys().reduce(func(a, k): return a + int(Game.flags.get("bk_" + k, 0)), 0)
func prompt() -> String:
	## who you would be next
	if not known() or bound or refused() != "" and not on(): return ""
	var p: Player = main.player; if not on() and (p.combat > 0 or p.speed_now > .6): return ""
	var t := seek(); if t == null or not on() and p.cam.global_position.distance_to(t.eye()) > 14.0: return ""
	return "[center][b][color=#73ffb8]Z[/color][/b]   Step into %s   [color=#7a9]%s[/color][/center]" % [_name(t), t.def.n]
