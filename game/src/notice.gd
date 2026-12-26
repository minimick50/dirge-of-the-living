class_name Notice extends Node
## What the living know about you by now, and what they mean to do about it.

const BOARDS := 14
const COMPANY := [["Tamsin Candlewick", "tamsin", "fire", "found lost things"], ["Brother Nock", "nock", "holy", "thought somebody ought to"], ["Gaffer Bray", "bray", "swift", "had a horse to feed"]]
var main: Node; var boards: Array = []; var bells := {}; var ringer := {}; var think := 0.0; var party: Array = []; var due := 240.0; var calm := 0.0

func reset() -> void: boards.clear(); bells.clear(); ringer.clear(); party.clear(); due = 240.0; calm = 0.0
func score() -> int: return Game.kills + 140 * int(Game.flags.get("raids", 0)) + 70 * main.shore.tally() + 90 * range(5).filter(func(i): return Game.has("fallen%d" % i)).size()
func stage() -> int:
	var s := score(); var n := 0
	for q in Data.FAME: n += int(s >= int(q[0]))
	return n - 1
func price() -> int: return 40 + int(score() * 2.5) / 10 * 10

# ------------------------------------------------------------------ boards by the road
func place() -> void:
	## one beside every other signpost, outside the lands' own hearts, and a bell for each town that lacks one
	boards.clear(); var G: Array = main.world.info.signs; var k := 0
	for i in range(0, G.size(), 2):
		if k >= BOARDS: break
		var s: Dictionary = G[i]; var f := Vector3(sin(s.yaw), 0, cos(s.yaw)); var at: Vector3 = main.world.ground(Vector3(s.x, 0, s.z) + Vector3(f.z, 0, -f.x) * 2.7); var q: Vector2 = main.world.settle(Vector2(at.x, at.z), .9); at = main.world.at(q.x, q.y)
		var m := Mats.prop("notice_board"); m.add_to_group("state"); main.add_child(m); m.global_position = at; m.rotation.y = s.yaw; var w := k; k += 1; var pic := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(.62, .78); pic.mesh = qm; var mt := StandardMaterial3D.new(); mt.roughness = .95; pic.material_override = mt; m.add_child(pic); pic.position = Vector3(0, 1.5, .066); pic.rotation.z = .03 * sin(w * 2.3); pic.visibility_range_end = 60.0
		var b := {"at": at, "pic": pic, "i": w}; boards.append(b); _paste(b); main.thing(at + f * .8, 2.6, "Read the notice", func(): read(b), func(): return Game.step > 0 and not Game.has("nt_%d" % w))
	for t in Data.BELLS:
		var c: Vector3 = main.where(t); var at := Vector3.INF
		for b: Transform3D in main.world.spots.get("bell_frame", []): if b.origin.distance_to(c) < 30: at = b.origin
		if at == Vector3.INF: var q: Vector2 = main.world.settle(Vector2(c.x + 7.5, c.z - 6.0), 1.2); at = main.world.at(q.x, q.y); var m := Mats.prop("bell_frame"); m.add_to_group("state"); main.add_child(m); m.global_position = at
		bells[t] = {"at": at, "quiet": 0.0}
func _paste(b: Dictionary) -> void: b.pic.visible = not Game.has("nt_%d" % b.i) and Game.step > 0; (b.pic.material_override as StandardMaterial3D).albedo_texture = load("res://assets/icons/poster%d.png" % likeness())
func likeness() -> int: return 0 if stage() < 1 else Data.growth(Game.level)
func words(i: int) -> String:
	var L: Array = Data.NOTICES[clampi(stage(), 0, Data.NOTICES.size() - 1)]; return (L[i % L.size()] as String).replace("%PRICE%", str(price())).replace("%KILLS%", str(Game.kills)).replace("%HORDE%", str(Game.roster.size()))
func read(b: Dictionary) -> void: Sfx.ui("paper", -4); main.menu.notice(b)
func tear(b: Dictionary) -> void:
	Game.put("nt_%d" % b.i); _paste(b); var n := torn(); Sfx.ui("paper", 0); var pay := 20 + 9 * Game.level; Game.souls += pay; Game.toast.emit("You keep it.   (%d of %d)   +%d souls" % [n, boards.size(), pay], "soul"); Game.changed.emit()
	if n == boards.size(): Game.give("ch13")
func torn() -> int: return range(BOARDS).filter(func(i): return Game.has("nt_%d" % i)).size()

# ------------------------------------------------------------------ as time goes by
func update(dt: float) -> void:
	think -= dt; calm -= dt
	for t in bells: bells[t].quiet -= dt
	_ring(dt); if think > 0: return
	think = .7; var p: Vector3 = main.player.global_position; var s := stage(); if s > int(Game.flags.get("fame", 0)): _famous(s)
	for b in boards: if b.at.distance_to(p) < 60.0: _paste(b)
	_alarm(p); _company(p)
func _famous(s: int) -> void:
	Game.put("fame", s); Game.toast.emit("They are calling you:  %s" % Data.FAME[s][1], "quest"); if s in [1, 2, 4]: main.director.voice("nt%d" % {1: 1, 2: 2, 4: 3}[s])

func _alarm(p: Vector3) -> void:
	## somebody always thinks of the bell
	if not ringer.is_empty() or main.boss_live != "" or not main.raid.on.is_empty(): return
	for t in bells:
		var b: Dictionary = bells[t]; if b.quiet > 0 or b.at.distance_to(p) > 55.0 or not main.life.towns.has(t): continue
		var L: Array = main.life.towns[t].live.filter(func(u): return is_instance_valid(u) and not u.dead and not u.gone and u.born == Data.HUMAN); if not L.any(func(u): return u.scare > 0): continue
		var best: Unit = null; var bd := 34.0
		for u in L: var d: float = u.global_position.distance_to(b.at); if d < bd and Field.nearest(u.global_position, Data.HUMAN, 6.0) == null: bd = d; best = u
		if best == null: continue
		ringer = {"u": best, "t": t, "left": 2.4, "since": 0.0}; best.route = [b.at + Vector3(.9, 0, .9)]; best.march = best.def.spd * 1.05; best.errand = true; main.hud.shout(best, ["The bell! Get to the bell!", "Somebody ring the bell! ...All right, me, then.", "Hold them! I'll get to the bell!"].pick_random()); return
func _ring(dt: float) -> void:
	if ringer.is_empty(): return
	var u: Variant = ringer.u; var b: Dictionary = bells[ringer.t]; ringer.since += dt
	if not is_instance_valid(u) or u.dead or u.gone: Game.toast.emit("The bell stays quiet", "soul"); b.quiet = 100.0; ringer.clear(); return
	if ringer.since > 25.0: u.errand = false; b.quiet = 45.0; ringer.clear(); return
	if u.flat(b.at) > 3.6: return
	if ringer.left == 2.4: Game.toast.emit("Someone is ringing the alarm", "warn")
	var was: float = ringer.left; ringer.left -= dt; if int(was / .6) != int(ringer.left / .6): Sfx.at("bell", b.at, 3, 1.25)
	if ringer.left > 0: return
	u.errand = false; b.quiet = 200.0; ringer.clear(); _answer(b.at)
func _answer(at: Vector3) -> void:
	## and somebody always comes
	var r: int = main.world.region_at(at.x, at.z); var info: Dictionary = main.world.info.regions[r]; var lv := clampi(Game.level, int(info.lv[0]), int(info.lv[1]) + 2); var g := Vector3.INF
	for t in 30: var a := randf() * TAU; var q := at + Vector3(sin(a), 0, cos(a)) * randf_range(44, 54); if main.world.region_at(q.x, q.z) == r and main.world.grad(q.x, q.z).length() < .5 and main.world.h(q.x, q.z) > 1.0: g = q; break
	if g == Vector3.INF: return
	Sfx.ui("horn", -3); Game.toast.emit("Help is coming, from the fields", "warn")
	for l in ["gpq", "ggap", "gaah", "gkas", "kkrs", "kgra"][r]: var s: Vector2 = main.world.settle(Vector2(g.x + randf_range(-4, 4), g.z + randf_range(-4, 4)), .7); var u := Field.spawn(Data.LETTER[l], main.world.at(s.x, s.y), Data.HUMAN, lv); u.route = [at]; u.march = u.def.spd * .85; u.awake = true; u.home = at

# ------------------------------------------------------------------ Candlewick, Nock and Bray
func met() -> int: return int(Game.flags.get("cw_n", 0))
func here() -> Array: return party.filter(func(u): return is_instance_valid(u) and not u.dead and not u.gone)
func _company(p: Vector3) -> void:
	if party.is_empty():
		if stage() < 2 or met() >= 3 or Game.time < float(Game.flags.get("cw_t", 0.0)): return
		due -= .7; if due > 0 or main.battle.st > 0 or main.fight_hold > 0 or main.boss_live != "" or not main.life.ev.is_empty() or not main.necro.siege.is_empty() or not main.raid.on.is_empty() or Game.player.horse or main.shore.here != "" or main.world.corrupt(p.x, p.z) > .4 and randf() < .9: return
		if main.quest.spots().any(func(q): return Vector2(q.x - p.x, q.z - p.z).length() < 55.0): return  # not in the middle of something
		var s: Array = main.life._road_near(p, 9.0, 22.0); if s.is_empty(): return
		var q: Vector3 = main.world.at(s[0][s[1]][0], s[0][s[1]][1]); if main.world.grad(q.x, q.z).length() > .4: return
		due = 60.0; await main.director.company(met(), q); _stand(q); return
	var L := here()
	if met() < 3 and L.any(func(u): return u.hp < u.mhp * .38): _leave(); return
	if L.is_empty() and met() >= 3: party.clear(); Game.put("cw_done"); Game.gain(300 + 90 * Game.level); Game.toast.emit("Candlewick, Nock and Bray", "quest"); main.director.voice("cw11"); for k in ["st10", "sh11", "ch14"]: Game.give(k)
	elif not L.is_empty() and L[0].global_position.distance_to(p) > 120.0: for u in L: u.remove(); party.clear(); Game.flags["cw_n"] = met() - 1; due = 60.0
func _stand(q: Vector3) -> void:
	Game.flags["cw_n"] = met() + 1; party.clear(); var L := maxi(12, Game.level)
	for i in 3: var s: Vector2 = main.world.settle(Vector2(q.x + (i - 1) * 2.4, q.z + absf(i - 1) * .8), .8); var c: Array = COMPANY[i]; var u := Field.spawn(c[1], main.world.at(s.x, s.y), Data.HUMAN, L, {"name": c[0], "epi": c[3], "job": "candlewick"}); u.make_elite(c[0], c[2]); u.awake = true; u.target = Game.player; party.append(u); if i == 0: u.puppet.add_child(wick())
static func wick() -> OmniLight3D: var l := OmniLight3D.new(); l.light_color = Color(1, .6, .22); l.light_energy = 1.3; l.omni_range = 4.0; l.position = Vector3(0, 2.05, .25); return l
func _leave() -> void:
	## not today, then
	main.director.voice("cw5" if met() == 1 else "cw7"); Game.toast.emit("They know when to go. You will see them again.", "quest"); Game.souls += 80 + 30 * Game.level; Game.gain(80 + 30 * Game.level); Game.flags["cw_t"] = Game.time + 420.0; due = 60.0
	for u in here(): Fx.dust(u.global_position, 2.2, 40); Fx.burst(u.eye(), {"n": 30, "col": Color(.6, .6, .62, .7), "speed": 3.0, "size": 1.3, "grav": .6, "add": false, "life": 1.6, "grow": true}); u.remove()
	Sfx.at("explode", main.player.global_position, -4); party.clear(); Game.changed.emit()
func markers() -> Array:
	var o := here().map(func(u): return {"pos": u.global_position, "col": Color(1, .4, .2), "s": 7.0})
	if not ringer.is_empty() and is_instance_valid(ringer.u): o.append({"pos": ringer.u.global_position, "col": Color(1, .85, .3), "s": 8.0})
	return o
