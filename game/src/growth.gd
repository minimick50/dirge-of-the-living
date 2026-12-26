class_name Growth extends Node
## How you get worse at being a person and better at everything else: spells that listen, stars, years, and the people who serve you

const CHAIN := 7.5; const STEPS := {10: "Ten names. You are full of it", 25: "Twenty-five names. They feel it too", 50: "Fifty names. Nobody is stopping you", 100: "A hundred names. You have started again from the beginning"}
var main: Node; var chain := 0; var chain_t := 0.0; var given := {}; var birds: Array = []; var lamp: Node3D; var bird_t := 3.0; var door_t := 40.0; var hand_up := true; var trail: Array = []; var think := 0.0; var finished := {}

func place() -> void:
	chain = 0; chain_t = 0.0; birds = []; lamp = null; trail = []; hand_up = true; door_t = 40.0; tally(); draw_sky()
func boon(k: String) -> float: return float(given.get(k, 0.0))
func tally() -> void:
	## everything the stars, the years and the lieutenants add up to
	given = {}; finished = {}; for c in Data.SKY: finished[c] = lit(c) >= (Data.SKY[c][4] as Array).size()
	var add := func(d: Dictionary, n := 1.0) -> void: for k in d: given[k] = float(given.get(k, 0.0)) + float(d[k]) * n
	for s in Game.stars: var q := (s as String).split(":"); if Data.SKY.has(q[0]): var L: Array = Data.SKY[q[0]][6]; add.call(L[int(q[1]) % L.size()])
	for l in Data.BONDS: if bond(l) >= 3: add.call(Data.BONDS[l][1])
	add.call({"life%": .015}, year("blood")); add.call({"dmg": .01}, year("bone")); add.call({"minion": .01}, year("grave")); add.call({"soul%": .02}, year("soul"))
func year(k: String) -> int: return int(Game.years.get(k, 0))

# ------------------------------------------------------------------ spells that listen
func practise(s: String, n := 1) -> void:
	if not Data.PR.has(s) or Game.rank(s) == 0: return
	var was := Game.circle(s); Game.practice[s] = int(Game.practice.get(s, 0)) + n; var now := Game.circle(s); if now == was: return
	Sfx.ui("evolve", -4); Fx.sigil(main.player.global_position, 4.0, .6, 1.0); var nm: String = Data.SKILLS[s].n
	if now == 2: Game.toast.emit("%s has begun to listen to you. Tell it what to be   (Tab)" % nm, "soul")
	else: Game.toast.emit("%s: the third circle. There is nothing left between you" % nm, "soul")
	if not Game.has("gf_met"): Game.put("gf_met"); main.director.voice("gf1"); main.hud.hint("A spell grows by being used. %s has reached its second circle: open the book, click on it, and choose one of its two forms. You can change your mind whenever nobody is trying to kill you." % nm, 12)
	Game.changed.emit()
func shape(s: String, i: int) -> bool:
	## tell it what to be
	if Game.circle(s) < 2 or i == Game.form(s): return false
	if main.player and main.player.combat > 0: Game.toast.emit("Not while somebody is trying to kill you", "warn"); Sfx.ui("deny", -8); return false
	Game.forms[s] = i; Sfx.ui("evolve", -5); Game.changed.emit(); return true

# ------------------------------------------------------------------ the litany: one name after another, without a pause
func bonus() -> float: return minf(.04 * maxi(chain - 1, 0), .6)
func name_(u: Unit) -> void:
	if u.def.get("civ", false) and chain == 0: return
	chain += 1; chain_t = CHAIN; if chain > int(Game.flags.get("lit_best", 0)): Game.flags["lit_best"] = chain
	if not STEPS.has(chain): return
	Game.toast.emit(STEPS[chain], "soul"); Sfx.ui("bell", -6); var p: Player = main.player
	match chain:
		10: p.ess = Game.max_ess()
		25:
			for a in Field.allies(): a.heal(a.mhp * .3)
			p.heal(Game.max_hp() * .2); if not Game.has("lt_met"): Game.put("lt_met"); main.director.voice("lc1")
		50: Field.frenzy = maxf(Field.frenzy, 9.0); Fx.ring(p.global_position, 16, Color(1, .2, .15), .8); Sfx.at("roar", p.global_position)
		100: p.cds.clear(); p.ess = Game.max_ess(); p.hp = Game.max_hp(); chain_t += 6.0
func _amen() -> void:
	if chain >= 8: var n := int(chain * (3 + Game.level * .6)); Game.souls += n; Game.toast.emit("The litany ends at %d names.   +%d souls" % [chain, n], "soul")
	chain = 0

# ------------------------------------------------------------------ knowing them
func over(n: int) -> void:
	## a fight is finished. Everybody who is still standing has learnt something from it
	var p: Vector3 = main.player.global_position; for u in Field.allies(): if u.flat(p) < 70.0: u.lived(n)
func kinship(k: String) -> void:
	## the more of a kind you have raised, the better you know what it is thinking
	if not Data.TIERS.has(k): return
	var n := int(Game.flags.get("rz_" + k, 0)); var i := Data.KIN_AT.find(n); if i < 0: return
	Game.toast.emit("%s, %d of them: they %s" % [Data.UNITS[k].n, n, Data.KIN[i]], "soul"); Sfx.ui("quest", -6); if not Game.has("kn_met"): Game.put("kn_met"); main.director.voice("kn1")
	for u in Field.allies(): if u.kind == k: u.refresh()
func bond(l: String) -> int: var n := int(Game.flags.get("bond_" + l, 0)); return Data.BOND_AT.filter(func(q): return n >= q).size()
func walked(l: String, n := 1) -> void:
	## a lieutenant has killed somebody for you
	if not Data.BONDS.has(l): return
	var was := bond(l); Game.flags["bond_" + l] = int(Game.flags.get("bond_" + l, 0)) + n; var now := bond(l); if now == was: return
	var nm: String = (Data.UNITS[l].n as String).split(",")[0]; Sfx.ui("evolve", -5)
	match now:
		1: Game.toast.emit("%s is stronger for having walked with you" % nm, "soul")
		2: Game.toast.emit("%s will not be told to rest any more" % nm, "soul")
		3: tally(); Game.toast.emit("%s   (%s)" % [Data.BONDS[l][0], Data.BONDS[l][2]], "soul")
	for u in Field.allies(): if u.kind == l: u.refresh()
	Game.changed.emit()

# ------------------------------------------------------------------ what they would like to be
func calls(e: Dictionary) -> Array: return e.get("calls", [])
func owed(e: Dictionary) -> int: return maxi(0, (Data.tier(e) if Data.TIERS.has(e.kind) else (2 if e.has("bound") else 0)) - calls(e).size())
func waiting() -> Array: return Game.roster.filter(func(e): return owed(e) > 0)
func offer(e: Dictionary) -> Array:
	## three to choose from, and always the same three until one of them is chosen
	var L: Array = Data.CALLS.keys().filter(func(k): return not k in calls(e)); var d: Dictionary = Data.UNITS[e.kind]; if d.get("rng", 2.0) > 10.0: L.erase("unmoved"); L.erase("cold")
	if d.has("aura"): L.erase("herald")
	var rn := RandomNumberGenerator.new(); rn.seed = hash("%d %d" % [int(e.id), calls(e).size()]); var o := []
	while o.size() < 3: var i := rn.randi() % L.size(); o.append(L[i]); L.remove_at(i)
	return o
func call_(e: Dictionary, k: String) -> void:
	if owed(e) <= 0 or k in calls(e): return
	e["calls"] = calls(e) + [k]; for u in Field.allies(): if u.entry == e: u.called(); Fx.pillar(u.global_position, Data.CALLS[k][2], 7.0, .8, 1.2); Fx.ring(u.global_position, 3.0, Data.CALLS[k][2], .6)
	Sfx.ui("evolve", -6); if not Game.has("ca_met"): Game.put("ca_met"); main.director.voice("ca2")
	Game.changed.emit()
func ranked(e: Dictionary) -> void:
	if owed(e) <= 0: return
	main.hud.several("calling", e.name, "%s would like to be something   (Tab, Horde)", "%s would each like to be something   (Tab, Horde)", "quest"); if not Game.has("ca_told"): Game.put("ca_told"); main.director.voice("ca1"); main.hud.hint("Servants who rise in rank may be given a calling. Open the book at Horde and choose from the three things %s would be good at. Everybody gets two, in time." % e.name, 11)

# ------------------------------------------------------------------ the black sky
func sources() -> Array:
	## what they put you in the sky for: [what, how many you have, how many there are]
	var six := range(6); var n := func(L: Array) -> int: return L.filter(func(k): return Game.has(k)).size()
	return [["The great ones, fallen", n.call(["boss_hale", "boss_elowen", "boss_bram", "boss_ysolde", "boss_cassian"]), 5], ["Champions", n.call(Data.CHAMPIONS.keys()), 12], ["Barrows", n.call(six.map(func(i): return "six%d" % i)), 6], ["Lands with every sun shrine put out", six.filter(func(r): return range(3).all(func(k): return Game.has("shrine%d_%d" % [r, k]))).size(), 6],
		["Shores of the lake", n.call(Shore.ALL.map(func(k): return "sh_" + k)), 7], ["What was left at each of them", main.shore.seconds(), 7], ["Every third thing out of the lake", main.lake.caught() / 3, 7], ["What the Paupers' Field has become", main.town.rank(), 5], ["Every third thing out of the pot", main.brew.known().size() / 3, 3], ["Villages, seen to the last of them", range(4).filter(func(v): return main.village.ended(v)).size(), 4], ["Tallowcross, as far as you have got", main.tallow.far() - 1 + int(main.tallow.done()), 5], ["Every third face", Game.bag.filter(func(q): return Data.ITEMS[q].s == "mask").size() / 3, 3], ["The restless", n.call(six.map(func(i): return "rest%d" % i)), 6], ["The ones who stayed", six.filter(func(i): return int(Game.flags.get("sy_%d" % i, 0)) > 0).size(), 6], ["Every third cellar", range(18).filter(func(i): return Game.has("cellar%d" % i)).size() / 3, 6], ["Every sixth job for the dead", main.toil.sites.filter(func(q): return Game.has(q.id)).size() / 6, 7],
		["The great matters", n.call(["titan_done", "hart_done", "stacks_done", "field_done", "streets_done", "nave_done"]), 6], ["Every fifth level of the Long Stair", mini(int(Game.flags.get("stair_best", 0)) / 5, 4), 4]]
func earned() -> int:
	var t := int(Game.flags.get("stars_was", 0)); for q in sources(): t += int(q[1])
	return t
func spare() -> int: return maxi(0, earned() - Game.stars.size())
func lit(c: String) -> int: return Game.stars.filter(func(s): return (s as String).begins_with(c + ":")).size()
func whole(c: String) -> bool: return finished.get(c, false)
func wholes() -> int: return Data.SKY.keys().filter(func(c): return whole(c)).size()
func can_light(c: String, i: int) -> bool:
	if spare() <= 0 or "%s:%d" % [c, i] in Game.stars or c == "door" and wholes() < Data.DOOR_NEEDS: return false
	return lit(c) == 0 or (Data.SKY[c][5] as Array).any(func(l): return l[0] == i and "%s:%d" % [c, l[1]] in Game.stars or l[1] == i and "%s:%d" % [c, l[0]] in Game.stars)
func light(c: String, i: int) -> bool:
	if not can_light(c, i): return false
	Game.stars.append("%s:%d" % [c, i]); tally(); Sfx.ui("choir_hit", -10)
	if whole(c): Game.toast.emit("%s.   %s" % [Data.SKY[c][0], Data.SKY[c][2]], "soul"); Sfx.ui("evolve"); main.director.voice("st2" if not Game.has("st_whole") else "st3"); Game.put("st_whole"); draw_sky()
	for u in Field.allies(): u.refresh()
	Game.changed.emit(); return true
func forget() -> void:
	## the sky does not mind
	Game.stars.clear(); tally(); draw_sky(); for u in Field.allies(): u.refresh()
	Game.changed.emit()
func draw_sky() -> void:
	## whatever you have finished can be seen by anybody who looks up
	var W := 2048; var H := 512; var im := Image.create_empty(W, H, false, Image.FORMAT_L8); var ks: Array = Data.SKY.keys()
	for n in ks.size():
		if not whole(ks[n]): continue
		var q: Array = Data.SKY[ks[n]]; var P: Array = q[4].map(func(v): return Vector2((n + .5) / ks.size() * W + v.x * .52, H * (.42 + .1 * (n % 3)) + v.y * .84)); var dot := func(p: Vector2, r: float, a: float) -> void:
			for x in range(int(p.x - r) - 1, int(p.x + r) + 2): for y in range(int(p.y - r) - 1, int(p.y + r) + 2): if x >= 0 and x < W and y >= 0 and y < H: var v := clampf(1.0 - Vector2((x - p.x) * 1.6, y - p.y).length() / r, 0, 1) * a; im.set_pixel(x, y, Color.from_hsv(0, 0, maxf(im.get_pixel(x, y).r, v)))
		for l in q[5]: var a: Vector2 = P[l[0]]; var b: Vector2 = P[l[1]]; var m := int(a.distance_to(b)); for k in m: dot.call(a.lerp(b, float(k) / m), 1.3, .26)
		for p in P: dot.call(p, 4.2, 1.0)
	main.atmos.figures(ImageTexture.create_from_image(im), wholes() > 0)

# ------------------------------------------------------------------ years: past the last level
func spend(k: String) -> bool:
	if Game.yp <= 0: return false
	Game.yp -= 1; Game.years[k] = year(k) + 1; tally(); Sfx.ui("quest", -6); for u in Field.allies(): u.refresh()
	Game.changed.emit(); return true

# ------------------------------------------------------------------ each frame
func update(dt: float) -> void:
	var p: Player = main.player; if chain > 0: chain_t -= dt; if chain_t <= 0: _amen()
	if p.combat <= 0: hand_up = true; door_t = minf(door_t + dt, 22.0)
	_ravens(dt, p); _lantern(dt, p); _worm(dt, p)
	if whole("door") and p.combat > 0 and not p.dead and not main.director.on:
		door_t -= dt
		if door_t <= 0 and Field.nearest(p.global_position, Data.UNDEAD, 26.0) != null: door_t = 40.0; _door(p)
	think -= dt; if think > 0: return
	think = 1.5; if spare() > 0 and not Game.has("st_told") and p.combat <= 0 and not main.director.on: Game.put("st_told"); main.director.voice("st1"); main.hud.hint("People have started seeing you in the sky. Open the book at Sky: every star you earn out in the world can be lit there, and a finished figure does something.", 11)
	if main.battle.st == Battle.NONE and whole("gallows"): for u in Field.foes_of(Data.UNDEAD): if not u.dead and u.hp < u.mhp * .1 and u.hp < u.mhp and not u.def.get("boss", false) and u.kind != "hart": u.take(1e7, p, {"nb": true, "dot": true})
func _bird() -> Node3D:
	var n := Node3D.new(); n.add_to_group("state"); main.add_child(n); n.add_child(Mats.prop("fx_raven")); for s in [1, -1]: var w := Mats.prop("fx_wing"); n.add_child(w); w.position = Vector3(.05 * s, .04, 0); w.scale = Vector3(s, 1, 1); n.set_meta("wr" if s > 0 else "wl", w)
	return n
func _ravens(dt: float, p: Player) -> void:
	if not whole("raven") or main.deep.on and main.deep.kind == "stacks":
		for b in birds: if is_instance_valid(b.n): b.n.queue_free()
		birds = []; return
	while birds.size() < 2: birds.append({"n": _bird(), "a": PI * birds.size(), "go": null, "k": 0.0})
	bird_t -= dt; var now := Time.get_ticks_msec() * .001
	for b in birds:
		if not is_instance_valid(b.n): birds = []; return
		var n: Node3D = b.n; b.a += dt * 1.1; var rest := p.global_position + Vector3(sin(b.a) * 2.4, 3.3 + sin(now * 1.7 + b.a) * .3, cos(b.a) * 2.4); var to := rest
		if b.go != null:
			b.k += dt * 1.6; if not is_instance_valid(b.go) or b.go.dead or b.k > 2.0: b.go = null
			elif b.k <= 1.0:
				to = b.go.global_position + Vector3(0, 1.5 * b.go.tall, 0)
				if n.global_position.distance_to(to) < 1.1: b.go.take(17.0 * Game.power(), p, {"nb": true, "chill": 3.0}); Fx.burst(to, {"n": 14, "col": Color(.05, .05, .07, .9), "speed": 2.4, "size": .22, "grav": -1.0, "life": .8, "add": false}); Sfx.at("hit_flesh", to, -8, 1.4); b.k = 1.0; b.go = null
		var was := n.global_position; if was.distance_to(p.global_position) > 60: was = rest
		n.global_position = was.lerp(to, 1.0 - exp(-dt * (7.0 if b.go != null else 2.6))); var v := n.global_position - was; if v.length() > .001: n.rotation.y = lerp_angle(n.rotation.y, atan2(v.x, v.z), 1.0 - exp(-dt * 8.0))
		var f := sin(now * (17.0 if b.go != null else 9.0) + b.a) * .75; (n.get_meta("wr") as Node3D).rotation.z = f; (n.get_meta("wl") as Node3D).rotation.z = -f
	if bird_t <= 0 and p.combat > 0:
		var u: Node = p.aim_unit if p.aim_unit != null and is_instance_valid(p.aim_unit) and p.aim_unit.global_position.distance_to(p.global_position) < 30 else Field.nearest(p.global_position, Data.UNDEAD, 18.0)
		if u: bird_t = 3.2; var b: Dictionary = birds.pick_random(); b.go = u; b.k = 0.0
func _lantern(dt: float, p: Player) -> void:
	if not whole("lantern"):
		if is_instance_valid(lamp): lamp.queue_free()
		lamp = null; return
	if not is_instance_valid(lamp): lamp = Node3D.new(); lamp.add_to_group("state"); main.add_child(lamp); lamp.add_child(Mats.prop("fx_lantern")); var l := OmniLight3D.new(); l.light_color = Fx.SOUL.lerp(Color.WHITE, .25); l.light_energy = 1.5; l.omni_range = 11; lamp.add_child(l); lamp.global_position = p.global_position
	var now := Time.get_ticks_msec() * .001; var to := p.global_position + Vector3(sin(p.yaw + 2.4) * 1.9, 2.0 + sin(now * 1.3) * .16, cos(p.yaw + 2.4) * 1.9); lamp.global_position = lamp.global_position.lerp(to, 1.0 - exp(-dt * 3.0)) if lamp.global_position.distance_to(to) < 40 else to; lamp.rotation.z = sin(now * 1.1) * .1
	if p.combat > 0 and not p.dead: p.heal(Game.max_hp() * .006 * dt)
func dodged(at: Vector3) -> void:
	if whole("serpent"): trail.append({"p": at, "t": 5.0, "k": 0.0}); Fx.burst(at + Vector3.UP * .2, {"n": 24, "pic": "wisp", "col": Color(.5, .9, .2, .6), "speed": .7, "size": .9, "grav": .3, "life": 4.4, "disc": 2.4})
func _worm(dt: float, p: Player) -> void:
	for q in trail:
		q.t -= dt; q.k -= dt; if q.k <= 0: q.k = .5; for u in Field.within(q.p, Data.UNDEAD, 2.8): u.take(5.0 * Game.power(), p, {"nb": true, "dot": true, "poison": 2.0})
	trail = trail.filter(func(q): return q.t > 0)
func _door(p: Player) -> void:
	var a := p.facing + PI + randf_range(-.7, .7); var at: Vector3 = main.world.ground(p.global_position + Vector3(sin(a), 0, cos(a)) * 4.0) if not main.deep.on else main.deep.near(p.global_position + Vector3(sin(a), 0, cos(a)) * 3.0); var u := Field.spawn("oldguard", at, Data.UNDEAD, Game.level); u.life = 22.0; u.appear(); Fx.pillar(at, Fx.VOID, 9.0, 1.4, 1.2); Sfx.at("chest", at, 2, .5); Game.toast.emit("Somebody has come through to help", "soul")
func tolled() -> void:
	## a great spell rings it
	if not whole("bell"): return
	var p: Player = main.player; Sfx.at("bell", p.global_position, 4, .6); Fx.ring(p.global_position, 9, Fx.SOUL, .7); for u in Field.within(p.global_position, Data.UNDEAD, 9.0): if u is Unit: u.take(16.0 * Game.power(), p, {"nb": true, "knock": 15.0}); if not u.def.get("boss", false): u.root_t = maxf(u.root_t, 1.2)
func fell(u: Unit) -> bool:
	## the first of them to go down in a fight does not stay there
	if not whole("hand") or not hand_up or not u.entry.has("id") or u.def.get("lt", false): return false
	hand_up = false; return true
func markers() -> Array:
	if not whole("lantern") or main.deep.on: return []
	var p: Vector3 = main.player.global_position; return main.world.info.chests.filter(func(c): return not Game.has(c.id) and Vector2(c.x - p.x, c.z - p.z).length() < 120.0).map(func(c): return {"pos": main.world.at(c.x, c.z), "col": Color(1, .92, .6), "s": 4.5})
