class_name Necro extends Node
## The Paupers' Field comes back to life, so to speak: buildings, sieges, and a list of names to cross off.

var main: Node; var siege := {}; var elites := {}; var think := 0.0; var altar := Vector3.ZERO; var gaps := []
func reset() -> void: siege = {}; elites.clear()
func plot(k: String) -> Dictionary:
	for q in main.world.info.plots: if q.k == k: return q
	return {}
func title(k: String) -> String: return Data.WORKS[k][0]
func cost(k: String) -> int: return [250, 700, 1800, 0][Game.nb(k)]

# ------------------------------------------------------------------ buildings
func place() -> void:
	## everything already raised, the bell, and an offer standing on every empty plot
	main.world.remove("nb"); altar = (main.world.spots["altar"][0] as Transform3D).origin
	for q in main.world.info.plots:
		var k: String = q.k; for t in Game.nb(k): _lay(k, t, false)
		main.thing(main.world.at(q.x, q.z), 6.5, func(): return "%s   (%s)" % [title(k), "raise it, %d souls" % cost(k) if Game.nb(k) == 0 else "tier %d of 3" % Game.nb(k)], func(): main.menu.necropolis(), func(): return Game.step > 1 and siege.is_empty(), Color(.4, 1, .75))
	var b: Vector3 = main.director.stage(altar + Vector3(10, 0, 1), 1.8); var m := Mats.prop("bell_frame"); m.add_to_group("state"); main.add_child(m); m.global_position = b; m.rotation.y = .5; main.world.add_circle(b.x, b.z, .9, b.y + 3, "nb")
	main.thing(b, 3.6, func(): return "Ring the bell   (let them come)" if siege.is_empty() else "Ring the bell   (end the siege)", func(): bell(), func(): return Game.has("boss_hale"), Color(1, .75, .4))
func raise_work(k: String) -> void:
	if Game.nb(k) >= 3 or Game.souls < cost(k): return
	Game.souls -= cost(k); var t := Game.nb(k); Game.put("nb_" + k, t + 1); _lay(k, t, true); Game.toast.emit("%s, tier %d" % [title(k), t + 1], "quest"); Sfx.ui("quake", -6); Sfx.ui("raise", -4); Game.changed.emit(); Game.save_game()
	for u in Field.allies(): u.refresh()
	if not Game.has("nb_first"): Game.put("nb_first"); main.director.voice("nb_first")
	elif t == 0: main.director.voice("nb_" + k)
func _lay(k: String, t: int, live: bool) -> void:
	var q := plot(k); var b := Basis(Vector3.UP, q.yaw); var c := Vector3(q.x, 0, q.z); var i := 0
	for e in Data.WORKS[k][2][t]:
		var p: Vector3 = main.world.ground(c + b * Vector3(e[1], 0, e[2])); var m := Mats.prop(e[0]); m.add_to_group("state"); m.visibility_range_end = 340.0 if e[0] == "soul_spire" else 170.0; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if e[0] in ["bone_pile", "charnel_pit"] else GeometryInstance3D.SHADOW_CASTING_SETTING_ON; main.add_child(m); m.global_transform = Transform3D((b * Basis(Vector3.UP, deg_to_rad(e[3]))).scaled(Vector3.ONE * e[4]), p + Vector3(0, e[5] if e.size() > 5 else 0.0, 0)); i += 1
		var r: float = Data.GIRTH.get(e[0], .5) * e[4]; if r > 0 and e.size() < 6: main.world.add_circle(p.x, p.z, r, p.y + 3, "nb")
		if live: var y := m.position.y; m.position.y = y - 4.5; var w := m.create_tween(); w.tween_interval(.12 * i); w.tween_callback(func(): Fx.dust(p, 1.4, 14); Fx.bone(p, 10); Sfx.at("bone_up", p, -4)); w.tween_property(m, "position:y", y, 1.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if t == 0: var l := OmniLight3D.new(); l.light_color = Color(1, .5, .2) if k == "forge" else Color(.35, 1, .7); l.light_energy = 2.2; l.omni_range = 9; l.distance_fade_enabled = true; l.distance_fade_begin = 50; l.distance_fade_length = 15; l.add_to_group("state"); main.add_child(l); l.global_position = main.world.ground(c) + b * Vector3(0, 3.0, 1.6)
	if live: Fx.sigil(main.world.ground(c), 8, .8, 2.0); Fx.pillar(main.world.ground(c), Fx.SOUL, 22, 1.6, 2.2); Fx.shake(.5)
func fill() -> int:
	## the Charnel Pit: nameless dead take the empty places in your command when you rest
	var most: int = [0, 4, 8, 14][Game.nb("pit")]; var n := 0; var kinds := ["skeleton", "zombie", "skeleton_archer", "skeleton"]
	while n < most and Game.used() < Game.command(): Game.roster.append({"kind": kinds[n % 4], "src": ["guard", "peasant", "archer", "guard"][n % 4], "name": "Nameless", "epi": "was never asked", "lv": 0, "kills": 0, "id": Game.next_id}); Game.next_id += 1; n += 1
	return n

func candle(p: Vector3, t: float, burn: float, f := 0, full := false) -> void:
	## a corpse candle: it feeds on the living, and you feed on it
	var n := Node3D.new(); Fx.where().add_child(n); n.global_position = p; var m := Mats.prop("soul_brazier"); m.scale = Vector3.ONE * .8; n.add_child(m); var l := OmniLight3D.new(); l.light_color = Fx.SOUL; l.light_energy = 2.5; l.omni_range = 9; l.position.y = 1.6; n.add_child(l); if f != 1: Fx.sigil(p, 7, .5, t)
	Sfx.at("curse", p, -3); var R := 10.0 if f == 1 and full else 7.0
	while t > 0 and is_instance_valid(n):
		await get_tree().create_timer(.5, false).timeout; t -= .5; if not is_instance_valid(n): return
		var pl: Player = Game.player; if f == 1: p = pl.global_position + Vector3(sin(pl.yaw - 2.2), 0, cos(pl.yaw - 2.2)) * 1.8; n.create_tween().tween_property(n, "global_position", World.I.ground(p), .5)
		for u in Field.within(p, Data.UNDEAD, R): u.take(burn, pl, {"nb": true}); pl.ess = minf(Game.max_ess(), pl.ess + 1.5); Fx.soul(u.eye(), 3)
		if f != 2: continue
		for u in Field.allies(): if u.flat(p) < R + 1.0 and u.hp < u.mhp: u.heal(u.mhp * .06); Fx.soul(u.eye(), 2)
		if pl.flat(p) < R + 1.0: pl.heal(Game.max_hp() * .012)
		if full: for c in Field.corpses_in(p, R): if Forms.up(c): break
	if is_instance_valid(n): Fx.soul(p + Vector3.UP, 20); n.queue_free()

# ------------------------------------------------------------------ each frame
func update(dt: float) -> void:
	if not siege.is_empty(): _siege(dt)
	think -= dt; if think > 0: return
	think = .7; var p: Vector3 = main.player.global_position
	for j in jobs(): if j.t == "hunt": _hunt(j, p)

# ------------------------------------------------------------------ sieges
func _gaps() -> Array:
	## the ways through the graveyard's iron fence, as angles round its middle
	if not gaps.is_empty(): return gaps
	var c: Vector3 = main.where("start")
	for i in 90:
		var a := i * TAU / 90; var clear := true
		for r in range(28, 41): var v := Vector2(c.x + sin(a) * r, c.z + cos(a) * r); if main.world.push(v, .6).distance_to(v) > .05: clear = false; break
		if clear: gaps.append(a)
	return gaps
func _open(from: Vector3, o: Array) -> bool:
	## can the whole way be walked, or does it run into a tree, a wall or a bank?
	var p := from
	for q in o:
		var n := maxi(1, int(p.distance_to(q) / 1.5))
		for i in range(1, n + 1): var v := p.lerp(q, float(i) / n); if main.world.grad(v.x, v.z).length() > .62 or main.world.push(Vector2(v.x, v.z), .45).distance_to(Vector2(v.x, v.z)) > .5: return false
		p = q
	return true
func _far(p: Vector3, o: Array) -> float:
	var d := 0.0; for q in o + [altar]: d += p.distance_to(q); p = q
	return d
func way(from: Vector3) -> Array:
	## round the outside of the fence to the nearest gap, then in
	var c: Vector3 = main.where("start"); var a := atan2(from.x - c.x, from.z - c.z); var best := 9.0
	for g in _gaps(): var d := angle_difference(a, g); if absf(d) < absf(best): best = d
	var o := []; if best > 8: return o
	var n := int(absf(best) / .3)
	for i in range(1, n + 1): var b := a + best * i / (n + 1.0); var v: Vector2 = main.world.push(Vector2(c.x + sin(b) * 40, c.z + cos(b) * 40), 1.2); o.append(main.world.at(v.x, v.y))
	for r in [39.0, 28.0]: o.append(main.world.at(c.x + sin(a + best) * r, c.z + cos(a + best) * r))
	return o
func bell() -> void:
	if not siege.is_empty(): over("You ring them home. They go, looking back."); return
	if main.boss_live != "" or main.fight_hold > 0 or not main.raid.on.is_empty(): Game.toast.emit("Not while you are fighting", "warn"); return
	Sfx.ui("bell", 2); siege = {"wave": 0, "hp": 100.0, "live": [], "rest": 7.0, "look": 4.0, "from": Game.time}; main.life.evt = maxf(main.life.evt, 60.0); main.director.voice("sg_start"); Game.toast.emit("Hold the crypt. Keep them away from the altar.", "quest")
	var guards: int = [0, 3, 5, 8][Game.nb("wall")]
	for i in guards: var a := i * 2.4; var u := Field.spawn("shade", main.world.ground(altar + Vector3(sin(a), 0, cos(a)) * 6.0), Data.UNDEAD, Game.level); u.life = 0; u.temp = true; Fx.rise(u.global_position)
func foes() -> Array: return siege.get("live", []).filter(func(u): return is_instance_valid(u) and not u.dead and not u.gone and u.team == Data.HUMAN)
func _siege(dt: float) -> void:
	var p: Vector3 = main.player.global_position; main.patrol = maxf(main.patrol, 20.0)
	if p.distance_to(altar) > 130 and not main.dying: over("You left them to it. The altar is cold when you come back."); return
	if siege.rest > 0:
		siege.rest -= dt
		if siege.rest <= 0: _wave()
		return
	var f := foes(); var near := 0
	for u in f: near += int(Vector2(u.global_position.x - altar.x, u.global_position.z - altar.z).length() < 6.5)
	if near > 0:
		siege.hp -= dt * minf(near, 8) * .9 * [1.0, .8, .65, .5][Game.nb("wall")]
		if randf() < dt * 2.0: Fx.holy(altar + Vector3(randf_range(-1, 1), 1.4, randf_range(-1, 1)), 10)
		if not siege.has("warned"): siege["warned"] = 1; Game.toast.emit("They are at the altar", "warn"); Sfx.ui("horn", -6)
	siege.look -= dt
	if siege.look <= 0:  # nobody gets left behind a tree
		siege.look = 4.0
		for u in f:
			var was: Vector3 = u.get_meta("was", Vector3.INF); u.set_meta("was", u.global_position)
			if u.target == null and was.distance_to(u.global_position) < .6 and u.global_position.distance_to(altar) > 9:
				if u.route.size() > 2: u.route.pop_front()
				elif u.global_position.distance_to(p) > 24: u.global_position = main.world.ground(altar + (u.global_position - altar).limit_length(9.0))
	if siege.hp <= 0: main.director.voice("sg_lost"); over("The altar is out. It will light again. You are very hard to discourage."); return
	if f.is_empty(): _cleared()
func _wave() -> void:
	siege.wave += 1; siege.erase("warned"); var k: int = siege.wave; var L := Game.level + k / 2 - 1; var pool: String = ["pqgg", "ggaqb", "gabcfgs", "kgacfbgrlo", "kkHtmcbfgrsvxSndlzo"][clampi(Game.level / 6 + k / 5, 0, 4)]; var n := mini(5 + int(k * 1.6), 26); var gates := []
	for t in 200:
		if gates.size() >= 3: break
		var a := randf() * TAU; var q := altar + Vector3(sin(a), 0, cos(a)) * randf_range(56, 66)
		if main.world.region_at(q.x, q.z) == 0 and Vector2(q.x, q.z).length() < 546 and main.world.grad(q.x, q.z).length() < .5 and main.world.h(q.x, q.z) > 1.5 and gates.all(func(z): return z.distance_to(q) > 24) and _open(main.world.at(q.x, q.z), way(q)) and (_far(q, way(q)) < 92 or t > 120): gates.append(q)
	if gates.is_empty(): gates.append(altar + Vector3(0, 0, -58))
	siege.live = []
	for i in n:
		var g: Vector3 = gates[i % gates.size()]; var q := g + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)); var s: Vector2 = main.world.settle(Vector2(q.x, q.z), .6); var u := Field.spawn(Data.LETTER[pool[randi() % pool.length()]], main.world.at(s.x, s.y), Data.HUMAN, maxi(1, L)); u.route = way(g) + [altar + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))]; u.march = u.def.spd * .85; u.awake = true; u.worth = .3; siege.live.append(u)
		if i == 0 and k % 5 == 0: u.make_elite(Data.person(u.kind).name, Data.TRAITS.keys().pick_random()); Game.toast.emit("%s leads them" % u.person.name, "warn")
	Sfx.ui("horn", -2); Game.toast.emit("Wave %d" % k, "quest")
	if k in [5, 10]: main.director.voice("sg_%d" % k)
func _cleared() -> void:
	var k: int = siege.wave; var pay := 30 + 10 * Game.level + 14 * k; Game.souls += pay; Game.gain(int(Data.need(Game.level) * .03)); siege.rest = 13.0; siege.hp = minf(100.0, siege.hp + 8.0); Game.toast.emit("Wave %d broken.   +%d souls" % [k, pay], "soul"); Sfx.ui("bell", -6)
	if k > int(Game.flags.get("siege_best", 0)):
		Game.put("siege_best", k)
		if k % 5 == 0: Game.points += 1; Game.toast.emit("+1 skill point", "soul")
		if k == 10: Game.give("re10")
	for j in jobs(): if j.t == "siege" and k > int(j.h): j.h = k; _check(j)
	Game.changed.emit()
func over(t: String) -> void:
	var gone := foes(); for u in gone: u.route = []; u.flee = 40.0; u.home = u.global_position
	get_tree().create_timer(6.0, false).timeout.connect(func(): for u in gone: if is_instance_valid(u) and not u.dead: u.remove())
	for u in Field.allies(): if u.kind == "shade" and u.life <= 0: u.crumble()
	Game.toast.emit(t, "quest"); if siege.wave > 0: Game.toast.emit("Waves broken: %d.   Best: %d" % [siege.wave - int(siege.rest <= 0), int(Game.flags.get("siege_best", 0))], "")
	siege = {}; Game.save_game()

# ------------------------------------------------------------------ contracts
func jobs() -> Array: return Game.flags.get("jobs", [])
func room() -> int: return 1 + Game.nb("library")
func offers() -> Array:
	if not Game.flags.has("offers") or (Game.flags["offers"] as Array).size() < 3: Game.flags["offers"] = [_offer(0), _offer(1), _offer(2)]
	return Game.flags["offers"]
func many(k: String) -> String: var s: String = (Data.UNITS[k].n as String).to_lower(); s = s.replace("cleric of", "clerics of").replace("sister of", "sisters of"); return s if " of " in s or s == "sawbones" else s + "es" if s.ends_with("ss") else s.trim_suffix("man") + "men" if s.ends_with("man") else s + "s"
func _lands() -> Array: return range(6).filter(func(r): return r == 0 or Game.has(["", "w1", "w2", "w3", "w4", "w6"][r]))
func _offer(i: int) -> Dictionary:
	var L := Game.level; var r: int = _lands().pick_random(); var kinds: Array = ["guard", "archer", "peasant"] + (["hound", "priest", "bearer"] if L >= 8 else []) + (["mage", "knight", "firebrand", "templar"] if L >= 16 else []) + (["halberdier", "vesper", "arbalest", "stoker"] if L >= 21 else []) + (["surgeon", "doctor", "falconer", "flagel"] if L >= 14 else []); var o := {"h": 0, "pay": 70 + 26 * L, "xp": 60 + 30 * L}
	match ["slay", "land", "raise", "hunt", "siege"][(i * 2 + randi() % 2) % 5] if L >= 5 else ["slay", "raise", "land"][i]:
		"slay": var k: String = kinds.pick_random(); var n := randi_range(8, 14) if Data.UNITS[k].cost < 2 else randi_range(4, 7); o.merge({"t": "slay", "k": k, "n": n, "x": "Kill %d %s" % [n, many(k)]})
		"land": var n := randi_range(14, 22); o.merge({"t": "land", "r": r, "n": n, "x": "Put %d people of %s in the ground" % [n, Data.REGIONS[r]]})
		"raise": var k: String = Data.UNITS[kinds.pick_random()]["raise"]; var n := 6 if Data.UNITS[k].cost < 2 else 3; o.merge({"t": "raise", "k": k, "n": n, "x": "Raise %d %s" % [n, many(k)]})
		"siege": var n := maxi(3, mini(int(Game.flags.get("siege_best", 0)) + 1, 12)); o.merge({"t": "siege", "n": n, "x": "Hold the crypt until wave %d breaks" % n, "pay": o.pay * 2})
		_:
			var camps: Array = main.world.info.chests.filter(func(c): return int(c.region) == r); var c: Dictionary = camps.pick_random(); var k: String = ["guard", "archer", "hound", "mage", "knight", "knight"][r]; var nm: String = Data.person("guard" if k == "hound" else k).name
			o.merge({"t": "hunt", "r": r, "n": 1, "k": k, "name": nm, "gift": Data.TRAITS.keys().pick_random(), "at": [c.x + 4.0, c.z + 4.0], "x": "Find %s in %s, and finish it" % [nm, Data.REGIONS[r]], "pay": int(o.pay * 1.6)})
	return o
func accept(i: int) -> void:
	if jobs().size() >= room(): return
	var j: Dictionary = offers()[i]; var a := jobs(); a.append(j); Game.flags["jobs"] = a; Game.flags["offers"][i] = _offer(i); Sfx.ui("quest", -4); Game.quest_changed.emit()
	if not Game.has("jb_first"): Game.put("jb_first"); main.director.voice("jb_first")
func abandon(j: Dictionary) -> void: Game.flags["jobs"] = jobs().filter(func(q): return q != j); Game.quest_changed.emit()
func reroll() -> void: if Game.souls >= 40: Game.souls -= 40; Game.flags.erase("offers"); Game.changed.emit()
func on_died(u: Unit) -> void:
	if u.born != Data.HUMAN or u.def.get("civ", false): return
	for j in jobs().duplicate():
		if j.t == "slay" and u.kind == j.k or j.t == "land" and main.world.region_at(u.global_position.x, u.global_position.z) == int(j.r) or j.t == "hunt" and u.person.get("job", "") == j.name: j.h = int(j.h) + 1; _check(j)
func on_raised(u: Unit) -> void: for j in jobs().duplicate(): if j.t == "raise" and (u.kind == j.k or u.kind == "drowned" and j.k == "zombie"): j.h = int(j.h) + 1; _check(j)
func _check(j: Dictionary) -> void:
	if int(j.h) < int(j.n): Game.quest_changed.emit(); return
	abandon(j); var n := int(Game.flags.get("jobs_done", 0)) + 1; Game.flags["jobs_done"] = n; Game.souls += int(j.pay); Game.gain(int(j.xp)); Game.toast.emit("Contract done:  %s.   +%d souls" % [j.x, int(j.pay)], "quest"); Sfx.ui("quest")
	if n % 5 == 0:
		var pool: Array = Data.ITEMS.keys().filter(func(k): return not k in Game.bag and Data.ITEMS[k].q <= 1 + Game.level / 8 and not k in Data.TOLD and Data.ITEMS[k].get("set", "") != "six")
		if pool.is_empty(): Game.points += 1; Game.toast.emit("Five more names crossed off: +1 skill point", "soul")
		else: Game.give(pool.pick_random())
	Game.changed.emit(); Game.save_game()
func _hunt(j: Dictionary, p: Vector3) -> void:
	var at := Vector2(j.at[0], j.at[1]); var d := at.distance_to(Vector2(p.x, p.z)); var u: Variant = elites.get(j.name)
	if u == null or not is_instance_valid(u) or u.gone and not u.dead:
		if d < 78: var q: Vector2 = main.world.settle(at, .7); var e := Field.spawn(j.k, main.world.at(q.x, q.y), Data.HUMAN, maxi(Game.level, int(main.world.info.regions[int(j.r)].lv[0])), {"name": j.name, "epi": "had a price on their head", "job": j.name}); e.make_elite(j.name, j.gift); elites[j.name] = e
	elif d > 150 and not u.dead: u.remove(); elites.erase(j.name)
func markers() -> Array:
	var o := []
	for j in jobs(): if j.t == "hunt": var u: Variant = elites.get(j.name); o.append({"pos": u.global_position if u != null and is_instance_valid(u) and not u.dead else main.world.at(j.at[0], j.at[1]), "col": Color(1, .35, .3), "s": 6.0})
	var f := foes(); if f.size() <= 5: for u in f: o.append({"pos": u.global_position, "col": Color(1, .7, .3), "s": 5.0})
	return o
