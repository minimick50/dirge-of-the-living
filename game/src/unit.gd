class_name Unit extends Node3D
## One combatant: living soldier, risen corpse or fallen lieutenant.

var kind := ""; var def: Dictionary; var team := 1; var born := 1; var lv := 1; var worn := false  # you are in there
var hp := 1.0; var mhp := 1.0; var dmg := 1.0; var radius := .42; var tall := 1.0
var person := {}; var entry := {}
var puppet: Puppet; var home := Vector3.ZERO; var target: Node = null
var dead := false; var gone := false; var claimed := false; var temp := false; var life := 0.0
var awake := false; var think := 0.0; var busy := 0.0; var hit_t := -1.0; var cd := 0.0; var skill_t := 5.0
var root_t := 0.0; var flee := 0.0; var charm := 0.0; var curse := 0.0; var curse_k := 0.0; var knock := Vector3.ZERO
var idx := 0; var detour := 0.0; var dside := 1.0; var stuck := 0.0; var wander := Vector3.ZERO; var wt := 0.0; var prone := false
var marker: GPUParticles3D; var invuln := 0.0; var poison := 0.0; var speed_now := 0.0; var bar: Node; var heal_t := 3.0; var clip := ""
var route: Array = []; var lag := 0.0; var champ := ""; var elite := false; var worth := 1.0; var hush := 0.0; var trait_ := ""; var trait_t := 4.0; var rank := 0; var base := 1.0; var scare := 0.0; var sep := Vector2.ZERO; var buff := 0.0; var pulse := 1.0; var march := 1.35; var post := Vector3.INF; var owed := 0.0; var hunter := false; var crown: GPUParticles3D; var plate: Label3D; var horse: Puppet; var lamp: OmniLight3D; var wt2 := 0.0; var lance: Node3D; var lane := Vector3.ZERO; var run_t := 0.0; var hits: Array = []; var errand := false; var squad := 1

var sick := 0; var sick_t := 0.0; var sick_n := 0.0; var boil: GPUParticles3D; var sport := false; var faint := 1.0; var hex := 0; var fright := 0; var goodbye := false; var taken: Array = []; var tied := 1.0; var mould := Vector2.ONE; var job := {}; var dose := {}
func setup(k: String, t: int, l: int, p := {}, e := {}, corpse: Unit = null) -> void:
	kind = k; def = Data.UNITS[k].duplicate(); team = t; born = t; lv = l; squad = Field.rank_of(def); entry = e; person = p; if p.has("vid") or e.has("vid"): Village.mark(self, p.get("vid", e.get("vid", "")))
	refresh(); hp = mhp; temp = def.has("temp"); life = def.get("temp", 0.0)
	var sc: float = def.get("scale", 1.0); radius = def.get("r", .42) * maxf(sc if sc < 2 else 1.0, 1.0); tall = sc
	if def.get("civ", false) and randf() < .55: def.m = "peasant2" if randf() < .5 else "peasant"
	if t == Data.HUMAN: def.m = p.get("body", Data.body(def.m)); if p.is_empty(): person = Data.person("peasant" if def.get("civ", false) else k, def.m); person["body"] = def.m; person["vary"] = randf_range(.01, 1.0)
	var m: String = def.m if def.m != "" else e.get("body", Data.UNITS[e.get("src", "peasant")].m)
	puppet = Puppet.new(); add_child(puppet); puppet.setup(m, def.get("w", ""), def.get("off", "")); base = sc * (1.0 if sc != 1.0 or puppet.is_hound else randf_range(.95, 1.05)); puppet.scale = Vector3.ONE * base
	var own: float = person.get("vary", e.get("vary", 0.0)); if own > 0 and m in Data.COMMON: puppet.be(own)
	if team == Data.UNDEAD:
		puppet.param("undeath", 1.0 if def.get("keepbody", false) else .0); puppet.param("rim", Fx.rim(.17)); colour()
	else:
		puppet.param("rim", Color(1, .75, .5, .1))
		if def.has("glow"): puppet.param("soul", def.glow)
	if def.has("dye"): puppet.param("dye", def.dye)
	idx = Field.units.size(); skill_t = randf_range(3, 7); think = randf() * .5; idle(); hunter = randf() < [.12, .3, .42][Game.difficulty]
	if def.has("mount"): saddle(corpse == null)
	if team == Data.UNDEAD: rank = Data.tier(entry) if Data.TIERS.has(kind) else 0; dress_rank(); called()

func colour() -> void: if born == Data.UNDEAD and is_instance_valid(puppet): puppet.param("soul", Color(.72, .4, 1.0) if kind in ["d_ysolde", "d_cassian"] and Fx.SOUL.b < .9 else (Color(.4, .85, 1.0) if kind == "wraith" else Fx.SOUL))
func refresh() -> void:
	var o := mhp
	var pray := 1.0 if kind == "hart" else Game.prayed() * faint  # that one is nobody's
	if team == Data.HUMAN: mhp = Data.hp(kind, lv) * [.75, 1.0, 1.3][Game.difficulty] * (Data.BOSS_HP[kind] * (2.2 if Game.ng() > 0 else 1.0) if def.get("boss", false) else (1.35 if Game.ng() > 0 else 1.0)) * pray; dmg = Data.dmg(kind, lv) * [.6, 1.0, 1.35][Game.difficulty] * pray
	else: lv = Game.level; var ab := 1.0 + .2 * Game.rank("stitch") if kind == "abomination" else 1.0; var vet: float = (1.0 + [0.0, .12, .24, .4][Game.nb("hall")] if def.get("lt", false) else 1.0) * (1.0 + minf(entry.get("kills", 0) * .01, .3)) * (1.0 + .3 * (Data.tier(entry) if Data.TIERS.has(kind) else 0)) * (1.45 if entry.has("champ") or entry.has("bound") else 1.0) * (1.15 if Game.kin(kind) >= 2 else 1.0) * (1.2 if def.get("lt", false) and Game.main and Game.main.growth.bond(kind) >= 1 else 1.0); mhp = Data.hp(kind, lv) * Game.minion_hp() * ab * vet; dmg = Data.dmg(kind, lv) * Game.minion_dmg() * ab * vet * .72 * (1.33 if has_call("butcher") else 1.0); if int(entry.get("make", 0)) == 4: mhp *= 1.33
	if (champ != "" or elite) and team == Data.HUMAN: mhp *= 5.5 if champ != "" else 3.6; dmg *= 1.3
	mhp *= mould.x; dmg *= mould.y; if o > 1.0: hp *= mhp / o

func make_elite(n: String, t: String) -> void:
	## a leader with one gift, for sieges and contracts
	person["name"] = n; trait_ = t; elite = true; refresh(); hp = mhp; gift(); base *= 1.14; puppet.scale = Vector3.ONE * base; var c: Color = Data.TRAITS[t][2]; puppet.param("rim", Color(c.r, c.g, c.b, .5))
func called() -> void:
	## what it was asked to be, and what it was sewn to be
	for k in entry.get("calls", []):
		if k in taken: continue
		taken.append(k)
		match k:
			"unmoved": def["taunt"] = true
			"restless": def.spd *= 1.25; def.as *= 1.25
			"volatile": def["burst"] = true
			"cold": def["cold"] = true
			"herald": def["aura"] = 8.0
	var m := int(entry.get("make", 0))
	if m % 2 == 1: def["burst"] = true; def["venom"] = true
	elif m > 0: def["hands"] = true
	refresh(); rim_now()
func has_call(k: String) -> bool: return k in taken
func dosed(k: String) -> float: return float(dose[k][1]) if dose.has(k) else 0.0
func hit() -> float: return dmg * tied * (1.0 + .32 * dosed("fury") + (.25 * dosed("fire"))) * (1.75 if dose.has("truth") and randf() < .3 * dosed("truth") else 1.0) * (1.2 if buff > 0 else 1.0) * (1.0 + def.penance * (1.0 - hp / mhp) if def.has("penance") else 1.0) * (1.0 - .06 * Game.rank("fever") if sick > 0 else 1.0) * (1.33 if team == Data.UNDEAD and squad == 3 and Game.face("hound") else 1.0)
func ail(n: int) -> void:
	## it adds up
	if born != Data.HUMAN or dead or gone or def.has("stone") or sport or charm > 0: return
	if sick == 0 and boil == null: boil = Fx.emitter({"n": 7, "loop": true, "col": Color(Fx.ROT, .85), "speed": .5, "size": .15, "grav": .9, "life": 1.1, "r": .34, "turb": .6}); add_child(boil); boil.position.y = 1.2 * tall
	if sick == 0: Game.flags["ailed"] = int(Game.flags.get("ailed", 0)) + 1
	sick = mini(sick + n, 5); sick_t = 8.0 + Game.rank("brew"); boil.emitting = true; boil.amount_ratio = .2 * sick; puppet.param("rim", Color(Fx.ROT.r, Fx.ROT.g, Fx.ROT.b, .12 + .07 * sick)); if not awake: awake = true
func _ill(dt: float) -> void:
	sick_t -= dt; sick_n -= dt
	if sick_t <= 0: sick = 0; boil.emitting = false; puppet.param("rim", Color(1, .75, .5, .1)); return
	if sick_n > 0: return
	sick_n = .5; var a := Plague.bite() * sick * .5 * (.6 if def.get("boss", false) else 1.0); hp = maxf(hp - a, floor_()); if visible: Fx.tally(self, eye(), a, "sick")
	if person.has("job") and person.job == "candlewick" and Game.main.notice.met() < 3: hp = maxf(hp, 1.0)
	if hp <= 0: die(Game.player)
func make_champion(id: String) -> void:
	## a named hero of the living: bigger, tougher, and with one gift
	champ = id; trait_ = Data.CHAMPIONS[id][7]; refresh(); hp = mhp; gift(); base *= 1.16; puppet.scale = Vector3.ONE * base; var c: Color = Data.TRAITS[trait_][2]; puppet.param("rim", Color(c.r, c.g, c.b, .55))
func gift() -> void:
	match trait_:
		"swift": def.spd *= 1.3; def.as *= 1.3
		"stone": def["armor"] = maxf(def.get("armor", 0.0), .4)
func dress_rank() -> void:
	## rank shows on the body: larger, brighter, and the champions keep their colour
	if entry.has("champ") and trait_ == "": trait_ = Data.CHAMPIONS[entry.champ][7]; gift()
	elif entry.has("bound") and trait_ == "": trait_ = entry.gift if entry.has("gift") else Data.RESTLESS[int(entry.bound)][8]; gift()
	puppet.scale = Vector3.ONE * base * (1.0 + .07 * rank + (.12 if entry.has("champ") or entry.has("bound") else 0.0)); rim_now()
	if rank == 2 and crown == null and not def.get("fly", false):
		crown = Fx.emitter({"n": 12, "loop": true, "col": Color(.62, .35, 1.0, .9), "speed": .5, "size": .16, "grav": 1.6, "life": .8, "r": .12, "turb": .5}); add_child(crown); crown.emitting = true
	if (entry.has("champ") or entry.has("bound")) and plate == null:
		plate = Label3D.new(); plate.text = entry.name; plate.font = UI.font("Cinzel", 600); plate.font_size = 34; plate.outline_size = 9; plate.pixel_size = .0045; plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED; plate.modulate = Data.TRAITS[Data.CHAMPIONS[entry.champ][7]][2] if entry.has("champ") else Color(.75, .9, 1); plate.visibility_range_end = 24.0; add_child(plate); plate.position.y = 2.25 * maxf(tall, 1.0) if not puppet.is_hound else 1.5
func rim_now() -> void:
	var c := Fx.rim(.17 + .16 * rank); if rank == 2: c = Color(.55, .35, 1.0, .5)
	if entry.has("champ"): var t: Color = Data.TRAITS[Data.CHAMPIONS[entry.champ][7]][2]; c = Color(t.r, t.g, t.b, .5)
	elif entry.has("bound"): c = Color(.75, .9, 1, .5)
	if not taken.is_empty(): var t: Color = Data.CALLS[taken[-1]][2]; c = c.lerp(Color(t.r * .8, t.g * .8, t.b * .8, .5), .7)
	puppet.param("rim", c)
func credit(n := 1) -> void:
	## a kill to this servant's name, and perhaps a promotion
	entry.kills = int(entry.get("kills", 0)) + n; if def.get("lt", false) and n > 0: Game.main.growth.walked(kind, n)
	if not Data.TIERS.has(kind) or not entry.has("id"): return
	var t := Data.tier(entry); if t == rank: return
	rank = t; refresh(); hp = mhp; dress_rank(); Fx.pillar(global_position, Fx.VOID if t == 2 else Fx.SOUL, 9.0, 1.0, 1.4); Fx.ring(global_position, 4.0, Fx.VOID if t == 2 else Fx.SOUL, .7); Sfx.at("evolve", global_position, 1); var r := Data.rank_name(entry); Game.main.hud.several(r, entry.name, "%s has become a " + r, "%s have each become a " + r, "soul"); Game.main.growth.ranked(entry); Game.changed.emit()

func lived(n: int) -> void:
	## it was there, and it is still here
	if def.get("lt", false): Game.main.growth.walked(kind, n)
	elif entry.has("id") and not dead: entry["seen"] = int(entry.get("seen", 0)) + n; credit(0)
func idle() -> void: puppet.play(def.get("idle", "idle"), randf_range(.9, 1.1))
func eye() -> Vector3: return global_position + Vector3(0, 1.25 * tall if horse == null else 2.0, 0)
func flat(p: Vector3) -> float: return Vector2(p.x - global_position.x, p.z - global_position.z).length()

# ------------------------------------------------------------------ each frame
func tick(dt: float) -> void:
	cd -= dt; invuln -= dt; root_t -= dt; flee -= dt; curse -= dt; detour -= dt; skill_t -= dt; heal_t -= dt
	if temp and life > 0: life -= dt; if life <= 0: crumble(); return
	if charm > 0:
		charm -= dt
		if charm <= 0:
			team = born; target = null; puppet.param("rim", Color(1, .75, .5, .1))
			if born == Data.UNDEAD: rim_now()
			if goodbye: goodbye = false; die(Game.player); get_tree().create_timer(.7, false).timeout.connect(func(): if is_instance_valid(self): Forms.up(self)); return
	if curse <= 0: hex = 0
	if flee <= 0: fright = 0
	if poison > 0: poison -= dt; hp -= mhp * .012 * dt; if hp <= 0: die(null); return
	if sick > 0: _ill(dt); if dead: return
	buff -= dt; hush -= dt
	if def.has("aura") or def.has("taunt") or def.has("hands"): _pulse(dt)
	if def.has("ward"): shine(dt)
	if knock.length_squared() > .01: global_position = World.I.walk(global_position, Vector2(knock.x, knock.z) * dt, radius, def.get("fly", false)); knock = knock.lerp(Vector3.ZERO, 1.0 - exp(-dt * 7.0))
	var cam := get_viewport().get_camera_3d(); if cam: visible = cam.global_position.distance_to(global_position) < 170.0 * maxf(1.0, tall * .6)
	if cam and born == Data.UNDEAD: puppet.visible = cam.global_position.distance_squared_to(eye()) > (2.6 * tall if not worn else .5)
	if crown and visible: crown.global_position = puppet.bone_pos("Head") + Vector3(0, .16 * tall, 0)
	if worn: return
	if busy > 0:
		busy -= dt
		if hit_t >= 0:
			hit_t -= dt
			if is_instance_valid(target) and hit_t > .08: turn(target.global_position, dt * 1.4)
			if hit_t < 0: strike()
		if busy <= 0 and not dead: idle()
		return
	brain(dt)

func _pulse(dt: float) -> void:
	## banners lift everyone near them; bulwarks demand to be looked at
	pulse -= dt; if pulse > 0: return
	if def.has("aura"):
		pulse = 1.0
		for u in Field.units: if u.team == team and not u.dead and u.global_position.distance_squared_to(global_position) < def.aura * def.aura: u.buff = 1.8
	else:
		pulse = 6.0; var any := false
		for u in Field.within(global_position, team, 8.5): if u is Unit and not u.def.get("boss", false) and u.target != self: u.target = self; any = true
		if def.has("hands"):
			for u in Field.within(global_position, team, 10.0):
				if not u is Unit or u.def.get("boss", false) or u.tall > 1.6: continue
				var d: Vector3 = global_position - u.global_position; d.y = 0; u.knock = d.normalized() * maxf(d.length() - 2.0, 0.0) * 7.0; u.busy = maxf(u.busy, .5); any = true; Fx.beam(eye(), u.eye(), Color(.5, .12, .1), .1, .5)
		if any: Fx.ring(global_position, 8, Color(.13, .2, .14), .5); Sfx.at("block", global_position, -4, .7)
func shine(dt: float) -> void:
	## a lamp the dead cannot stand in, or, once she is yours, one the living cannot
	if lamp == null:
		lamp = OmniLight3D.new(); lamp.light_color = Color(1, .74, .4) if team == Data.HUMAN else Fx.SOUL; lamp.light_energy = 2.6; lamp.omni_range = def.ward + 2.0; lamp.light_volumetric_fog_energy = .8; add_child(lamp); lamp.position = Vector3(-.4, 2.0, .3)
	pulse -= dt; if pulse > 0: return
	pulse = .5; var any := false
	for u in Field.within(global_position, team, def.ward):
		if team == Data.HUMAN:
			any = true; u.take(dmg * (.24 if u is Unit and u.def.get("fly", false) else .12), self, {"nb": true, "dot": true})
			if randf() < .3: Fx.burst(u.global_position + Vector3.UP * 1.1, {"n": 4, "col": Fx.HOLY, "speed": 1.2, "size": .14, "grav": 1.6, "life": .6, "r": .3})
		elif u is Unit and not u.def.get("boss", false): any = true; u.curse = maxf(u.curse, .8); u.curse_k = maxf(u.curse_k, .12)
	if any and wt2 <= 0: wt2 = 2.4; Fx.ring(global_position, def.ward, Fx.HOLY if team == Data.HUMAN else Fx.SOUL, 1.1)
	wt2 -= .5
func lunge() -> void:
	## the whole length of the pole, and everybody on the way
	skill_t = randf_range(6, 9); turn(target.global_position, 1.0); var f := Vector3(sin(rotation.y), 0, cos(rotation.y)); var a := global_position; var L: float = def.lunge; busy = puppet.play("thrust", .5, .12, true) * 1.0; hit_t = -1
	if team == Data.HUMAN: for i in 4: Fx.telegraph(a + f * (1.4 + i * (L - 1.4) / 3.0), 1.15, .82)
	later(.82, func():
		if busy <= 0 and puppet.current != "thrust": return
		var hits_ := []; Sfx.at("swing", global_position, -2, .8); Fx.dust(global_position + f * 2.0, 1.0, 8); var tw := create_tween(); tw.tween_method(func(_k: float): global_position = World.I.walk(global_position, Vector2(f.x, f.z) * .16, radius), 0.0, 1.0, .14)
		for i in 5: for u in Field.within(a + f * (1.0 + i * (L - 1.0) / 4.0), team, .95): if not u in hits_: hits_.append(u); u.take(hit() * 1.6, self, {"knock": 9.0}); Sfx.at("hit_metal", u.global_position, -4))
func spout() -> void:
	## a long breath of fire, from one side to the other
	var t := puppet.play("spout", def.as, .12, true); busy = t; hit_t = -1; cd = t + randf_range(.8, 1.8) * (1.0 if team == Data.UNDEAD else 1.5); var k: float = t / 2.05; var c := Color(1, .5, .16) if team == Data.HUMAN else Fx.SOUL; var y0 := rotation.y; var jets := []
	if team == Data.HUMAN: Fx.telegraph(global_position + Vector3(sin(y0), 0, cos(y0)) * def.spout * .55, def.spout * .5, .55 * k)
	var jet := Fx.emitter({"n": 70, "loop": true, "pic": "flame", "col": Color(c.r, c.g * .8, c.b * .8, .5), "col2": Color(c.r * .5, c.g * .12, c.b * .1, 0), "speed": 13.5, "size": .8, "grav": 1.8, "life": .62, "spread": 7.0, "dir": Vector3(0, 0, 1), "damp": 4.0, "grow": true, "turb": .5}); add_child(jet); jet.position = Vector3(0, .98 * tall, 1.25); jet.emitting = false; jet.rotation.y = -.5; jets.append(jet)
	later(.58 * k, func(): if is_instance_valid(jet) and puppet.current == "spout": jet.emitting = true; jet.create_tween().tween_property(jet, "rotation:y", .5, .95 * k))
	get_tree().create_timer(1.55 * k, false).timeout.connect(func(): for j in jets: if is_instance_valid(j): j.emitting = false)
	get_tree().create_timer(2.5 * k, false).timeout.connect(func(): for j in jets: if is_instance_valid(j): j.queue_free())
	for i in 8: later((.6 + i * .135) * k, func():
		if puppet.current != "spout": return
		var y := y0 + lerpf(-.5, .5, i / 7.0); var f := Vector3(sin(y), 0, cos(y)); var from := global_position + Vector3(0, 1.05 * tall, 0) + f * .9; if i % 3 == 0: Sfx.at("fire", from, -7, 1.2)
		if i % 2 == 0: Fx.light(from + f * 2.2, c, 1.8, .34, 7.0)
		for u in Field.within(global_position, team, def.spout): var d: Vector3 = u.global_position - global_position; d.y = 0; if d.length() < 1.0 or d.normalized().dot(f) > .8: u.take(hit() * (.3 if u is Unit else .2), self, {"nb": true, "dot": true}))
func turn(p: Vector3, dt: float) -> void: var d := p - global_position; if absf(d.x) + absf(d.z) > .05: rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), 1.0 - exp(-dt * 9.0))

func go(p: Vector3, speed: float, dt: float, stop := .5) -> bool:
	## returns true on arrival
	if World.I.under >= 0: var by: Vector3 = Game.main.deep.steer(global_position, p, team == Data.UNDEAD); if by != p: p = by; stop = minf(stop, .3)
	var d := Vector2(p.x - global_position.x, p.z - global_position.z); var L := d.length()
	if L < stop: rest(); return true
	if root_t > 0: rest(); return false
	if Field.frenzy > 0 and team == Data.UNDEAD: speed *= 1.5
	if curse > 0: speed *= .6
	if dose.has("quick"): speed *= 1.0 + .3 * dosed("quick")
	if sick > 0: speed *= 1.0 - .05 * Game.rank("fever")
	var dir := d / L
	if (Field.beat + idx) % 3 == 0:  # who is in the way: worth asking every third frame
		sep = Vector2.ZERO; var me := Vector2(global_position.x, global_position.z)
		for i in Field.spots.size():
			var q: Vector2 = me - Field.spots[i]
			if absf(q.x) > 3.4 or absf(q.y) > 3.4: continue
			var u: Variant = Field.crowd[i]; if not is_instance_valid(u) or u == self or u.dead: continue
			var r: float = radius + u.radius + .25; var l2 := q.length_squared()
			if l2 < r * r and l2 > .0001: sep += q / sqrt(l2) * (1.0 - sqrt(l2) / r)
	if detour > 0: dir = dir.rotated(dside * 1.15)
	dir = (dir + sep * 1.1).normalized(); speed = minf(speed, L / dt); var old := global_position; global_position = World.I.walk(old, dir * speed * dt, radius, def.get("fly", false))
	var real := Vector2(global_position.x - old.x, global_position.z - old.z).length() / maxf(dt, .0001)
	if real < speed * .35:
		stuck += dt
		if stuck > .35: stuck = 0; detour = randf_range(.5, 1.1); dside = -dside if randf() < .7 else dside
	else: stuck = 0
	turn(global_position + Vector3(dir.x, 0, dir.y), dt); moved(maxf(real, speed * .5)); return false

func moved(s: float) -> void:
	speed_now = s
	if horse: horse.play("walk" if s < 4.0 else "run", clampf(s / (1.7 if s < 4.0 else 7.4), .7, 1.9))
	if def.has("run"): puppet.play(def.run if s > 1.4 or def.run == def.get("move", "") else def.move, clampf(s / def.get("rspd", 1.3) * (.62 if tall < 3 else .3), .6, 2.6)); return
	if s < 2.3: puppet.play("walk", clampf(s / 1.27, .5, 1.8))
	else: puppet.play("run", clampf(s / (2.92 if not puppet.is_hound else 5.0), .8, 2.1))
func rest() -> void:
	speed_now = 0; if horse: horse.play("idle")
	if busy <= 0 and puppet.current != def.get("idle", "idle"): idle()

# ------------------------------------------------------------------ minds
func brain(dt: float) -> void:
	if run_t > 0 and horse and Field.ring == Vector3.INF: joust(0.0, dt); return  # nothing stops a horse half way
	if flee > 0: var a: Vector3 = global_position - (Game.player.global_position if Game.player else home); a.y = 0; go(global_position + a.normalized() * 6.0, def.spd * 1.15, dt); return
	if trait_ != "" and awake or trait_ != "" and team == Data.UNDEAD: use_gift(dt)
	if team == Data.UNDEAD: brain_dead(dt)
	elif def.get("civ", false): brain_folk(dt)
	else: brain_living(dt)

func use_gift(dt: float) -> void:
	trait_t -= dt; if trait_t > 0: return
	trait_t = 1.0
	if trait_ == "holy":
		var any := false
		for u in Field.units: if u.team == team and not u.dead and u.hp < u.mhp and u.global_position.distance_to(global_position) < 9: u.heal(u.mhp * .07); any = true
		if any: trait_t = 4.0; Fx.ring(global_position, 9, Fx.HOLY if team == Data.HUMAN else Fx.SOUL, .7); Sfx.at("heal", global_position, -12)
	elif trait_ == "fire" and ok(target) and flat(target.global_position) < 20:
		trait_t = randf_range(5, 7); var p: Vector3 = World.I.ground(target.global_position); var t := team; var d := dmg * 1.5; Fx.telegraph(p, 3.2, .9)
		later(.9, func(): Fx.explode(p, 2.4); Fx.light(p, Color(1, .5, .2), 6, .5, 10); Sfx.at("fire", p, -2); Field.harm(p, t, 3.2, d, self, {"knock": 3.0}))

func way_out(a: Vector3) -> Vector3:
	## the way that leads off along a, or the nearest one to it that does not go through a wall or a table. Nothing, if there is none
	for k in [0.0, .6, -.6, 1.2, -1.2, 1.8, -1.8, 2.5, -2.5]:
		var d := a.rotated(Vector3.UP, k); var free := true
		for s in [.9, 1.8]: var q := Vector2(global_position.x + d.x * s, global_position.z + d.z * s); if World.I.push(q, radius * .8).distance_squared_to(q) > .01: free = false
		if free: return d
	return Vector3.ZERO
func brain_folk(dt: float) -> void:
	## townsfolk: they go about their evening until they see you, and then they run
	think -= dt; scare -= dt; awake = false
	if errand:  # frightened, but there is something that has to be done
		if route.is_empty(): rest()
		else: along(dt)
		return
	if think <= 0:
		think = randf_range(.3, .6); var n := Field.nearest(global_position, team, 17.0 if scare <= 0 else 26.0)
		if n:
			if scare <= 0 and randf() < .3: Sfx.at("death_f" if def.m in Data.WOMEN else "hurt", global_position, -13, randf_range(1.05, 1.25))
			if scare <= 0 and randf() < .22 and Game.hud: Game.hud.shout(self, ["Run!", "The dead! The dead are walking!", "Not like this. Not like this.", "Mother! Where are you?", "Dawn save us!", "Leave the cart! Leave it!", "It's him. It's the one we burned.", "Get the children inside!"].pick_random())
			var a: Vector3 = global_position - n.global_position; a.y = 0; a = a.normalized(); var on_ := wander - global_position; on_.y = 0
			if scare <= 0 or on_.length() < 2.0 or on_.normalized().dot(a) < -.35: wander = global_position + way_out(a.rotated(Vector3.UP, randf_range(-.7, .7))) * 14.0  # and does not think again until there is a reason to
			scare = randf_range(5, 8)
	if scare > 0:
		var out := Vector3.ZERO
		if stuck > .3:
			var n := Field.nearest(global_position, team, 12.0); var a := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU); if n: a = global_position - n.global_position; a.y = 0; a = a.normalized().rotated(Vector3.UP, randf_range(-1.2, 1.2))
			out = way_out(a)
		if stuck > .3 and (out == Vector3.ZERO or randf() < .12) and Field.nearest(global_position, team, 8.0): busy = randf_range(1.6, 3.2); puppet.play("cower", randf_range(.9, 1.1), .25, true); stuck = 0; return
		if go(wander, def.spd * (.9 + .2 * sin(idx * 1.7)), dt, 1.5) or stuck > .3: wander = global_position + (out if out != Vector3.ZERO else way_out(Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU))) * randf_range(5, 12); stuck = 0
		return
	if lag > 0: lag -= dt; rest(); return
	if not route.is_empty(): along(dt); return
	if not job.is_empty(): work(dt); return
	wt -= dt
	if wt <= 0: wt = randf_range(4, 12); wander = home + Vector3(randf_range(-7, 7), 0, randf_range(-7, 7)) if randf() < .55 else global_position
	go(wander, 1.2, dt, .8)
func work(dt: float) -> void:
	## whatever it is that they were doing before you came over the hill
	var d := flat(job.p); if d > (.9 if not job.get("near", false) else .3): job["near"] = false; go(job.p, 1.3, dt, .25); return
	if not job.get("near", false): job["near"] = true; global_position = World.I.ground(job.p)
	speed_now = 0.0; rotation.y = lerp_angle(rotation.y, job.yaw, 1.0 - exp(-dt * 5.0)); puppet.play(job.clip, 1.0, .3)
func along(dt: float) -> void:
	## walk a set path at walking pace
	home = global_position
	if go(route[0], march, dt, 1.4 if route.size() > 1 or errand else 3.5): route.pop_front()

func ok(t: Variant) -> bool: return t != null and is_instance_valid(t) and not t.dead and t.team != team

func brain_living(dt: float) -> void:
	think -= dt
	if think <= 0:
		think = randf_range(.35, .6); var sight := 24.0 if awake else 15.0; var n := seen(Field.nearest(global_position, team, sight)); if n == Game.player and not awake and Game.face("nobody") and flat(n.global_position) > 7.0: n = null
		if n and not awake:
			awake = true; Field.alert(global_position, 13.0); bark(); if Game.face("straw") and randf() < .25 and champ == "" and not elite and not def.get("boss", false): flee = 3.5
			if Data.MEET.has(kind): Game.main.life.tip(kind, Data.MEET[kind])
		if not ok(target) or randf() < .35: target = n
		if hunter and awake and not def.has("proj") and randf() < .6 and Game.player and not Game.player.dead and flat(Game.player.global_position) < 15: target = Game.player
		if def.has("proj") and awake and randf() < [.3, .5, .6][Game.difficulty] and Game.player and not Game.player.dead and flat(Game.player.global_position) < def.rng * 1.15: target = Game.player
		if awake and not n and hp >= mhp * .99 and randf() < .3: awake = false
	if ok(target) and flat(home) < 60.0: fight(dt)
	elif lag > 0: lag -= dt; rest()
	elif not route.is_empty(): target = null; along(dt)
	else:
		target = null; hp = minf(mhp, hp + mhp * .06 * dt); wt -= dt
		if wt <= 0: wt = randf_range(3, 9); wander = home + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)) if randf() < .6 else global_position
		go(home if flat(home) > 9 else wander, 1.25 if flat(home) < 12 else def.spd, dt)

func seen(n: Node) -> Node: return n if n == null or World.I.under < 0 or Game.main.deep.sees(global_position, n.global_position) else null  # nobody sees through a wall
func brain_dead(dt: float) -> void:
	if Field.ring != Vector3.INF: var g := atan2(global_position.x - Field.ring.x, global_position.z - Field.ring.z) + sin(idx * 2.1) * .12; watch(Vector3(sin(g), 0, cos(g)), dt); return
	think -= dt; var pl: Node3D = Game.player; if pl == null: return
	if post != Vector3.INF:  # one of the levy: it keeps its place in the line until there is somebody in front of it
		if think <= 0: think = randf_range(.25, .45); if not ok(target) or randf() < .3: target = Field.nearest(global_position, team, 13.0, self)
		if ok(target): fight(dt)
		else: go(post, minf(def.spd, 1.7 + flat(post) * .5), dt, .5)
		return
	var O: Dictionary = Field.orders[squad - 1]; var o: String = O.o; var pd := flat(pl.global_position)
	if pd > 46.0 and o != "hold": blink_to(pl.global_position + Field.spot(idx, pl.rotation.y)); return
	if think <= 0:
		think = randf_range(.25, .45)
		if o == "attack" and is_instance_valid(O.u) and ok(O.u): target = O.u
		else:
			var c: Vector3 = pl.global_position if o == "follow" else O.at; var reach := 15.0 if o == "follow" else (15.0 if o == "attack" else 10.0); var n := Field.nearest(global_position, team, 20.0 if o != "hold" else 11.0, self)
			n = seen(n)
			if n and Vector2(n.global_position.x - c.x, n.global_position.z - c.z).length() > reach + (6.0 if n.awake else 0.0): n = seen(Field.nearest(c, team, reach, self))
			if not ok(target) or randf() < .3: target = n
			if ok(target) and Vector2(target.global_position.x - c.x, target.global_position.z - c.z).length() > reach + 12: target = null
	if ok(target): fight(dt); return
	if o == "attack" and flat(O.at) < 5.0: O.o = "follow"
	var goal: Vector3 = pl.global_position + Field.spot(idx, pl.facing) if o == "follow" else O.at + Field.spot(idx, pl.facing) * .8
	var gd := flat(goal); var s: float = def.spd
	if o == "follow": s = clampf(gd * 1.5, 1.2, maxf(def.spd, pl.speed_now * 1.02 + gd * .35))
	if go(goal, s, dt, .7 if speed_now > .1 else 1.7): if o == "follow" and randf() < dt * .5: rotation.y = lerp_angle(rotation.y, pl.facing + randf_range(-.6, .6), .5)

func watch(way: Vector3, dt: float) -> void:
	target = null; if go(Field.ring + way * (11.5 + idx % 3 * 1.5), def.spd, dt, 1.2): turn(Field.ring, dt)
func blink_to(p: Vector3) -> void:
	if World.I.under >= 0: p = Game.main.deep.near(p)
	else: p = World.I.dry(p, Game.player.global_position)
	Fx.dust(global_position); global_position = World.I.ground(p); var q := World.I.push(Vector2(p.x, p.z), radius); global_position = World.I.at(q.x, q.y); if visible: Fx.rise(global_position)

func fight(dt: float) -> void:
	var d := flat(target.global_position); var reach: float = def.rng + target.radius * .8
	if def.has("heal") and heal_t <= 0 or def.get("healer", false) and heal_t <= 0: if mend(): return
	if def.get("lt", false) and skill_t <= 0 and d < 14: skill_t = randf_range(8, 12) * (.62 if Game.main.growth.bond(kind) >= 2 else 1.0); if signature(): return
	if def.has("keep") and d < def.keep and root_t <= 0 and cd > .2: var a: Vector3 = (global_position - target.global_position); a.y = 0; go(global_position + a.normalized() * 3.0, def.spd * .8, dt); turn(target.global_position, dt * 2); return
	if horse and horse.visible: joust(d, dt); return
	if def.has("trade") and skill_t <= 0 and Trades.work(self, d): return
	if def.has("lunge") and skill_t <= 0 and d < def.lunge - .5 and d > 2.0: lunge(); return
	if def.has("toll") and skill_t <= 0 and d < def.toll and Field.within(global_position, team, def.toll).size() > 1: toll(); return
	if d > reach or (def.has("proj") and not World.I.clear(eye(), target.global_position + Vector3(0, 1.1, 0), 1.2)): go(target.global_position, def.spd, dt, maxf(reach * .85, 1.0) if not def.has("proj") or d > reach else 1.5); return
	turn(target.global_position, dt)
	if cd <= 0: swing()
	elif puppet.current != def.idle: rest()

func saddle(now := true) -> void:
	## up. Underground everybody walks
	if World.I.under >= 0: def.idle = "idle_heavy"; def.erase("run"); def.erase("move"); def.spd = 4.9; puppet.hold("dreadblade" if team == Data.UNDEAD else "greatsword", "R"); idle(); return
	horse = Puppet.new(); add_child(horse); horse.setup(def.mount); horse.scale = Vector3.ONE * base; horse.visible = now; lance = Puppet.scene("res://assets/weapons/jousting.glb").instantiate(); add_child(lance); Mats.dress(lance); lance.visible = now; lance.position = Vector3(-.36, 1.86, .1); lance.rotation.x = -1.1 + PI / 2
	if born == Data.UNDEAD: horse.param("rim", Fx.rim(.2)); horse.param("soul", Fx.SOUL * .3)
	if now: puppet.position.y = .74 * base; horse.play("idle")
func dismount() -> void:
	if horse == null: return
	var h := horse; horse = null; lance.queue_free(); lance = null; var t := create_tween(); t.tween_property(puppet, "position:y", 0.0, .35).set_ease(Tween.EASE_IN)
	h.play("run", 1.4); h.reparent(get_parent()); var d := Vector3(sin(rotation.y), 0, cos(rotation.y)); var a := h.global_position; var hs := [h]; var w := h.create_tween(); w.tween_method(func(k: float): if is_instance_valid(hs[0]): var q := World.I.ground(a + d * k * 11.0); h.global_position = q, 0.0, 1.0, 1.5); w.parallel().tween_method(func(k: float): h.param("dissolve", k), 0.0, 1.0, 1.5); w.tween_callback(h.queue_free)
func joust(d: float, dt: float) -> void:
	## round, and at them, and through, and round again
	if run_t > 0:
		if team == Data.UNDEAD and ok(target) and flat(target.global_position) > 2.0:  # the horse remembers how. The living only ride where they were pointing
			var w: Vector3 = target.global_position - global_position; w.y = 0; if w.normalized().dot(lane) > .3: lane = lane.lerp(w.normalized(), 1.0 - exp(-dt * 4.0)).normalized(); rotation.y = atan2(lane.x, lane.z)
		run_t -= dt; var was := global_position; global_position = World.I.walk(was, Vector2(lane.x, lane.z) * 14.0 * dt, radius); horse.play("run", 1.9); speed_now = 14.0; lance.rotation.x = lerpf(lance.rotation.x, PI / 2 + .04, minf(dt * 9.0, 1.0))
		for u in Field.within(global_position + lane * 1.3, team, 1.5): if not u in hits: hits.append(u); u.take(hit() * 1.45, self, {"knock": 10.0}); Sfx.at("hit_metal", global_position, -3)
		if was.distance_to(global_position) < 14.0 * dt * .4: run_t = 0
		if run_t <= 0: cd = randf_range(.9, 1.8); wander = Vector3.ZERO
		return
	lance.rotation.x = lerpf(lance.rotation.x, PI / 2 - .95, minf(dt * 5.0, 1.0))
	if cd <= 0 and d > 6.0 and d < 21.0 and World.I.clear(eye(), target.global_position + Vector3(0, 1.2, 0), 1.2):
		lane = target.global_position - global_position; lane.y = 0; lane = lane.normalized(); rotation.y = atan2(lane.x, lane.z); hits.clear(); run_t = (d + 7.0) / 14.0; busy = .8; hit_t = -1; horse.play("roar", 1.9, .1, true); Sfx.at("whinny", global_position, -6)
		if team == Data.HUMAN: for i in int((d + 5.0) / 2.8): Fx.telegraph(global_position + lane * (i + 1) * 2.8, 1.5, .8)
		return
	if wander == Vector3.ZERO or flat(wander) < 2.0 or wt <= 0: wt = 3.0; var g := randf() * TAU; wander = World.I.ground(target.global_position + Vector3(sin(g), 0, cos(g)) * randf_range(11, 15))
	wt -= dt; go(wander, def.spd, dt)
func toll() -> void:
	## the bell says lie down, and for a moment they do
	skill_t = randf_range(9, 12); busy = puppet.play("raise", 1.3, .1, true); hit_t = -1; var c := Fx.HOLY if team == Data.HUMAN else Fx.SOUL; Fx.telegraph(global_position, def.toll, .95, c); later(.95, func():
		Sfx.at("bell", global_position, 0, 1.5); Fx.ring(global_position, def.toll, c, .7)
		for u in Field.within(global_position, team, def.toll): if u is Unit: u.lull(2.2 if team == Data.HUMAN else 1.5))
func lull(t: float) -> void:
	if dead or gone or def.get("boss", false) or run_t > 0: return
	if def.get("lt", false) or champ != "" or elite: t *= .4
	busy = maxf(busy, t); hit_t = -1; if horse == null: puppet.play("cower" if born == Data.HUMAN else "kneel_idle", 1.0, .25)
func swing(c := "", mul := 1.0) -> void:
	if def.has("spout"): spout(); return
	clip = c if c != "" else def.atk.pick_random(); var sp: float = def.as * (1.5 if Field.frenzy > 0 and team == Data.UNDEAD else 1.0) * (.75 if curse > 0 else 1.0) * mul; busy = puppet.play(clip, sp, .1, true); hit_t = Data.HIT.get(clip, .4) / sp; cd = busy + randf_range(.15, .7) * (1.0 if team == Data.UNDEAD else 1.6)
	if clip == "xbow" and team == Data.HUMAN and target == Game.player: Fx.beam(eye() - Vector3(0, .25, 0), target.global_position + Vector3.UP, Color(1, .3, .12), .03, hit_t)
	if not clip in ["bow", "xbow"] and randf() < .5: Sfx.at("swing", global_position, -10)

func strike() -> void:
	if not ok(target): return
	if def.has("proj"): shoot(); return
	var reach: float = def.rng + target.radius + .75; if flat(target.global_position) > reach: return
	var o := {}; if kind in ["zombie", "plague"] and randf() < .5 or def.has("venom"): o["poison"] = 4.0
	if team == Data.UNDEAD: var fed := (.35 if has_call("hungry") else 0.0) + (.65 if Field.frenzy > 0 and Game.form("frenzy") == 1 else 0.0); if fed > 0: heal(hit() * fed)
	if def.has("cold") and randf() < .6: o["chill"] = 2.6
	if not dose.is_empty() and target is Unit:
		if dose.has("frost"): o["chill"] = 3.0; if randf() < .12 * dosed("frost") and not target.def.get("boss", false): target.root_t = maxf(target.root_t, 1.2)
		if dose.has("rot") and randf() < .4 * dosed("rot"): target.ail(1)
		if dose.has("fire") and randf() < .4: Fx.burst(target.eye(), {"n": 10, "pic": "flame", "col": Color(1, .55, .16, .85), "speed": 2.0, "size": .4, "grav": 2.0, "life": .5})
	if def.has("grab") and randf() < .6: o["grab"] = def.grab
	if team == Data.UNDEAD and Game.rank("stench") > 0 and target is Unit and randf() < .1 * Game.rank("stench"): target.ail(1)
	if def.has("penance") and born == Data.HUMAN and hp > mhp * .3: hp -= mhp * .02
	if def.has("cleave"): for u in Field.within(global_position + Vector3(sin(rotation.y), 0, cos(rotation.y)) * def.cleave * .6, team, def.cleave * .75): u.take(hit() * (1.0 if u == target else .6), self, {"knock": 4.0 if tall > 1.3 else 1.5})
	else: target.take(hit(), self, o)
	if tall > 3: Fx.shake(.4); Fx.ring(global_position + Vector3(sin(rotation.y), 0, cos(rotation.y)) * 6, 6, Fx.SOUL, .5); Fx.dust(global_position + Vector3(sin(rotation.y), 0, cos(rotation.y)) * 6, 3, 22); Sfx.at("slam", global_position, 0)
	else: Sfx.at("hit_flesh" if randf() < .6 else "hit_metal", global_position, -7)

func shoot() -> void:
	var from := eye() + Vector3(sin(rotation.y), 0, cos(rotation.y)) * .6; var t: Vector3 = target.global_position + Vector3(0, 1.1 * target.tall, 0); var sp := 26.0 if def.proj in ["arrow", "bonearrow"] else (38.0 if def.proj == "quarrel" else 15.0)
	if target.get("vel_now") != null: t += target.vel_now * (from.distance_to(t) / sp) * .55
	if def.proj in ["vial", "lime"]: Trades.lob(self, t - Vector3(0, .9, 0)); return
	if def.proj == "flask": var tt := from.distance_to(t) / sp; t.y += 4.5 * tt * tt - .9
	Proj.fire(def.proj, team, from, t, sp, hit(), self, {"splash": def.get("splash", 0.0), "leech": def.get("leech", 0.0) + (.35 if has_call("hungry") else 0.0), "home": target if def.proj in ["spirit", "hawk", "crow"] else null, "lit": team == Data.HUMAN, "knock": 7.0 if def.proj == "quarrel" else -def.get("drag", 0.0), "pierce": def.get("pierce", 0)}); Sfx.at("bow" if sp > 20 else "cast_small", global_position, -9)

func mend() -> bool:
	var b: Node = null; var low := .8
	for u in Field.units: if u.team == team and not u.dead and u != self and u.global_position.distance_to(global_position) < 14 and u.hp / u.mhp < low: low = u.hp / u.mhp; b = u
	if team == Data.UNDEAD and Game.player.hp / Game.max_hp() < low: b = Game.player
	heal_t = 5.5 if b else 1.5
	if b == null: return false
	turn(b.global_position, 1); busy = puppet.play("cast" if not def.get("fly", false) or kind == "d_elowen" else "wraith_cast", 1.2, .1, true); hit_t = -1; var c := Fx.HOLY if team == Data.HUMAN else Fx.SOUL; Fx.beam(eye(), b.global_position + Vector3(0, 1.1, 0), c, .12, .6); Fx.burst(b.global_position + Vector3.UP, {"n": 14, "col": c, "speed": 2.0, "size": .2, "grav": 2.0, "life": .9, "r": .4})
	var a: float = (Data.hp("guard", lv) * .28) if team == Data.HUMAN else (Game.max_hp() * .1 if b == Game.player else b.mhp * .3); b.heal(a); Sfx.at("heal", global_position, -8); return true
func floor_() -> float: return -INF
var dealt := 0.0  # what the last blow was worth, whether there was life left to take or not
func heal(a: float) -> void: if born == Data.UNDEAD or sick == 0 or Field.black <= 0 and Game.path("plague") == 0: hp = minf(mhp, hp + a)

func signature() -> bool:
	## lieutenant powers
	match kind:
		"d_hale":
			busy = puppet.play("roar", 1.5, .1, true); Sfx.at("roar", global_position, -3); Fx.ring(global_position, 12, Fx.SOUL, .6)
			for u in Field.within(global_position, team, 12): if u is Unit: u.target = self; u.curse = 5.0; u.curse_k = maxf(u.curse_k, .15)
		"d_elowen":
			busy = puppet.play("summon", 1.1, .1, true); Fx.sigil(global_position, 8, .5, .8); for u in Field.allies(): if u.global_position.distance_to(global_position) < 10: u.heal(u.mhp * .35)
			Game.player.heal(Game.max_hp() * .12); Sfx.at("banshee", global_position, -4)
		"d_bram": leap(target.global_position, 5.0, 2.6)
		"d_ysolde": busy = puppet.play("cast", 1.0, .1, true); later(.44, func(): if ok(target): Proj.fire("void", team, eye(), target.global_position + Vector3.UP, 11.0, dmg * 2.6, self, {"splash": 5.0, "size": 3.2, "home": target}))
		"d_cassian": busy = puppet.play("heavy", 1.1, .1, true); later(.72, func(): var p := global_position + Vector3(sin(rotation.y), 0, cos(rotation.y)) * 3.0; Field.harm(p, team, 6.0, dmg * 2.2, self, {"knock": 9.0}); Fx.ring(p, 6, Fx.VOID, .5); Fx.pillar(p, Fx.VOID, 9, 1.2, .8); Fx.shake(.35); Sfx.at("slam", p))
		"d_tobias":
			var c := Field.corpse_near(global_position, 14.0)
			if c and c.def.has("raise") and Game.used() + int(Data.UNITS[c.def["raise"]].get("cost", 1)) <= Game.command(): busy = puppet.play("dig", 1.6, .1, true); later(.8, func(): if is_instance_valid(c) and not c.claimed: Field.raise(c, true))
			else: return false
	hit_t = -1; return true
func leap(p: Vector3, r: float, mul: float) -> void:
	busy = puppet.play("heavy", 1.15, .1, true); hit_t = -1; var a := global_position; var tw := create_tween(); tw.tween_method(func(k: float): var q := a.lerp(p, k); global_position = World.I.ground(q) + Vector3(0, sin(k * PI) * 3.0, 0), 0.0, 1.0, .62); tw.tween_callback(func(): if not dead: Field.harm(global_position, team, r, dmg * mul, self, {"knock": 8.0}); Fx.ring(global_position, r, Fx.SOUL if team == 0 else Color(1, .5, .2), .4); Fx.dust(global_position, 2, 18); Fx.shake(.3); Sfx.at("slam", global_position))
func later(t: float, f: Callable) -> void: get_tree().create_timer(t, false, true).timeout.connect(func(): if is_instance_valid(self) and not dead: f.call())
func calm() -> void: if not gone: rim_now()
func charm_away(t: float) -> void: team = 1 - born; charm = t; target = null; puppet.param("rim", Color(.7, .3, 1.0, .9))
func bark() -> void: if born == Data.HUMAN and randf() < .5: Sfx.bark(self)

# ------------------------------------------------------------------ harm and death
var t_flash := 0.0
func _flash(by: Variant) -> void:
	## a blink, so that a blow can be seen to land. Yours show most; and nobody stands there solid white because a whole horde is at them
	var mine: bool = by is Player; if t_flash > Game.time and not mine: return
	t_flash = Game.time + .4; puppet.fade("flash", .5 if mine else .28, 0.0, .15)
func take(a: float, by: Node, o := {}) -> void:
	if dead or gone or invuln > 0: return
	var mine := by == Game.player; awake = true
	if curse > 0: a *= 1.0 + curse_k
	if hush > 0: a *= .5
	if fright > 0: a *= 1.5
	if not dose.is_empty():
		if dose.has("shade") and randf() < .33 * dosed("shade"): Fx.burst(eye(), {"n": 6, "pic": "wisp", "col": Color(.42, .4, .66, .7), "speed": 1.2, "size": .5, "grav": .8, "life": .6}); return
		if dose.has("stone"): a *= 1.0 - minf(.33 * dosed("stone"), .5)
	if has_call("unmoved"): a *= .67
	if o.has("sp") and mine and team == Data.HUMAN: Game.main.growth.practise(o.sp)
	if o.get("nail", 0.0) > 0: Forms.nailed(self, o, by)
	if def.get("boss", false) and by is Unit: a *= .42 if not by.worn else .8
	elif born == Data.UNDEAD and by is Boss: a *= 1.1
	a *= 1.0 - def.get("armor", 0.0); a *= randf_range(.9, 1.1)
	if def.has("block") and busy <= 0 and not o.get("nb", false) and randf() < def.block: a *= .25; busy = puppet.play("block", 1.4, .08, true); hit_t = -1; Sfx.at("block", global_position, -6); if def.has("parry"): Trades.answer(self, by)
	if worn: a = Game.main.borrow.soak(a, by, o); if a <= 0: return
	var ours: bool = mine or by is Unit and is_instance_valid(by) and by.worn
	dealt = a; hp = maxf(hp - a, floor_()); if person.has("job") and person.job == "candlewick" and Game.main.notice.met() < 3: hp = maxf(hp, 1.0)  # they are better at leaving than at anything else
	if o.get("leech", 0.0) > 0 and by and is_instance_valid(by) and by.has_method("heal"): by.heal(a * o.leech)
	if o.has("poison"): poison = maxf(poison, o.poison)
	if o.has("chill"): curse = maxf(curse, o.chill)
	if o.has("grab") and tall < 1.4 and not def.get("boss", false) and horse == null: root_t = maxf(root_t, o.grab); Fx.ring(global_position, .9, Color(.8, .7, .5), .4)
	if mine and o.has("gain"): Game.player.ess = minf(Game.max_ess(), Game.player.ess + o.gain)
	if o.has("knock") and by and is_instance_valid(by) and tall < 1.4 and horse == null and trait_ != "stone": var k: Vector3 = global_position - by.global_position; k.y = 0; knock += k.normalized() * o.knock * (.35 if def.get("boss", false) or champ != "" else 1.0)
	if ours and Game.hud: Game.hud.hit_mark(hp <= 0, o.get("crit", false))
	if mine and (o.get("crit", false) or hp <= 0 and a > mhp * .3): Fx.stop(.045)
	if ours: Fx.tally(self, eye(), a, "crit" if o.get("crit", false) else "own")
	elif team == Data.HUMAN: Fx.tally(self, eye(), a, "ally")
	if visible and not o.get("dot", false): _flash(by); if randf() < .7: Fx.blood(eye()) if born == Data.HUMAN and not def.has("stone") else Fx.bone(eye(), 4)
	if by is Unit and is_instance_valid(by) and by.team != team and randf() < (.3 if not o.get("dot", false) else .1): target = by
	elif mine and team == Data.HUMAN and randf() < .35: target = Game.player
	if hex == 2 and curse > 0 and not o.has("echo") and hp > -mhp:
		for q in Field.units: if q != self and q.hex == 2 and q.curse > 0 and not q.dead: q.take(minf(a, mhp) * (.55 if Game.full("curse") else .33), by, {"echo": true, "nb": true, "dot": true})
	if fright > 0 and hp > 0 and hp < mhp * .3 and Game.full("terror") and not def.get("boss", false): hp = 0; Fx.soul(eye(), 20, Fx.VOID)
	if hp <= 0 and sport: hp = 1.0; busy = 99.0; target = null; puppet.play("death_back", 1.2, .1, true); return  # it is only a game
	if hp <= 0: die(by); return
	if not def.get("boss", false) and champ == "" and tall < 1.4 and horse == null and a > mhp * .14 and not o.get("dot", false) and (busy <= 0 or randf() < .35): busy = puppet.play(["hit", "hit2"].pick_random(), 1.1, .06, true) * .8; hit_t = -1

func die(by: Node) -> void:
	puppet.limp = true; if dead: return
	dead = true; hp = 0; hit_t = -1; busy = 0; target = null; run_t = 0; dismount()
	if born == Data.HUMAN:
		if def.get("boss", false): claimed = true  # the story decides what becomes of this body
		team = Data.HUMAN; charm = 0; puppet.param("rim", Color(0, 0, 0, 0)); puppet.param("seed", -1.0); prone = randf() < .5 and not puppet.is_hound; puppet.play("death_front" if prone else "death_back", 1.15, .12, true); Sfx.at("death_f" if def.m in Data.WOMEN or kind in ["elowen", "ysolde", "abbess", "captain", "nan", "odile", "tamsin"] or champ == "ch8" else ("whine" if puppet.is_hound else "death_m"), global_position, -5); global_position = World.I.ground(global_position)
		marker = Fx.emitter({"n": 9, "loop": true, "col": Color(Fx.SOUL, .8), "speed": .7, "size": .13, "grav": 1.0, "life": 1.6, "r": .5, "turb": .6}); add_child(marker); marker.position.y = .3; var mk := [marker]; get_tree().create_timer(1.0).timeout.connect(func(): if is_instance_valid(mk[0]): mk[0].emitting = true)
		if def.has("tank") and by != null: _tank()
		if hex == 1 and curse > 0: Forms.catching(self)
		if boil: boil.emitting = false
		Field.on_death(self, by); if sick > 0: Plague.passed(self)
		if def.has("vermin"): vanish()
		return
	Field.on_death(self, by)
	if def.has("burst"): Fx.burst(eye(), {"n": 40, "col": Color(.5, .8, .12), "speed": 6.0, "size": .4, "grav": -3.0, "life": .9}); var wide := 9.0 if int(entry.get("make", 0)) == 3 else 4.5; Fx.ring(global_position, wide, Color(.55, .85, .15), .5); Sfx.at("devour", global_position, 2, .7); Field.harm(global_position, team, wide, dmg * 2.2, self, {"poison": 7.0})
	if temp and def.has("again") and life > 2.5: Forms.again(kind, global_position, life - .9)
	var rises := false
	if entry.has("id") and not def.get("lt", false):
		rises = randf() < .12 * Game.rank("undying") or Game.main.growth.fell(self) or has_call("volatile") and randf() < .5
		if not rises and has_call("stubborn") and Game.time - float(entry.get("up_at", -99.0)) > 60.0: entry["up_at"] = Game.time; rises = true
	if rises:
		Fx.bone(eye(), 14); puppet.play("death_back", 1.6, .1, true); get_tree().create_timer(1.6, false).timeout.connect(func(): if is_instance_valid(self): var u := Field.conscript(entry, global_position); u.rotation = rotation; Fx.rise(global_position); remove()); return
	if def.get("lt", false): Game.toast.emit("%s falls. He will claw back up soon." % entry.name if not kind in ["d_elowen", "d_ysolde"] else "%s falls. She will claw back up soon." % entry.name, "warn"); Game.put("lt_" + kind, Game.time + 40.0)
	elif entry.has("bound"): entry["down"] = Game.time + 60.0; Game.toast.emit("%s falls. They will be back" % entry.name, "warn")
	elif entry.has("id"): Game.roster.erase(entry); Field.lost.append([entry, Game.time]); Game.changed.emit()
	crumble()
func _tank() -> void:
	## what he was carrying does not mind whose side anybody is on
	var p := global_position; var d := dmg * 1.7; var me := [self]; Fx.telegraph(p, 4.2, 1.1); Sfx.at("fire", p, -2, 1.5)
	get_tree().create_timer(1.1, false).timeout.connect(func():
		if Field.root == null: return
		var by: Node = me[0] if is_instance_valid(me[0]) else null; Fx.explode(p, 3.4); Fx.light(p + Vector3.UP, Color(1, .5, .2), 7, .6, 14); Fx.shake(.35); Sfx.at("slam", p); for t in 2: Field.harm(p, t, 4.2, d, by, {"knock": 8.0} if by else {}))
func remove() -> void: dead = true; gone = true; Field.drop(self); queue_free()
func _exit_tree() -> void:
	if not gone: gone = true; Field.drop(self)
func crumble() -> void:
	if crown: crown.emitting = false
	if plate: plate.visible = false
	dead = true; gone = true; Field.drop(self); Fx.bone(eye(), 16 if tall < 2 else 60); Fx.soul(eye(), 12); Sfx.at("crumble", global_position, -8); puppet.play("death_back", 1.5, .1, true); puppet.param("soul", Fx.SOUL); var tw := puppet.fade("dissolve", 0.0, 1.0, .8); tw.tween_callback(queue_free)
func vanish() -> void:
	gone = true; Field.drop(self)
	if marker: marker.emitting = false
	var tw := puppet.fade("dissolve", 0.0, 1.0, 1.2); tw.tween_callback(queue_free)

func arise(c: Unit) -> void:
	var k := 1.55; var n := "rise_prone" if c.prone else "rise_back"; idx = Field.allies().size(); invuln = 2.2
	if def.get("fly", false) and kind == "wraith":
		busy = 1.7; puppet.play("float_idle", 1, 0); puppet.position.y = -.9; puppet.fade("dissolve", 1.0, 0.0, 1.3); create_tween().tween_property(puppet, "position:y", 0.0, 1.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC); c.vanish(); return
	busy = puppet.play(n, k, 0.0, true) * .93; if horse: later(busy, mount_up)
	if def.get("keepbody", false): c.remove(); puppet.fade("undeath", 0.0, 1.0, 1.5)
	else: c.vanish(); puppet.fade("dissolve", 1.0, 0.0, .9)
func mount_up() -> void:
	if horse == null or horse.visible: return
	horse.visible = true; lance.visible = true; horse.play("roar", 1.4, 0, true); Fx.rise(global_position); Fx.dust(global_position, 1.6, 20); Sfx.at("whinny", global_position, -2); create_tween().tween_property(puppet, "position:y", .74 * base, .3); busy = .8; puppet.play("ride", 1.0, .25)
func appear() -> void: busy = .9; puppet.fade("dissolve", 1.0, 0.0, .8); Fx.soul(global_position + Vector3.UP, 10); puppet.play(def.idle, 1, 0); idx = Field.allies().size()
