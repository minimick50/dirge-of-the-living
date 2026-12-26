class_name Life extends Node
## Everything that happens whether or not you are on a quest: townsfolk, travellers, champions, letters.

const TOWNS := {"dunmere": [8, ["dun1", "dun2", "dun3"]], "harrow": [11, ["har1", "har2", "har3"]], "mill0": [2, ["mill0"]], "mill1": [2, ["mill1"]], "mill2": [2, ["mill2"]], "vineyard": [5, ["light"]], "plaza": [9, ["plaza"]], "gate": [4, ["gate1"]], "fair": [12, ["fair"]], "weir": [3, ["weir"]], "harbour": [5, ["harbour"]]}
# what they are doing when nobody is chasing them, and what is walking about underneath it: clip, what is in the hand
const CHORES := {"mill": [["mow", "scythe"], ["idle", "basket"], ["dig", "shovel"]], "vineyard": [["idle", "basket"], ["dig", "shovel"], ["idle", "basket"], ["sweep", "broom"]], "harbour": [["sew_up", ""], ["idle", "bucket"], ["sweep", "broom"]], "weir": [["idle", "bucket"], ["sew_up", ""]], "fair": [["fiddle", "fbow"], ["dance", ""], ["dance", ""], ["idle", "mug"], ["cheer", ""], ["idle", "nosegay"]], "": [["sweep", "broom"], ["idle", "basket"], ["dig", "shovel"], ["idle", "bucket"]]}
const STOCK := {"dunmere": [["vl_hen", 2], ["vl_hen2", 1], ["pig", 1]], "harrow": [["sheep", 3], ["cow", 1]], "mill0": [["vl_hen", 3], ["cow", 1]], "mill1": [["sheep", 4]], "mill2": [["pig", 1], ["vl_hen2", 3]], "vineyard": [["vl_hen", 2], ["cat", 1]], "harbour": [["cat", 2]], "plaza": [["cat", 1]]}
var main: Node; var herds := {}; var towns := {}; var champs := {}; var ev := {}; var evt := 80.0; var think := 0.0; var met := {}
var ghosts := {}; var tipt := 30.0; var bant := 60.0; var mur := 40.0
func stand_down() -> void:
	## out of sight, out of mind: nobody dies or is paid for while you are underground
	var here := func(a: Array) -> Array: return a.filter(func(u): return is_instance_valid(u) and not u.dead and not u.gone and u.born == Data.HUMAN)
	for t in towns:
		var s: Dictionary = towns[t]; if not s.out: continue
		var L: Array = here.call(s.live); s.n = L.size(); s.live = []; s.out = false; for u in L: u.remove()
	for u in here.call(champs.values()) + here.call(ev.get("live", [])): u.remove()
	champs.clear(); if not ev.is_empty(): _end()
func reset() -> void: herds.clear(); ghosts.clear(); towns.clear(); champs.clear(); ev = {}; evt = 80.0; met.clear()

func update(dt: float) -> void:
	think -= dt; var pp: Vector3 = main.player.global_position; var quick: bool = main.player.speed_now > 5.5
	for t in herds: for b in herds[t]: if is_instance_valid(b) and b.global_position.distance_squared_to(pp) < 3600.0: b.tick(dt, pp, quick)
	if main.necro.siege.is_empty(): evt -= dt
	if not ev.is_empty(): _event_tick(dt)
	elif evt <= 0: evt = 25.0; if main.fight_hold <= 0 and main.boss_live == "" and Game.step >= 2: _event_new()
	if think > 0: return
	think = .6; var p: Vector3 = main.player.global_position; _ghosts(p)
	tipt -= .6
	if tipt <= 0: tipt = 20.0; _tips()
	bant -= .6; mur -= .6
	if bant <= 0: bant = 12.0; _banter()
	if mur <= 0: mur = randf_range(28, 60); _murmur()
	for t in TOWNS: _town(t, p)
	for c in Data.CHAMPIONS: _champ(c, p)

# ------------------------------------------------------------------ townsfolk
func _town(t: String, p: Vector3) -> void:
	var c: Vector3 = main.where(t); var d := Vector2(c.x - p.x, c.z - p.z).length(); var s: Dictionary = towns.get(t, {"out": false, "live": [], "n": TOWNS[t][0]}); towns[t] = s
	if not s.out and d < 88 and s.n > 0:
		if (TOWNS[t][1] as Array).all(func(k): return Game.has("camp_" + k)): return
		if t in ["plaza"] and not Game.has("gate"): return
		s.out = true; var lv: int = main.world.info.regions[main.world.region_at(c.x, c.z)].lv[0]
		for i in s.n:
			var a := randf() * TAU; var q := c + Vector3(sin(a), 0, cos(a)) * randf_range(6, 26); if i % 3 == 1: q = s.live[-1].global_position + Vector3(randf_range(.8, 1.1), 0, .5)
			var k: Vector2 = main.world.settle(Vector2(q.x, q.z), .6); var u := Field.spawn("civ", main.world.at(k.x, k.y), Data.HUMAN, lv); u.rotation.y = randf() * TAU; s.live.append(u); var st: Dictionary = main.village.seat(t, i)
			if st.is_empty(): _chore(t, i, s.live)
			else: u.global_position = st.p; u.rotation.y = st.yaw; u.job = st; if st.R != "": u.puppet.hold(st.R, "R")
		_graze(t, c)
	elif s.out:
		s.live = s.live.filter(func(u): return is_instance_valid(u) and not u.dead and not u.gone and u.born == Data.HUMAN)
		if d > 150:
			for u in s.live: u.remove()
			for v in Census.STOOD: if Census.PLACE[v].at == t and main.village.was.has(v) and main.village.was[v].over != main.village.fell(v): main.village.market(v)
			s.n = s.live.size(); s.live = []; s.out = false; for b in herds.get(t, []): if is_instance_valid(b): b.queue_free()
			herds.erase(t)

func _chore(t: String, i: int, L: Array) -> void:
	## every third one has stopped to talk to somebody
	var u: Unit = L[i]; if i % 3 == 1: var o: Unit = L[i - 1]; var v := o.global_position - u.global_position; u.job = {"p": u.global_position, "yaw": atan2(v.x, v.z), "clip": "talk1"}; o.job["yaw"] = atan2(-v.x, -v.z); o.job["clip"] = "talk2"; o.puppet.hold("", "R"); return
	var C: Array = CHORES.get(t.rstrip("0123456789"), CHORES[""]); var q: Array = C[i % C.size()]; u.job = {"p": u.global_position, "yaw": u.rotation.y, "clip": q[0]}; if q[1] != "": u.puppet.hold(q[1], "R")
	if q[0] == "fiddle": u.puppet.hold("fiddle", "L")
func _graze(t: String, c: Vector3) -> void:
	if herds.has(t) or not STOCK.has(t): return
	var L := []; herds[t] = L; for q in STOCK[t]: for i in q[1]: var s: Vector2 = main.world.settle(Vector2(c.x + randf_range(-13, 13), c.z + randf_range(-13, 13)), .5); L.append(Beast.add(main, q[0], main.world.at(s.x, s.y), 7.0))
	for b in L: if b.kind == "sheep": b.flock = L.filter(func(x): return x.kind == "sheep")

# ------------------------------------------------------------------ champions
func _champ(id: String, p: Vector3) -> void:
	if Game.has(id): return
	var c: Array = Data.CHAMPIONS[id]; if int(c[3]) == 0 and Game.step < 2: return
	var at: Vector3 = main.where(c[5]) + c[6]; var d := Vector2(at.x - p.x, at.z - p.z).length(); var u: Variant = champs.get(id)
	if u == null or not is_instance_valid(u):
		if d < 78: var k: Vector2 = main.world.settle(Vector2(at.x, at.z), .7); var n := Field.spawn(c[2], main.world.at(k.x, k.y), Data.HUMAN, int(c[4]), {"name": c[0], "epi": "was " + c[1]}); n.make_champion(id); champs[id] = n
		return
	if u.dead: return
	if d > 140: u.remove(); champs.erase(id); return
	if d < 34 and not met.has(id): met[id] = 1; main.hud.banner(c[0], c[1], "%s champion   -   %s" % [Data.TRAITS[c[7]][0], Data.TRAITS[c[7]][1]], 3.6); main.director.voice(id); Sfx.ui("horn", -9)
func champion_fell(id: String) -> void:
	Game.put(id); var n := 0
	for k in Data.CHAMPIONS: n += int(Game.has(k))
	Game.toast.emit("Champion slain:  %s   (%d of 12)" % [Data.CHAMPIONS[id][0], n], "quest"); Sfx.ui("quest"); Game.souls += 60 + 25 * int(Data.CHAMPIONS[id][4]); Game.changed.emit()
	if n == 12: Game.give("re8"); Game.points += 2
	main.hud.hint("A champion's corpse makes a servant far stronger than any other. Do not leave it to the crows.", 8)

# ------------------------------------------------------------------ travellers and raids
func _road_near(p: Vector3, lo: float, hi: float) -> Array:
	var r: int = main.world.region_at(p.x, p.z); var opts := []
	for rd in main.world.info.roads: for i in rd.size(): var q := Vector2(rd[i][0], rd[i][1]); var d := q.distance_to(Vector2(p.x, p.z)); if d > lo and d < hi and main.world.region_at(q.x, q.y) == r and absf(main.world.h(q.x, q.y)) < 200: opts.append([rd, i])
	return opts.pick_random() if not opts.is_empty() else []
var was := ""
func _event_new(force := "") -> void:
	var p: Vector3 = main.player.global_position; var r: int = main.world.region_at(p.x, p.z); var info: Dictionary = main.world.info.regions[r]; var lv := clampi(Game.level, int(info.lv[0]), int(info.lv[1]) + 3); var fallen: bool = main.world.corrupt(p.x, p.z) > .5; var pick := ["raid", "relight", "relight", "star", "pedlar", "digging"] if fallen else ["procession", "wagon", "raid", "refugees" if Game.has("fallen0") else "procession", "star", "pedlar", "digging", "bout", "deserter"]; if lv >= 4: pick.append("deadcart")
	pick.erase(was); var k: String = pick.pick_random() if force == "" else force; was = k
	var s := _road_near(p, 42, 85)
	if k == "relight":
		var best := {}; var bd := 170.0
		for q in main.world.info.shrines:
			if not Game.has(q.id) or int(q.region) != r: continue
			var d := Vector2(q.x - p.x, q.z - p.z).length()
			if d < bd and d > 30: bd = d; best = q
		if best.is_empty(): k = "raid"
		else:
			var at: Vector3 = main.world.at(best.x, best.z); ev = {"k": k, "live": [], "at": at, "t": 0.0, "id": best.id, "light": 0.0}; var a := randf() * TAU
			for l in "cckg" if r < 2 else "cckk": _add(l, at + Vector3(sin(a), 0, cos(a)) * 26 + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)), lv, [at])
			_say("The living have come to relight a shrine.", "Stop them before the ritual is done"); return
	if s.is_empty(): return
	var rd: Array = s[0]; var i: int = s[1]; var at := main.world.at(rd[i][0], rd[i][1]) as Vector3; var path := []; var dir := 1 if i < rd.size() / 2 else -1; var j := i
	while j >= 0 and j < rd.size() and path.size() < 60: path.append(main.world.at(rd[j][0], rd[j][1])); j += dir
	if k in ["star", "pedlar", "digging", "bout", "deserter"]: _meeting(k, at, lv); return
	match k:
		"deadcart":
			ev = {"k": k, "live": [], "at": at, "t": 0.0}; for n in 4: _add("uood"[n] if n != 3 or lv >= 8 else "o", at + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)), lv, path, [0.0, 1.0, 1.6, 4.0][n])
			var c := Mats.prop("tc_cart"); c.add_to_group("state"); main.add_child(c); c.global_position = at; ev["cart"] = c; ev["bell"] = 0.0; ev["thing"] = main.thing(at, 4.2, "Tip out the cart", _tip_cart, func(): return ev.get("k", "") == "deadcart" and _alive() == 0, Color(.7, .95, .3))
			_say("There is a cart on the road, with a bell on it.", "They are taking them away to be burned. They have got four on already")
		"procession":
			ev = {"k": k, "live": [], "at": at, "t": 0.0}; for n in 7: _add("c" if n == 0 else "V", at + Vector3(randf_range(-1, 1), 0, 0), lv, path, n * 1.7)
			_say("A funeral walks the road.", "They are carrying someone. You could introduce yourself.")
		"refugees":
			ev = {"k": k, "live": [], "at": at, "t": 0.0}; for n in 9: _add("g" if n in [0, 8] else "V", at + Vector3(randf_range(-1.4, 1.4), 0, randf_range(-1.4, 1.4)), lv, path, n * 1.1)
			for u in ev.live: u.errand = u.def.get("civ", false); u.march = 1.7
			_say("People on the road, with everything they own.", "Let them go by, or do not. Nobody will ever know which.")
		"wagon":
			ev = {"k": k, "live": [], "at": at, "t": 0.0}; for n in 4: _add(["g", "g", "a", "p"][n], at + Vector3(sin(n * 1.6), 0, cos(n * 1.6)) * 4, lv, [])
			var c := Mats.prop("cart"); c.add_to_group("state"); main.add_child(c); c.global_position = at; c.rotation.y = randf() * TAU; ev["cart"] = c; var th: Dictionary = main.thing(at, 3.4, "Search the wagon", func(): _loot(at, lv), func(): return ev.get("k", "") == "wagon" and _alive() == 0, Color(1, .85, .5)); ev["thing"] = th
			_say("A broken wagon, and men guarding it.", "Whatever is inside, they think it is worth dying for")
		_:
			var a := randf() * TAU; var q := p + Vector3(sin(a), 0, cos(a)) * 52.0; if main.world.region_at(q.x, q.z) != r or main.world.grad(q.x, q.z).length() > .6 or main.world.h(q.x, q.z) < 1: return
			ev = {"k": "raid", "live": [], "at": q, "t": 0.0}
			for l in ["gghh", "ggah", "hhas", "mkkh", "rrkc", "rrgs"][r]:
				var u := _add(l, q + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)), lv, []); u.home = p; u.awake = true
			_say("They are hunting you.", ""); Sfx.ui("horn", -3)
func _put(n: String, p: Vector3, y: float, k := 1.0) -> MeshInstance3D: var m := Mats.prop(n); m.add_to_group("state"); main.add_child(m); m.global_transform = Transform3D(Basis(Vector3.UP, y).scaled(Vector3.ONE * k), main.world.ground(p)); ev.bits.append(m); return m
func _stand(k: String, p: Vector3, face: Vector3, an: String, w := "") -> Puppet: var a := Puppet.new(); a.add_to_group("state"); main.add_child(a); a.setup(Data.body(k), w); a.be(randf_range(.01, 1.0)); a.global_position = main.world.ground(p); a.rotation.y = atan2(face.x - p.x, face.z - p.z); a.play(an, randf_range(.9, 1.1), 0); ev.bits.append(a); return a
func _ask(p: Vector3, t: Variant, call_: Callable, c := Color(1, .85, .5)) -> void: ev.asks.append(main.thing(p, 3.2, t, call_, func(): return not ev.is_empty() and not ev.get("done", false), c))
func _meeting(k: String, at: Vector3, lv: int) -> void:
	## the other things that happen on roads
	ev = {"k": k, "live": [], "at": at, "t": 0.0, "bits": [], "asks": []}; var a := randf() * TAU; var side := Vector3(sin(a), 0, cos(a)); var W: World = main.world; var s2: Vector2 = W.settle(Vector2(at.x + side.x * 5.0, at.z + side.z * 5.0), 1.6); var off := W.at(s2.x, s2.y)
	match k:
		"star":
			ev.at = off; Fx.pillar(off, Color(.7, .85, 1.0), 60.0, 1.6, 2.4); Sfx.at("thunder", off, 2, 1.5); get_tree().create_timer(.35, false).timeout.connect(func(): Fx.explode(off, 3.0); Fx.dust(off, 4.0, 40); Fx.shake(.4)); var b := _put("boulder", off - Vector3(0, .0, 0), a, 1.3); b.global_position.y -= .25
			var l := OmniLight3D.new(); l.light_color = Color(.6, .8, 1); l.light_energy = 5; l.omni_range = 11; b.add_child(l); l.position.y = 1.2; var e := Fx.emitter({"n": 30, "loop": true, "pic": "wisp", "col": Color(.6, .8, 1, .7), "speed": .8, "size": .5, "grav": .7, "life": 1.6, "r": .8}); b.add_child(e); e.emitting = true
			_ask(off, "Take what fell", func(): ev["done"] = true; main.deep.loot(off, true); var n := 60 + 24 * lv; Game.souls += n; Game.gain(20 + 8 * lv); Game.toast.emit("It is still warm.   +%d souls" % n, "soul"); Game.changed.emit(); _end(), Color(.6, .8, 1)); _say("Something has come down out of the sky.", "Not far off. It would be a shame if somebody good found it.")
		"pedlar":
			ev.at = off; _put("cart", off + side.rotated(Vector3.UP, 1.5) * 1.9, a + 1.2); for i in 3: _put(["crate", "barrel", "crate"][i], off + side.rotated(Vector3.UP, 2.2 + i * .5) * 2.6, a + i, .8)
			ev["man"] = _stand("peasant3", off, at, "idle", "lantern"); ev["stock"] = _stock(lv); _ask(off, "See what he has got", func(): _trade()); _say("There is a pedlar on the road.", "He has not run away. That is unusual.")
		"digging":
			ev.at = off; var r := side.rotated(Vector3.UP, PI / 2)
			for i in 4: _put("grave%d" % (i % 4), off + r * (i - 1.5) * 2.1, a)
			for i in 2: var u := _add("s", off + r * (i * 4.2 - 2.1) + side * 1.6, lv, []); u.lag = 1e9
			for i in 3: var u := Field.spawn("guard", off + r * (i - 1.0) * 2.1 - side * 1.5, Data.HUMAN, lv); u.worth = 0.0; u.take(1e9, null, {"nb": true})
			_say("They have started digging the graves early.", "Three of them are spoken for already. You could speak for them first.")
		"bout":
			ev.at = off
			for i in 4: var u := _add("kkgg"[i], off + side.rotated(Vector3.UP, PI / 2) * [1.1, -1.1, 3.4, -3.4][i] + side * [0, 0, 1.6, 1.2][i], lv, []); u.lag = 1e9; var to: Vector3 = off - u.global_position; u.rotation.y = atan2(to.x, to.z)
			var you: Unit = ev.live[0]; you.puppet.hold("staff_bone", "R"); you.puppet.param("dye", Color(.16, .15, .2)); _say("Two of them are practising on you.", "One of them is being you. He is not very good.")
		"deserter":
			ev.at = off; ev["man"] = _stand("guard", off, at, "knees_idle"); _ask(off + side.rotated(Vector3.UP, PI / 2) * 1.1, "Let him go", func(): _off(true)); _ask(off - side.rotated(Vector3.UP, PI / 2) * 1.1, "Take him", func(): _off(false), Color(.4, 1, .7)); _say("Somebody is waiting for you by the road.", "On his knees, with his hands where you can see them.")
func _stock(lv: int) -> Array:
	var P: Array = Data.ITEMS.keys().filter(func(q): return not q in Game.bag and not q in Data.TOLD and Data.ITEMS[q].q <= 1 + lv / 8 and Data.ITEMS[q].q >= mini(lv / 12, 2)); P.shuffle(); return P.slice(0, 2)
func _price(q: String) -> int: return 220 + 260 * int(Data.ITEMS[q].q) * int(Data.ITEMS[q].q)
func _trade() -> void:
	var O := []; for q in ev.stock: O.append("%s   (%d souls)" % [Data.ITEMS[q].n, _price(q)])
	O.append("Six bodies, no questions   (%d souls)" % (90 + 14 * Game.level)); O.append("Nothing today"); main.director.voice("pd1" if not Game.has("pedlar") else "pd3"); Game.put("pedlar"); ev.t = 0.0; get_tree().paused = true; var c: int = await main.menu.choose("The pedlar has a tray round his neck", O); get_tree().paused = false; if ev.is_empty() or c == O.size() - 1: return
	var cost: int = _price(ev.stock[c]) if c < ev.stock.size() else 90 + 14 * Game.level
	if Game.souls < cost: Game.toast.emit("He looks at what you have, and shakes his head", "warn"); return
	Game.souls -= cost; Sfx.ui("chest", -4); main.director.voice("pd2")
	if c < ev.stock.size(): Game.give(ev.stock[c]); ev.stock.remove_at(c)
	else: for i in 6: var u := Field.spawn(["guard", "archer", "peasant", "guard", "peasant2", "archer"][i], ev.at + Vector3(sin(i * 1.05), 0, cos(i * 1.05)) * 3.4, Data.HUMAN, clampi(Game.level, 1, 25)); u.worth = 0.0; u.take(1e9, null, {"nb": true})
	Game.changed.emit()
func _off(free: bool) -> void:
	ev["done"] = true; var a: Puppet = ev.man; var p := a.global_position
	if free:
		main.director.voice("ds2"); var n := int(Game.flags.get("deserters", 0)) + 1; Game.flags["deserters"] = n; Game.gain(25 + 10 * Game.level); a.play("idle", 1.0, .5); var d: Vector3 = p - main.player.global_position; d.y = 0; var e := p + d.normalized() * 34.0; a.rotation.y = atan2(d.x, d.z); var tw := a.create_tween(); tw.tween_interval(1.4); tw.tween_callback(func(): a.play("run", .9, .3)); tw.tween_method(func(k: float): a.global_position = main.world.ground(p.lerp(e, k)), 0.0, 1.0, 8.0); await get_tree().create_timer(9.6, false).timeout; if n == 3: Game.points += 1; Game.toast.emit("Word gets about that you can be asked.   +1 skill point", "soul")
	else:
		Sfx.at("raise", p, -2); Fx.rise(p); if Game.used() < Game.command(): var e := {"kind": "revenant" if Game.level >= 16 else "skeleton", "src": "guard", "name": Data.person("guard").name, "epi": "only signed for the boots", "lv": 0, "kills": 5, "id": Game.next_id}; Game.next_id += 1; Game.roster.append(e); Field.conscript(e, p)
		else: Game.souls += 60 + 10 * Game.level; Game.toast.emit("+%d souls" % (60 + 10 * Game.level), "soul")
		a.visible = false
	Game.changed.emit(); if ev.get("k", "") == "deserter": _end()
func _add(l: String, at: Vector3, lv: int, path: Array, lag := 0.0) -> Unit:
	var u := Field.spawn("civ" if l == "V" else Data.LETTER[l], at, Data.HUMAN, lv); u.route = path.duplicate(); u.lag = lag; ev.live.append(u); return u
func _say(a: String, b: String) -> void: Game.toast.emit(a, "quest"); if b != "": Game.toast.emit(b, "")
func _alive() -> int:
	var n := 0
	for u in ev.get("live", []): n += int(is_instance_valid(u) and not u.dead and not u.gone and u.born == Data.HUMAN)
	return n
func _loot(at: Vector3, lv: int) -> void: Sfx.at("chest", at); Fx.soul(at + Vector3.UP, 30); var n := 70 + 30 * lv; Game.souls += n; Game.toast.emit("+%d souls" % n, "soul"); Game.gain(30 + 12 * lv); Game.changed.emit(); _end()
func _tip_cart() -> void:
	## none of them had anywhere to be
	var c: Node3D = ev["cart"]; var p := c.global_position; Sfx.at("crate", p, 2); Fx.dust(p, 2.4, 26); main.director.voice("dc2" if Game.has("dc_met") else "dc1"); Game.put("dc_met"); Game.flags["tc_carried"] = int(Game.flags.get("tc_carried", 0)) + 4
	for i in 4: var a := i * 1.57 + .4; var q: Vector2 = main.world.settle(Vector2(p.x + sin(a) * 2.6, p.z + cos(a) * 2.6), .5); var u := Field.spawn(["peasant", "woman", "peasant2", "guard"][i], main.world.at(q.x, q.y), Data.HUMAN, maxi(1, Game.level - 2)); u.worth = 0.0; u.die(null)
	Game.souls += 30 + 8 * Game.level; Game.gain(20 + 8 * Game.level); if randf() < .3 and not "ch36" in Game.bag: Game.give("ch36")
	_end()
func _haul(dt: float) -> void:
	## the cart goes where the man goes
	var c: Node3D = ev["cart"]; var m: Variant = ev.live[0]; if not is_instance_valid(c) or not is_instance_valid(m) or m.dead or m.awake: return
	var f := Vector3(sin(m.rotation.y), 0, cos(m.rotation.y)); var to: Vector3 = main.world.ground(m.global_position - f * 3.3); var d := to - c.global_position; if d.length() > .05: c.global_position = main.world.ground(c.global_position.lerp(to, 1.0 - exp(-dt * 3.0)))
	var w: Vector3 = m.global_position - c.global_position; if w.length() > .5: c.rotation.y = lerp_angle(c.rotation.y, atan2(w.x, w.z), 1.0 - exp(-dt * 4.0))
	ev["thing"].pos = c.global_position; ev.bell -= dt; if ev.bell <= 0: ev.bell = 6.0; Sfx.at("bell", c.global_position, -6, 1.4)
	if not ev.has("met") and c.global_position.distance_to(main.player.global_position) < 34.0: ev["met"] = 1; main.director.voice("dc0")
func _event_tick(dt: float) -> void:
	if ev.k == "deadcart": _haul(dt)
	ev.t += dt; var n := _alive(); var p: Vector3 = main.player.global_position; var c: Vector3 = ev.at
	for u in ev.live: if is_instance_valid(u) and not u.dead: c = u.global_position; break
	ev.at = c if not ev.k in ["wagon", "deadcart", "relight", "star", "pedlar", "digging", "deserter"] else ev.at
	if ev.k == "bout" and n > 2:
		var A: Unit = ev.live[0]; var B: Unit = ev.live[1]
		if is_instance_valid(A) and is_instance_valid(B) and not A.awake and not B.awake and int(ev.t / 1.5) != int((ev.t - dt) / 1.5): var w := int(ev.t / 1.5) % 2; [A, B][w].puppet.play(["slash1", "slash2", "heavy"].pick_random(), .9, .12, true); [A, B][w].busy = .9; Sfx.at("block", A.global_position, -8); if p.distance_to(A.global_position) < 26 and not Game.has("bo_heard"): Game.put("bo_heard"); main.director.voice("bo1")
	if ev.k == "deserter" and not ev.has("asked") and p.distance_to(ev.at) < 12.0: ev["asked"] = 1; main.director.voice("ds1")
	if ev.k in ["star", "pedlar", "deserter"]:
		if ev.has("man") and not ev.get("done", false): var a: Puppet = ev.man; var d: Vector3 = p - a.global_position; if d.length() < 14: a.rotation.y = lerp_angle(a.rotation.y, atan2(d.x, d.z), 1.0 - exp(-dt * 3.0))
		if ev.t > 260 or p.distance_to(ev.at) > 190: _end()
		return
	if ev.k == "relight" and n > 0:
		var near := 0; for u in ev.live: near += int(is_instance_valid(u) and not u.dead and u.global_position.distance_to(ev.at) < 7 and not u.ok(u.target))
		if near > 0: ev.light += dt
		if ev.light > 24: Game.flags.erase(ev.id); Game.quest_changed.emit(); Fx.pillar(ev.at, Fx.HOLY, 26, 2, 2); Sfx.at("holy", ev.at, 6); Game.toast.emit("The shrine burns again. Someone will have to put it out.", "warn"); _end(); return
	if ev.k == "refugees" and n > 0:
		for u in ev.live: if is_instance_valid(u) and u.errand and (u.hp < u.mhp or ev.live.any(func(q): return is_instance_valid(q) and q.dead)): u.errand = false
		if ev.t > 45.0 and p.distance_to(ev.at) > 60.0 and ev.live.all(func(u): return is_instance_valid(u) and not u.dead and u.hp >= u.mhp): _spared(); return
	if ev.k == "deadcart" and is_instance_valid(ev["cart"]): ev.at = ev["cart"].global_position
	if n == 0 and not ev.k in ["wagon", "deadcart"]: Game.gain(25 + 9 * Game.level); Game.souls += 25 + 8 * Game.level; Game.toast.emit({"procession": "Everyone at the funeral stays for it.", "relight": "The shrine stays dark.", "raid": "The hunters are yours now.", "refugees": "They had packed for the wrong journey.", "digging": "They had dug one too few.", "bout": "You show them how it is done."}.get(ev.k, ""), "soul"); Game.changed.emit(); _end(); return
	if ev.t > 240 or p.distance_to(ev.at) > 190:
		for u in ev.live: if is_instance_valid(u) and not u.dead and u.born == Data.HUMAN: u.remove()
		_end()
func _spared() -> void:
	## you let them walk past
	var n := int(Game.flags.get("spared", 0)) + 1; Game.flags["spared"] = n; Game.gain(20 + 8 * Game.level); Game.toast.emit("They got by. One of them waved, by mistake.", "quest"); if n == 1: main.director.voice("nt4")
	if n == 3: Game.give("ch15")
	for u in ev.live: if is_instance_valid(u) and not u.dead: u.remove()
	_end(); Game.changed.emit()
func _end() -> void:
	if ev.has("thing"): main.things.erase(ev["thing"])
	if ev.has("cart") and is_instance_valid(ev["cart"]): var c := [ev["cart"]]; get_tree().create_timer(60.0, false).timeout.connect(func(): if is_instance_valid(c[0]): c[0].queue_free())
	for t in ev.get("asks", []): main.things.erase(t)
	var L: Array = ev.get("bits", []); if not L.is_empty(): get_tree().create_timer(25.0, false).timeout.connect(func(): for m in L: if is_instance_valid(m): m.queue_free())
	ev = {}; evt = randf_range(60, 120)
func markers() -> Array:
	var o := []; var p: Vector3 = main.player.global_position
	if not ev.is_empty(): o.append({"pos": ev.at, "col": Color(1, .45, .35), "s": 6.0})
	for id in champs: var u: Variant = champs[id]; if is_instance_valid(u) and not u.dead and u.global_position.distance_to(p) < 78: o.append({"pos": u.global_position, "col": Data.TRAITS[Data.CHAMPIONS[id][7]][2], "s": 7.0})
	o.append_array(main.necro.markers()); return o

# ------------------------------------------------------------------ the restless
func place_ghosts() -> void:
	for i in Data.RESTLESS.size():
		if Game.has("rest%d" % i): continue
		var q: Array = Data.RESTLESS[i]; var at: Vector3 = main.where(q[4]) + q[5]; var k: Vector2 = main.world.settle(Vector2(at.x, at.z), .9); var p: Vector3 = main.world.at(k.x, k.y); var g := Puppet.new(); g.add_to_group("state"); main.add_child(g); g.setup(q[1]); g.global_position = p; g.rotation.y = i * 1.1; g.play(q[2], .6); Director.spectral(g); ghosts[i] = g; g.visible = false
		main.thing(p, 3.4, "Speak with the restless dead", func(): main.director.restless(i, p), func(): return Game.step > 0 and not Game.has("rest%d" % i), Color(.75, .92, 1))
func settle(i: int, c: int, p: Vector3) -> void:
	## what your answer was worth
	if ghosts.has(i) and is_instance_valid(ghosts[i]): ghosts[i].queue_free()
	ghosts.erase(i); var q: Array = Data.RESTLESS[i]; Game.gain(60 + 25 * Game.level); var free := 0; var kept := 0
	for n in 6: free += int(int(Game.flags.get("rest%d" % n, 0)) == 1); kept += int(int(Game.flags.get("rest%d" % n, 0)) == 2)
	if c == 0:
		Game.points += 1; Game.toast.emit("%s is at rest.   +1 skill point" % q[0], "soul"); if free == 1: main.director.voice("rlm0")
		if free == 6: Game.give("re9"); main.director.voice("rlm2")
	else:
		var e := {"kind": q[3], "src": q[1], "name": q[0], "epi": Data.RESTLESS_EPI[i], "lv": 0, "kills": 8, "id": Game.next_id, "bound": i}; Game.next_id += 1; Game.roster.append(e); Field.conscript(e, p); Game.raised += 1; Game.toast.emit("%s is bound to you, and costs no command" % q[0], "soul"); if kept == 1: main.director.voice("rlm1")
	Game.changed.emit(); Game.save_game()
func _ghosts(p: Vector3) -> void:
	for i in ghosts:
		if not is_instance_valid(ghosts[i]): continue
		var g: Puppet = ghosts[i]; var d: float = g.global_position.distance_to(p); g.visible = d < 90 and Game.step > 0
		if d < 34 and Game.step > 1: tip("rest", "Something pale is standing nearby. There is one in every land, and each of them is waiting for an answer.")
		if d < 12: var v: Vector3 = p - g.global_position; g.rotation.y = lerp_angle(g.rotation.y, atan2(v.x, v.z), .5)
func tip(k: String, t: String) -> void:
	## said once, ever
	if Game.has("tip_" + k) or main.director.on: return
	Game.flags["tip_" + k] = true; main.hud.hint(t, 10)
const PLACE := {"lt_hale2": 4, "lt_bram2": 2, "lt_ysolde2": 3}  # lines that only make sense in one land
func _banter() -> void:
	## the ones who were heroes still talk, sometimes
	if main.fight_hold > 0 or main.boss_live != "" or main.director.on or Sfx.speaking() or Game.step < 3: return
	var p: Vector3 = main.player.global_position; var r: int = main.world.region_at(p.x, p.z); var opts := []
	for l in Game.lt_on:
		if not Field.allies().any(func(u): return u.kind == l and u.global_position.distance_to(p) < 16): continue
		for i in 3: var k := "lt_%s%d" % [(l as String).trim_prefix("d_"), i]; if not Game.has("bt_" + k) and int(PLACE.get(k, r)) == r and not (k == "lt_bram2" and Game.has("ch5")): opts.append(k)
	if opts.is_empty(): return
	var k: String = opts.pick_random(); Game.flags["bt_" + k] = true; main.director.voice(k); bant = randf_range(130, 240)
func _murmur() -> void:
	## and the ones who were nobody remember a little of it
	if main.fight_hold > 0 or main.director.on: return
	var p: Vector3 = main.player.global_position; var near: Array = Field.allies().filter(func(u): return u.entry.has("id") and not u.def.get("lt", false) and not u.puppet.is_hound and u.global_position.distance_to(p) < 11)
	if near.is_empty(): return
	var u: Unit = near.pick_random(); var first: String = (u.entry.name as String).split(" ")[0]
	main.hud.shout(u, ["...cold...", "...is it morning...", "...my name was %s..." % first, "...%s. I was %s..." % [first, first], "...home. Which way is home...", "...so quiet now...", "...where is everyone...", "...I left something on the fire...", "...tell her I...", "...are we there...", "...it doesn't hurt...", "...%s..." % u.entry.get("epi", "nobody").replace("was ", "I was ")].pick_random())
	if randf() < .4: Sfx.at("whisper", u.global_position, -16, randf_range(.8, 1.1))
func _tips() -> void:
	if Game.step < 3 or main.fight_hold > 0: return
	if Game.roster.size() >= 7 and not Game.has("tip_recall"): tip("recall", "Lost sight of your dead? Press T and every one of them claws up out of the ground beside you.")
	elif Game.roster.any(func(e): return int(e.get("kills", 0)) >= Data.TIER_AT[0]) and not Game.has("tip_rank"): tip("rank", "Servants who kill become something worse. Watch their ranks in the Grimoire (Tab, Horde), or spend souls there to exalt them.")
	elif Field.ranks().slice(1).filter(func(n): return n > 0).size() == 3 and not Game.has("tip_rank2"): tip("rank2", "You have fighters, archers and runners now. Press C to choose who hears your next order, and send them different ways.")
	elif Game.souls >= 250 and not Game.has("tip_works"): tip("works", "You could build something with all these souls. Kneel at the altar in the Paupers' Field and raise the necropolis.")
	elif Game.souls >= 300 and not Game.has("tip_altar"): tip("altar", "You carry a great many souls. The altar in the Paupers' Field will take them, and make your whole horde stronger for ever.")

# ------------------------------------------------------------------ letters
func place_letters() -> void:
	for i in Data.LORE.size():
		var l: Array = Data.LORE[i]; var k: Vector2 = main.world.settle(Vector2(main.where(l[2]).x + l[3].x, main.where(l[2]).z + l[3].z), .8); var p: Vector3 = main.world.at(k.x, k.y); var m := Mats.prop("note"); m.add_to_group("state"); main.add_child(m); m.global_position = p; m.rotation.y = i * 1.3
		main.thing(p, 2.4, "Read:  " + l[0], func(): read(i), func(): return not Game.has("lore%d" % i), Color(.9, .85, .7))
func place_sights() -> void:
	## little scenes with something to say, and signposts that say where you are going
	for i in main.world.info.sights.size():
		var s: Dictionary = main.world.info.sights[i]; main.thing(main.world.at(s.x, s.z), 3.4, "Look closer", func(): look(i), func(): return not Game.has("see%d" % i))
	for s in main.world.info.signs:
		for side in 2:
			var l := Label3D.new(); l.text = s.n; l.font = UI.font("Cinzel", 700); l.font_size = 40; l.pixel_size = minf(.0042, 1.0 / (l.text.length() * 26.0)); l.modulate = Color(.72, .64, .46); l.outline_size = 8; l.outline_modulate = Color(.05, .035, .02); l.double_sided = false; l.shaded = false; l.visibility_range_end = 38.0; l.add_to_group("state"); main.add_child(l)
			var b := Basis(Vector3.UP, s.yaw); var board := b * Basis(Vector3.UP, deg_to_rad(8)) * Basis(Vector3.BACK, deg_to_rad(-3)); l.global_transform = Transform3D(board * Basis(Vector3.UP, PI * side), main.world.at(s.x, s.z) + b * Vector3(.4725, 2.205, .063) + board.z * (.056 if side == 0 else -.056))
func look(i: int) -> void:
	var s: Dictionary = main.world.info.sights[i]; var t: Array = Data.SIGHTS[s.k]; Game.put("see%d" % i); var lv: int = main.world.info.regions[main.world.region_at(s.x, s.z)].lv[0]; Game.souls += 8 + 3 * lv; Game.gain(10 + 5 * lv); Sfx.ui("page", -9); main.hud.subtitle("", t[int(s.n) % t.size()], 7.0); Game.changed.emit()
	var n := seen(); if n in [15, 30, main.world.info.sights.size()]: Game.points += 1; Game.toast.emit("%d small things noticed: +1 skill point" % n, "soul")
func seen() -> int:
	var n := 0
	for i in main.world.info.sights.size(): n += int(Game.has("see%d" % i))
	return n
func read(i: int) -> void:
	if not Game.has("lore%d" % i):
		Game.put("lore%d" % i); Game.gain(15 + 6 * Game.level); Game.toast.emit("Letter %d of %d. You can read it again in the journal." % [found(), Data.LORE.size()], "quest")
		if found() == Data.LORE.size(): Game.points += 1; Game.toast.emit("Every letter read: +1 skill point. Nobody is waiting for a reply.", "soul")
	Sfx.ui("paper", -4); main.menu.letter(i)
func found() -> int:
	var n := 0
	for i in Data.LORE.size(): n += int(Game.has("lore%d" % i))
	return n
