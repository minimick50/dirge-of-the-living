class_name Boss extends Unit
## The Dawnsworn and the Pale Mother. Each telegraphs what it is about to do.

signal phase_changed(n: int)
var phase := 0; var move_t := 3.0; var acting := false; var active := false; var last := ""; var adds: Array = []
var sway_ := 0.0; var reel := 0.0; var falls := 0; var brk := 0.0; var brk0 := 1.0; var shell := 1.0; var chain := 0; var open_ := 0.0; var quiet := 0.0; var seized := false; var dash_tw: Tween; var restless := false
const WARM := Color(1.0, .42, .14)
# the names of the three acts of each of them
const ACT := {"sorrel": ["The Rounds", "The Smoke", "The Cure"], "hale": ["The Shield", "The Line", "The Man"], "elowen": ["Mercy", "The Vigil", "Daylight"], "bram": ["The Hunt", "The Fog", "The Fire"], "ysolde": ["The Lecture", "The Winter", "The Last Light"], "cassian": ["The Lightbearer", "The Four", "The Dawn"], "mother": ["She Who Named You", "The Dark", "All of Her"], "nan": ["Eleven Years", "The Crowd", "Somebody's Grandmother"], "captain": ["The Harpoon", "The Broadside", "The Tide"], "odile": ["The Service", "The Second Setting", "By Heart"]}
# what can be stopped, and how much of their life it takes to stop it
const STOP := {"cure": .028, "hold": .02, "sun": .05, "mercy": .028, "winter": .05, "wail": .032, "beam": .03, "hounds": .022, "rally": .022}
# quick enough to follow one another
const LINK := ["slam", "charge", "spin", "sweep", "leap", "throw", "hook", "volley", "blink", "judge", "drown", "flurry"]
const GATE := [.67, .34]
# they fight for longer than anybody else, so no one blow is the end of you
const EASE := {"sorrel": .82, "nan": .9, "captain": .76, "hale": .6, "elowen": .47, "bram": .54, "ysolde": .62, "cassian": .47, "mother": .62}

func refresh() -> void: super(); dmg *= EASE.get(kind, .9)
func act_name() -> String: return ACT.get(kind, ["", "Hurt", "Nearly done"])[phase]
func brain_living(dt: float) -> void:
	if not active: rest(); return
	if Game.main.hall.b != self: Game.main.hall.begin(self)
	if acting: return
	think -= dt; move_t -= dt
	if think <= 0 or not ok(target): think = .8; var n := Field.nearest(global_position, team, 60.0); target = Game.player if Field.ring != Vector3.INF or (randf() < [.4, .62, .7][Game.difficulty] and not Game.player.dead) else n
	if not ok(target): return
	var q := hp / mhp; var np := 2 if q <= GATE[1] + .0001 else (1 if q <= GATE[0] + .0001 else 0)
	if np > phase: turn_over(phase + 1); return
	if move_t <= 0:
		if chain <= 0 and phase > 0 and randf() < .3 + .12 * phase: chain = phase + int(restless)
		move_t = randf_range(3.8, 5.8) - phase * .6; special(); return
	fight(dt)
func tick(dt: float) -> void:
	quiet += dt
	if reel > 0:
		reel -= dt; if reel <= 0: get_up()
	elif quiet > 4.0: sway_ = maxf(0.0, sway_ - dt * .03)
	super(dt)

# ------------------------------------------------------------------ off balance
func floor_() -> float: return minf(hp, mhp * GATE[phase]) if phase < 2 and active and not dead else -INF  # nobody skips an act
func take(a: float, by: Node, o := {}) -> void:
	if dead or gone or invuln > 0: return
	var h := hp; dealt = 0.0; super(a * shell * (1.35 if reel > 0 else 1.0), by, o); var d := h - hp; if dealt <= 0 or dead or not active: return
	quiet = 0.0
	if brk > 0:  # the whole blow counts, even at the end of an act, where it takes no more life
		brk -= dealt; if brk <= 0: broken()
	elif reel <= 0 and d > 0: sway(d / mhp * 4.2 * (2.2 if open_ > 0 else 1.0) + (.012 if o.get("crit", false) else 0.0))
func sway(k: float) -> void:
	## a little nearer to going down
	if reel > 0 or dead or restless or not active: return
	sway_ += k / (1.0 + .16 * falls); if sway_ >= 1.0: fell()
func broken() -> void:
	## you stopped them, in the middle of it
	brk = 0.0; Game.toast.emit("You stopped it", "soul"); Fx.ring(global_position, 7.0, Fx.SOUL, .5); Sfx.at("ward_break", global_position, 1); Game.flags["stopped"] = int(Game.flags.get("stopped", 0)) + 1; fell(true)
func fell(sure := false) -> void:
	## on one knee, and open
	if dead or reel > 0 or restless and not sure: return
	falls += 1; sway_ = 0.0; brk = 0.0; chain = 0; open_ = 0.0; seized = false; reel = 4.8; acting = true; busy = 0; hit_t = -1; knock = Vector3.ZERO
	if dash_tw: dash_tw.kill()
	global_position = World.I.ground(global_position); Fx.slow(.3, .3); Fx.shake(.45); Fx.ring(global_position, 5.0, Color(1, .8, .4), .6); Fx.burst(eye(), {"n": 26, "col": Color(1, .85, .5), "speed": 7.0, "size": .16, "grav": -8.0, "life": .7}); Sfx.at("hit_metal", global_position, 5, .6); Sfx.at("bell", global_position, -2, .6)
	var l := puppet.play("stagger", 1.0, .08, true); if not def.get("fly", false): _knees(l * .8)
	if Game.main.wants_tips("tip_reel"): Game.main.hud.hint("They have lost their footing. Everything hurts them more until they get up. Go to them and press E.", 9)
	Game.main.hall.fell(self)
func _knees(t: float) -> void: await wait(t); if reel > .3 and not dead: puppet.play("knees_idle", 1.0, .25)
func get_up() -> void:
	reel = 0.0; Game.main.hall.let_go(); if dead or not is_inside_tree(): return
	acting = false; move_t = .9; idle(); Fx.ring(global_position, 3.0, WARM, .4)
func seize() -> void:
	## you take hold of them, and you take some of it out
	if reel <= 0 or seized or dead: return
	seized = true; reel = maxf(reel, 1.9); var p: Player = Game.player; var d := global_position - p.global_position; d.y = 0; p.facing = atan2(d.x, d.z); p.lock_t = .9; p.invuln = maxf(p.invuln, 1.3); p.act("raise", 1.5); Sfx.at("drain", global_position, 4, .8); Fx.slow(.4, .35)
	for i in 5: Fx.beam(eye() + Vector3(randf_range(-.4, .4), randf_range(-.6, .4), 0), p.global_position + Vector3(0, 1.4, 0), Fx.SOUL, .05 + .03 * (i % 2), .5 + i * .08)
	Fx.apparition(global_position + Vector3.UP * 2.4, rotation.y, 2.6 * maxf(tall, 1.0), Fx.SOUL, 1.0); await wait(.42); if dead or not is_inside_tree(): return
	p.heal(Game.max_hp() * .22); p.ess = Game.max_ess(); Fx.soul(p.global_position + Vector3.UP, 30); Fx.shake(.5); Sfx.at("banshee", global_position, 0); Game.flags["seized"] = int(Game.flags.get("seized", 0)) + 1
	for u in Field.allies(): if u.global_position.distance_to(global_position) < 18.0: u.heal(u.mhp * .2); u.buff = 6.0
	take(mhp * .045, p, {"nb": true, "crit": true})
func turn_over(np: int) -> void:
	## the next act
	phase = np; act("roar" if puppet.anim.has_animation("roar") and not def.get("fly", false) else "wraith_cast", .9); invuln = 1.7; chain = 0; sway_ = 0.0; shell = 1.0; Fx.slow(.35, .4); Fx.shake(.6); Fx.ring(global_position, 10.0, Fx.HOLY if kind != "mother" else Fx.VOID, .7); Fx.light(eye(), Fx.HOLY if kind != "mother" else Fx.VOID, 9, .8, 18)
	for u in Field.within(global_position, team, 8.0): u.take(dmg * .3, self, {"knock": 14.0, "nb": true})
	phase_changed.emit(np); Game.main.hall.turn_(self, np); await wait(1.5); if alive() and acting: done(); move_t = 1.2
func winded() -> void:
	## that was a great deal to do in one go
	acting = true; open_ = 1.7; puppet.play("stagger", .55, .2, true); if Game.main.wants_tips("tip_wind"): Game.main.hud.hint("They are out of breath. Hit them now, and they will lose their footing sooner.", 8)
	for i in 3: Fx.burst(eye(), {"n": 6, "pic": "smoke", "col": Color(.8, .85, .9, .3), "speed": .8, "size": .6, "grav": .4, "add": false, "life": .8}); await wait(.55); if not alive(): return
	open_ = 0.0; if acting: done()

func ray(a: Vector3, b: Vector3, col: Color, w: float) -> MeshInstance3D: var m := Fx.beam(a, b, col, w, 0); m.reparent(self); m.top_level = true; return m  # if I go, it goes
func wait(t: float) -> void: await get_tree().create_timer(t, false, true).timeout
func here() -> bool: return is_instance_valid(self) and not dead and is_inside_tree()
func alive() -> bool: return here() and reel <= 0
func aoe(p: Vector3, r: float, t: float, mul: float, col := WARM, o := {}) -> void:
	Fx.telegraph(p, r, t, col); await wait(t)
	if not alive(): return
	Field.harm(p, team, r, dmg * mul, self, o); Fx.ring(p, r, col, .4)
func act(c: String, sp := 1.0) -> float: acting = true; hit_t = -1; busy = 0; return puppet.play(c, sp, .12, true)
func done() -> void:
	acting = false; brk = 0.0; if not alive(): return
	idle(); if chain > 0: chain -= 1; move_t = .3; if chain == 0 and last in LINK: winded()
func dash(p: Vector3, t: float) -> void: var a := global_position; var tw := create_tween(); dash_tw = tw; tw.tween_method(func(k: float): global_position = World.I.walk(global_position, Vector2(lerpf(a.x, p.x, k) - global_position.x, lerpf(a.z, p.z, k) - global_position.z), radius, true), 0.0, 1.0, t)
func call_help(kinds: Array, r := 9.0) -> void:
	adds = adds.filter(func(u): return is_instance_valid(u) and not u.dead); if adds.size() > 5: return
	for k in kinds: var a := randf() * TAU; var u := Field.spawn(k, global_position + Vector3(sin(a), 0, cos(a)) * r, team, maxi(1, lv - 1)); u.awake = true; adds.append(u); Fx.pillar(u.global_position, Fx.HOLY if kind != "mother" else Fx.VOID, 6, .5, .8)

## what each of them keeps back until it is hurt
const LATE := {"hale": "hold", "elowen": "wheel", "bram": "snares", "ysolde": "mirrors", "cassian": "dawn", "mother": "hands"}
func weigh(o: String, d: float, crowd: int) -> float:
	## they are not stupid. What would you do?
	match o:
		"spin", "sweep", "nova": return .5 + crowd * .5
		"slam", "flurry": return 2.0 if d < 7.0 else .5
		"charge", "leap", "hook": return 2.2 if d > 7.0 else .8
		"throw", "volley", "judge", "beam", "stars", "pillars": return 1.8 if d > 6.0 else 1.0
		"blink": return 2.4 if d < 6.0 or crowd > 4 else .4
		"rally", "hounds": return 1.6 if adds.filter(func(u): return is_instance_valid(u) and not u.dead).size() < 2 else .1
		"mercy": return 1.8 if Field.corpses_in(global_position, 30).size() > 1 else .3
	return 1.5
func special(only := "") -> void:
	var opts: Array = {"hale": ["slam", "charge", "spin", "rally"], "elowen": ["pillars", "nova", "mercy", "judge"], "bram": ["leap", "throw", "hounds", "spin"], "ysolde": ["volley", "blink", "stars", "beam"], "cassian": ["slam", "charge", "pillars", "nova", "sweep"], "mother": ["wail", "volley", "drown", "steal", "blink"]}[def.get("like", kind)].filter(func(o): return o != last)
	if def.get("like", kind) == "hale" and (phase == 0 or Field.ring != Vector3.INF): opts.erase("rally")
	if def.get("like", kind) == "cassian" and phase == 2: opts.append("sun")
	if LATE.has(kind) and phase > 0 and last != LATE[kind]: opts.append(LATE[kind])
	opts.append_array(Game.main.hall.moves(self).filter(func(o): return o != last))
	if chain > 0: var L := opts.filter(func(o): return o in LINK); if not L.is_empty(): opts = L
	if only == "":
		var d := flat(target.global_position); var crowd := Field.within(global_position, team, 6.0).size(); var W := opts.map(func(o): return sqrt(weigh(o, d, crowd))); var k: float = randf() * W.reduce(func(x, y): return x + y, 0.0); last = opts[-1]
		for i in opts.size(): k -= W[i]; if k <= 0: last = opts[i]; break
	else: last = only
	var tp: Vector3 = target.global_position; turn(tp, 1.0); var f := Vector3(sin(rotation.y), 0, cos(rotation.y)); var hc := Fx.HOLY; acting = true
	if STOP.has(last): brk0 = mhp * STOP[last] * (1.0 if Game.difficulty > 0 else .7); brk = brk0; if Game.main.wants_tips("tip_break"): Game.main.hud.hint("There is a second bar under their life. Empty it before they finish, and you will have stopped them.", 10)
	match last:
		"slam":
			var p := global_position + f * 3.2; act("heavy", .8); await aoe(p, 5.0, .95, 1.9, WARM, {"knock": 9.0}); if alive(): Fx.dust(p, 2.5, 24); Fx.shake(.45); Sfx.at("slam", p)
			if alive() and (phase > 0 or kind == "cassian"): for i in 5: Fx.pillar(global_position + f * (5 + i * 3.0), hc, 5, .6, .5); Field.harm(global_position + f * (5 + i * 3.0), team, 1.9, dmg * 1.2, self, {"knock": 5.0}); await wait(.09); if not alive(): return
			await wait(.5)
		"charge":
			var dist := clampf(flat(tp) + 4.0, 7.0, 18.0); for i in int(dist / 2.6): Fx.telegraph(global_position + f * (i + .5) * 2.6, 1.7, .75, WARM)
			act("idle_heavy"); await wait(.75); if not alive(): return
			puppet.play("run", 2.3, .1); Sfx.at("dash", global_position); dash(global_position + f * dist, dist / 24.0); var hits := []; var t := 0.0
			while t < dist / 24.0:
				for u in Field.within(global_position, team, 1.9): if not u in hits: hits.append(u); u.take(dmg * 1.7, self, {"knock": 11.0})
				await wait(.05); t += .05; if not alive(): return
			act("slash2"); await wait(.35); if alive(): Field.harm(global_position + f * 1.5, team, 3.2, dmg * 1.1, self, {"knock": 4.0}); await wait(.3)
		"spin", "sweep":
			act("slash1", 1.1); await aoe(global_position, 5.2, .55, 1.3, WARM, {"knock": 8.0}); if alive(): act("slash2", 1.2); Fx.burst(global_position + Vector3.UP, {"n": 24, "col": Color(1, .8, .5), "speed": 9.0, "size": .2, "grav": 0.0, "life": .35}); Sfx.at("swing", global_position); await wait(.45)
			if alive() and phase > 0: act("slash3", 1.1); var p2 := global_position + Vector3(sin(rotation.y), 0, cos(rotation.y)) * 3; await aoe(p2, 4.0, .5, 1.5, WARM); await wait(.4)
		"rally": act("cheer"); Sfx.at("horn", global_position, 2); call_help(["guard", "guard"] if phase == 1 else ["guard", "archer", "archer"]); await wait(1.2)
		"pillars":
			act("raise", 1.1); Sfx.at("choir_hit", global_position)
			for i in 5 + phase * 3:
				var foes := Field.foes_of(team)
				if foes.is_empty(): break
				var u: Node3D = Game.player if i % 3 == 0 and not Game.player.dead else foes.pick_random(); light(u.global_position + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))); await wait(.24 - phase * .04)
				if not alive(): return
			await wait(.7)
		"nova": act("summon", .8); await wait(.4); if alive(): await aoe(global_position, 8.5 + phase, .9, 1.7, hc, {"knock": 10.0}); if alive(): Fx.holy(global_position + Vector3.UP, 40); Fx.light(global_position + Vector3.UP * 2, hc, 9, .6, 18); Sfx.at("holy", global_position); await wait(.4)
		"mercy": ## Elowen returns the fallen to life, unless you claimed them first
			act("pray", 1); Fx.sigil(global_position, 6, .8, 1.6, hc); Sfx.at("choir_hit", global_position); await wait(1.6); if not alive(): return
			var n := 0
			for c in Field.corpses_in(global_position, 30): if n < 2 + phase: n += 1; c.claimed = true; var u := Field.spawn(c.kind, c.global_position, team, c.lv, c.person); u.awake = true; u.hp = u.mhp * .6; Fx.pillar(c.global_position, hc, 8, .7, 1.0); c.vanish()
			if n == 0: heal(mhp * .05); Fx.holy(eye())
			await wait(.4)
		"judge": act("cast", .9); await wait(.45); if alive(): for i in 3 + phase: if ok(target): Proj.fire("holy", team, eye() + Vector3(0, 1, 0), target.global_position + Vector3.UP, 13, dmg * 1.1, self, {"splash": 2.6, "size": 2.0, "home": target, "turn": 1.6}); Sfx.at("cast_small", global_position); await wait(.28); if not alive(): return
		"leap": Fx.telegraph(tp, 5.0, .62, WARM); acting = true; leap(tp, 5.0, 1.9); await wait(1.2)
		"throw": act("slash3", 1.0); await wait(.48); if alive(): for a in ([-.3, 0.0, .3] if phase == 0 else [-.5, -.25, 0.0, .25, .5]): Proj.fire("lance", team, eye(), eye() + f.rotated(Vector3.UP, a) * 10, 20, dmg * 1.2, self, {"pierce": 2}); await wait(.6)
		"hounds": act("roar", 1.2); Sfx.at("howl", global_position, 3); call_help(["hound", "hound", "hound"] if phase < 2 else ["hound", "hound", "hound", "hound"]); await wait(1.1)
		"volley":
			act("cast", 1.0); await wait(.44)
			for i in 7 + phase * 3:
				if not alive(): return
				var a := (i - 3 - phase * 1.5) * .22; Proj.fire("arcane" if kind == "ysolde" else "void", team, eye() + Vector3(0, .5, 0), eye() + f.rotated(Vector3.UP, a) * 10, 12, dmg * .85, self, {"size": 1.4, "life": 3.0}); await wait(.05)
		"blink":
			acting = true; var c := Fx.ARC if kind == "ysolde" else Fx.VOID; Fx.soul(eye(), 30, c); var a := randf() * TAU; var q: Vector3 = tp + Vector3(sin(a), 0, cos(a)) * 11.0; q = home + (q - home).limit_length(19.0); await wait(.12); if not alive(): return
			if World.I.under >= 0: q = Game.main.deep.near(q)
			var g := World.I.push(Vector2(q.x, q.z), 1.0); global_position = World.I.at(g.x, g.y); Fx.soul(eye(), 30, c); Fx.light(eye(), c, 6, .4); Sfx.at("blink", global_position); turn(tp, 1); act("summon", 1.2); await aoe(global_position, 4.5, .5, 1.1, c, {"knock": 8.0})
		"stars":
			act("raise", .9)
			for i in 8 + phase * 4:
				var foes := Field.foes_of(team)
				if foes.is_empty(): break
				var u: Node3D = Game.player if i % 2 == 0 and not Game.player.dead else foes.pick_random(); star(u.global_position + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))); await wait(.16)
				if not alive(): return
			await wait(.5)
		"beam":
			act("channel"); var b := ray(eye(), eye() + f * 22, Fx.ARC, .08); await wait(.7)
			if alive():
				Sfx.at("beam", global_position); var w := ray(eye(), eye() + f * 22, Fx.ARC, .5); var t := 0.0; var a0 := rotation.y; var dir := signf(wrapf(atan2(Game.player.global_position.x - global_position.x, Game.player.global_position.z - global_position.z) - a0, -PI, PI) + .01)
				while t < 1.7 and alive():
					t += .05; rotation.y = a0 + dir * t * .75
					var d := Vector3(sin(rotation.y), 0, cos(rotation.y)); Fx.aim_beam(w, eye(), eye() + d * 22); Fx.aim_beam(b, eye(), eye() + d * 22)
					for u in Field.foes_of(team):
						var v: Vector3 = u.global_position - global_position; v.y = 0; var al := v.dot(d)
						if al > 0 and al < 22 and (v - d * al).length() < .9: u.take(dmg * .28, self, {"nb": true})
					await wait(.05)
				if is_instance_valid(w): w.queue_free()
			if is_instance_valid(b): b.queue_free()
		"sun": act("raise", .7); Sfx.at("choir_hit", global_position, 3); var c := global_position; Fx.telegraph(c, 16, 2.2, hc); await wait(2.2); if alive(): Fx.pillar(c, hc, 40, 5, 1.4); Fx.light(c + Vector3.UP * 4, hc, 16, 1.2, 40); Fx.shake(.8); Sfx.at("holy", c, 4); for u in Field.within(c, team, 16): u.take(dmg * 2.6 * (1.0 if Vector2(u.global_position.x - c.x, u.global_position.z - c.z).length() > 5 else .4), self, {"knock": 9.0}); await wait(.6)
		"wail":
			act("wraith_cast", .6); Sfx.at("banshee", global_position, 4)
			for i in 3: aoe(global_position, 6.0 + i * 5.0, .8 + i * .35, 1.2, Fx.VOID, {"knock": 7.0})
			await wait(1.6)
		"drown":
			act("wraith_cast", .7)
			for i in 6 + phase * 3: var p: Vector3 = home + Vector3(randf_range(-15, 15), 0, randf_range(-15, 15)) if i % 2 else Game.player.global_position + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)); aoe(p, 3.6, 1.1, 1.4, Fx.VOID); await wait(.15); if not alive(): return
		"steal": ## she made the dead before you did, and calls some of them home
			act("wraith_cast", .6); Sfx.at("whisper", global_position, 4); var own := Field.allies().filter(func(u): return not u.def.get("lt", false) and u.tall < 2); own.shuffle(); 
			for u in own.slice(0, 1 + phase): u.charm_away(7.0); Fx.beam(eye(), u.eye(), Fx.VOID, .1, .8)
			await wait(1.0)
		"hold": ## behind his shield, and then all of it at once
			act("block", .6); hush = 2.8; Fx.dome(global_position, 3.4, hc, .5); Sfx.at("block", global_position, 3); if Game.hud: Game.hud.shout(self, "Hold!")
			for i in 5:
				await wait(.5); if not alive(): return
				Fx.ring(global_position, 2.2 + i * .3, hc, .45); turn(target.global_position if ok(target) else tp, .4)
			act("heavy", 1.1); await aoe(global_position, 7.5, .75, 2.0, WARM, {"knock": 13.0}); if alive(): Fx.dust(global_position, 5.0, 30); Fx.shake(.55); Sfx.at("slam", global_position, 2); await wait(.5)
		"wheel": ## light goes round, like the spokes of something. Walk with it
			act("raise", .55); Sfx.at("choir_hit", global_position, 2); var n := 3 + int(phase > 1); var a0 := randf() * TAU; var B := []; var dir := 1.0 if randf() < .5 else -1.0; var from := Vector3(0, .9, 0)
			for i in n: B.append(ray(global_position + from, global_position + from + Vector3(sin(a0 + i * TAU / n), 0, cos(a0 + i * TAU / n)) * 15.0, hc, .06))
			await wait(1.0); var t := 0.0; for b in B: if is_instance_valid(b): (b.mesh as CylinderMesh).top_radius = .3; (b.mesh as CylinderMesh).bottom_radius = .3
			Sfx.at("beam", global_position)
			while t < 4.2 and alive():
				t += .05; a0 += dir * .05 * .62; var foes := Field.foes_of(team)
				for i in n:
					var d := Vector3(sin(a0 + i * TAU / n), 0, cos(a0 + i * TAU / n)); if is_instance_valid(B[i]): Fx.aim_beam(B[i], global_position + from, global_position + from + d * 15.0)
					for u in foes:
						if not is_instance_valid(u): continue
						var v: Vector3 = u.global_position - global_position; v.y = 0; var al := v.dot(d); if al > .8 and al < 15.0 and (v - d * al).length() < .75: u.take(dmg * .24, self, {"nb": true, "dot": true})
				await wait(.05)
			for b in B: if is_instance_valid(b): b.queue_free()
		"snares": ## iron, all over the grass. They stay where he threw them
			act("slash3", .9); await wait(.45); if not alive(): return
			for i in 7 + phase * 3: var g := randf() * TAU; var q: Vector3 = tp + Vector3(sin(g), 0, cos(g)) * randf_range(1.5, 9.0); snare(q); await wait(.07); if not alive(): return
			await wait(.4)
		"mirrors": ## three of her. Two of them are only light, but the bolts are not
			acting = true; var P := []; var c := global_position; Fx.soul(eye(), 24, Fx.ARC); Sfx.at("blink", c)
			for i in 2:
				var a := TAU / 3.0 * (i + 1) + atan2(c.x - tp.x, c.z - tp.z); var L := clampf(Vector2(c.x - tp.x, c.z - tp.z).length(), 6.0, 13.0); var q := World.I.push(Vector2(tp.x + sin(a) * L, tp.z + cos(a) * L), .8); var m := Puppet.new(); get_parent().add_child(m); m.setup(def.m, def.w); m.global_position = World.I.at(q.x, q.y); m.scale = puppet.scale; m.param("rim", Color(.42, .68, 1, .95)); m.param("dissolve", .22); m.play("cast", .9, 0); P.append(m); Fx.soul(m.global_position + Vector3.UP * 1.4, 16, Fx.ARC)
			puppet.play("cast", .9, .1, true); await wait(.55)
			for k in 4 + phase:
				if not alive(): break
				var foe: Vector3 = Game.player.global_position if not Game.player.dead else tp
				for m in [puppet] + P: if is_instance_valid(m): var o: Vector3 = m.global_position + Vector3(0, 1.7, 0); m.global_rotation.y = atan2(foe.x - o.x, foe.z - o.z); Proj.fire("arcane", team, o, foe + Vector3(0, 1.0, 0), 11.5, dmg * .6, self, {"size": 1.2, "life": 2.6})
				Sfx.at("cast_small", global_position, -2); await wait(.42)
			puppet.rotation = Vector3.ZERO; for m in P: if is_instance_valid(m): m.fade("dissolve", .22, 1.0, .7).tween_callback(m.queue_free)
			if alive(): await wait(.3)
		"dawn": ## it comes up on one side of the field, and crosses it. There are two places to stand
			act("raise", .6); Sfx.at("choir_hit", global_position, 3); var side := Vector3(f.z, 0, -f.x); var n := 13; var g1 := randi_range(1, 5); var g2 := randi_range(7, 11); var W := []; var back := global_position - f * 5.0
			for i in n:
				if i in [g1, g1 + 1, g2, g2 + 1]: continue
				var q := back + side * (i - (n - 1) * .5) * 2.2; var m := ray(q, q + Vector3(0, 7, 0), hc, .55); (m.material_override as ShaderMaterial).set_shader_parameter("up", 1.0); W.append([m, q]); Fx.telegraph(World.I.ground(q + f * 6.0), 1.0, 1.2, hc)
			await wait(1.2); var t := 0.0; var hits := []; Sfx.at("holy", global_position, 1)
			while t < 2.6 and alive():
				t += .05
				for w in W:
					var q: Vector3 = World.I.ground(w[1] + f * t * 11.5); if is_instance_valid(w[0]): Fx.aim_beam(w[0], q + Vector3(0, -.3, 0), q + Vector3(0, 7, 0))
					for u in Field.within(q, team, .85): if not u in hits: hits.append(u); u.take(dmg * 1.7, self, {"knock": 8.0})
				await wait(.05)
			for w in W: if is_instance_valid(w[0]): w[0].queue_free()
			await wait(.3)
		"hands": ## everybody she ever put down there, reaching
			act("wraith_cast", .6); Sfx.at("bone_up", global_position, 2); Fx.shake(.25)
			for k in 3 + phase:
				var a := atan2(tp.x - global_position.x, tp.z - global_position.z) + (k - (2 + phase) * .5) * .42; reach(Vector3(sin(a), 0, cos(a)))
			await wait(2.0)
		_: await Game.main.hall.play(self, last)
	if alive(): done()

func snare(q: Vector3) -> void:
	q = World.I.ground(q); Fx.telegraph(q, 1.0, .7, WARM); var par := get_parent(); var t := 0.0; var by := self; var m := Mats.prop("fx_trap"); par.add_child(m); m.global_position = q + Vector3(0, 5, 0); m.rotation.y = randf() * TAU; m.scale = Vector3.ONE * 1.5; var tw := m.create_tween(); tw.tween_property(m, "global_position:y", q.y + .02, .4).set_ease(Tween.EASE_IN); tw.tween_interval(9.0); tw.tween_property(m, "scale", Vector3.ONE * .01, .4); tw.tween_callback(m.queue_free); await wait(.7); Sfx.at("hit_metal", q, -12, .7)
	while t < 9.0 and is_instance_valid(by) and by.here():
		t += .1
		for u in Field.within(q, team, .8):
			if is_instance_valid(m): var sh := Mats.prop("fx_trap_shut"); par.add_child(sh); sh.global_transform = m.global_transform; m.visible = false; sh.create_tween().tween_callback(sh.queue_free).set_delay(2.0)
			u.take(dmg * .9, self, {"nb": true}); Sfx.at("hit_metal", q, 0, .8); if u is Unit: u.root_t = maxf(u.root_t, 1.8)
			else: u.lock_t = maxf(u.lock_t, 1.3)
			return
		await wait(.1)
func reach(d: Vector3) -> void:
	for i in 9:
		if not alive(): return
		var q := World.I.ground(global_position + d * (2.4 + i * 1.7)); Fx.telegraph(q, 1.15, .5, Fx.VOID); _grab(q); await wait(.1)
func _grab(q: Vector3) -> void:
	await wait(.5); if not alive(): return
	Player.spikes(q, get_parent()); for u in Field.within(q, team, 1.15): u.take(dmg * .85, self, {"nb": true}); if u is Unit: u.root_t = maxf(u.root_t, 1.2)
func light(p: Vector3) -> void: p = World.I.ground(p); await aoe(p, 2.4, .85, 1.25, Fx.HOLY); if alive(): Fx.pillar(p, Fx.HOLY, 12, .9, .5); Sfx.at("holy_small", p, -6)
func star(p: Vector3) -> void: p = World.I.ground(p); Fx.telegraph(p, 2.6, .9, Fx.ARC); await wait(.6); if alive(): Fx.beam(p + Vector3(4, 16, 2), p, Fx.ARC, .2, .35); await wait(.3); if alive(): Field.harm(p, team, 2.6, dmg * 1.15, self, {"knock": 4.0}); Fx.burst(p + Vector3.UP * .3, {"n": 18, "col": Fx.ARC, "speed": 7.0, "size": .26, "grav": -6.0, "life": .5}); Sfx.at("ice", p, -6)
