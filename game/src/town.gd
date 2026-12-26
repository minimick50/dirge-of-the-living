class_name Town extends Node
## The Paupers' Field, as somewhere to live: who sleeps there, who is out, who has come to the gate, and what has been put up

const ROWS := 5; const COLS := 11; const DAY := 120.0  # how long it takes somebody lying still to learn something
var main: Node; var bits: Array = []; var beds_: Array = []; var folk: Array = []; var guest := {}; var think := 0.0; var talk := 6.0; var dream := 0.0; var cat: Node3D; var bird: Node3D; var busy := false; var was := -1; var awake := false; var pr := 0; var pr_t := 0.0

func c() -> Vector3: return main.where("start")
func at(x: float, z: float) -> Vector3: var o := c(); return main.world.at(o.x + x, o.z + z)
func here() -> bool: return not main.deep.on and Vector2(main.player.global_position.x - c().x, main.player.global_position.z - c().z).length() < 100.0
func open_() -> bool: return Game.step > 2
func has_(k: String) -> bool: return Game.has("tw_deco_" + k)

# ------------------------------------------------------------------ what it amounts to
func pride() -> int:
	var t := 0; for k in Data.WORKS: t += 2 * Game.nb(k)
	for k in Parish.GROUNDS: t += 3 * int(has_(k))
	for k in Parish.VISIT: t += 2 * int(Game.has("tw_v_" + k)) + 2 * int(int(Game.flags.get("tw_v_" + k, 0)) == 2)
	t += mini(beds().size() / 4, 10) + mini(int(Game.flags.get("tw_n", 0)) / 3, 12) + int(Game.flags.get("tw_pride", 0))
	for k in Data.LANDBOSS: t += 2 * int(Game.has("boss_" + k))
	for k in Data.CHAMPIONS: t += int(Game.has(k))
	return t + main.shore.seconds()
func rank_of(p: int) -> int:
	var r := 0; for i in Parish.RANKS.size(): if p >= int(Parish.RANKS[i][1]): r = i
	return r
func rank() -> int: return int(Game.flags.get("tw_rank", 0))
func boon(k: String) -> float:
	var r := rank(); var t := 0.0
	match k:
		"cmd": t = float(int(r >= 2) + 2 * int(r >= 4))
		"minion": t = .04 if r >= 3 else 0.0
		"hp": t = 40.0 * int(Game.flags.get("tw_soup", 0) & 1)
		"ess": t = 15.0 * int(int(Game.flags.get("tw_soup", 0) & 2) > 0)
	for d in Parish.GROUNDS: if has_(d): t += float(Parish.GROUNDS[d].k.get(k, 0.0))
	return t
func _rise() -> void:
	## has it become something else?
	if not Game.has("tw_open"): Game.put("tw_open"); main.director.voice("tw_open"); main.hud.hint("There are beds now, beyond the waystone. Open the book at Home: put people to bed there, send some of them on errands, and see what else the place could do with.", 14)
	pr = pride(); var r := rank_of(pr); if r <= rank(): return
	Game.put("tw_rank", r); Game.points += 1; Sfx.ui("evolve", -2); Sfx.ui("bell", -4); main.hud.banner("%s" % Parish.RANKS[r][0], "The Paupers' Field is not what it was", Parish.RANKS[r][2], 4.0); Game.toast.emit("+1 skill point", "soul"); main.director.voice("tw_r%d" % r)
	if r == 5: Game.give("st16")
	for u in Field.allies(): u.refresh()
	Game.changed.emit(); _beds(); Game.save_game()

# ------------------------------------------------------------------ the beds
func beds() -> Array:
	if not Game.flags.has("tw_beds"): Game.flags["tw_beds"] = []
	return Game.flags["tw_beds"]
func cap() -> int: var r := rank(); return 8 + 4 * Game.nb("pit") + 6 * int(r >= 1) + 6 * int(r >= 3) + 8 * int(r >= 5) + int(Game.flags.get("tw_more", 0))
func tuck(e: Dictionary) -> bool:
	## off your feet, and out of your hair
	if beds().size() >= cap() or e.has("bound") or e.has("down"): Sfx.ui("deny", -8); return false
	Field.dismiss(e); beds().append(e); Sfx.ui("whisper", -6); _beds(); Game.changed.emit(); return true
func wake(e: Dictionary) -> bool:
	if Game.used() + int(Data.UNITS[e.kind].get("cost", 1)) > Game.command(): Game.toast.emit("Your command is full. Put somebody else to bed first.", "warn"); Sfx.ui("deny", -8); return false
	beds().erase(e); _norm(e); Game.roster.append(e); if not main.deep.on: var u := Field.conscript(e, main.player.global_position + Field.spot(Game.roster.size() % 9, main.player.facing)); Fx.rise(u.global_position)
	Sfx.ui("raise", -8); _beds(); Game.changed.emit(); return true
func _norm(e: Dictionary) -> void: for k in ["kills", "lv", "seen", "make"]: if e.has(k): e[k] = int(e[k])
func bed_at(i: int) -> Vector3: return at(-58.0 + (i % COLS) * 3.7, -53.0 + (i / COLS) * 4.3)
func _beds() -> void:
	for n in beds_: if is_instance_valid(n): n.queue_free()
	beds_ = []; if not open_() or not is_inside_tree(): return
	var B := beds(); var full := []; var empty := []
	for i in cap(): var t := Transform3D(Basis(Vector3.UP, PI + sin(i * 7.7) * .06), bed_at(i)); (full if i < B.size() else empty).append(t)
	for q in [["town_bed_full", full], ["town_bed", empty]]:
		if q[1].is_empty(): continue
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = Mats.prop_mesh(q[0]); mm.instance_count = q[1].size(); for i in q[1].size(): mm.set_instance_transform(i, q[1][i])
		var m := MultiMeshInstance3D.new(); m.multimesh = mm; m.visibility_range_end = 150.0; m.add_to_group("state"); main.add_child(m); beds_.append(m)
	for i in B.size():
		var l := Label3D.new(); l.text = B[i].name; l.font = UI.font("Cinzel", 600); l.font_size = 26; l.outline_size = 6; l.pixel_size = .0042; l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y; l.modulate = Color(.8, 1, .88); l.visibility_range_end = 11.0; l.add_to_group("state"); main.add_child(l); l.global_position = bed_at(i) + Vector3(0, 1.75, .9); beds_.append(l)
	main.world.remove("tw_beds"); main.world.open.erase("tw_beds"); for i in cap(): var p := bed_at(i); main.world.add_box(p.x, p.z, .55, 1.05, 0.0, p.y + .9, "tw_beds")

# ------------------------------------------------------------------ errands
func parties() -> Array:
	if not Game.flags.has("tw_out"): Game.flags["tw_out"] = []
	return Game.flags["tw_out"]
func slots() -> int: return 1 + int(rank() >= 2) + int(rank() >= 4)
func out() -> Array: return parties().filter(func(q): return Game.time < float(q.end))
func back() -> Array: return parties().filter(func(q): return Game.time >= float(q.end))
func can_go(id: String) -> bool: return main.realm.open_(int(Parish.ERRANDS[id].r)) and not parties().any(func(q): return q.id == id)
func worth(e: Dictionary, w: String) -> int:
	if w == "many": return 1
	var n := int(Toil.GOOD[w].get(e.kind, 0)); return maxi(n, 1) if w == "fire" and str(e.get("gift", "")) == "fire" else n
func odds(id: String, who: Array) -> float:
	var E: Dictionary = Parish.ERRANDS[id]; if who.is_empty(): return 0.0
	var p: int = who.reduce(func(a, e): return a + worth(e, E.w), 0); return clampf(.2 + .6 * minf(float(p) / int(E.n), 1.2) + .05 * who.reduce(func(a, e): return a + Data.tier(e), 0) + (.08 if Game.level >= int(E.lv) else -.2), .1, .95) if p > 0 else .1
func most(id: String) -> int: return maxi(4, int(Parish.ERRANDS[id].n) + 1) if Parish.ERRANDS[id].w == "many" else 4
func pick(id: String) -> Array:
	## whoever suits it best, and nobody who is not needed. From the beds first
	var E: Dictionary = Parish.ERRANDS[id]; var L := beds().filter(func(e): return worth(e, E.w) > 0); L.sort_custom(func(a, b): return worth(a, E.w) > worth(b, E.w)); var o := []; var p := 0
	for e in L: if p < int(E.n) and o.size() < most(id): o.append(e); p += worth(e, E.w)
	return o
func send(id: String, who: Array) -> bool:
	if who.is_empty() or out().size() >= slots() or not can_go(id) or who.size() > most(id): Sfx.ui("deny", -8); return false
	var E: Dictionary = Parish.ERRANDS[id]; var ok := randf() < odds(id, who); var quick := .8 if who.any(func(e): return e.kind == "bone_hound") else 1.0
	for e in who:
		if e in beds(): beds().erase(e)
		else: Field.dismiss(e)
	parties().append({"id": id, "who": who.duplicate(), "end": Game.time + float(E.t) * 60.0 * quick, "ok": ok, "say": randi() % Parish.AGAIN.size()}); Sfx.ui("quest", -5); _beds(); Game.changed.emit(); Game.save_game()
	if not Game.has("tw_sent"): Game.put("tw_sent"); main.director.voice("tw_sent")
	return true
func pay(id: String, ok: bool) -> int: var E: Dictionary = Parish.ERRANDS[id]; return int((60 + 22 * Game.level) * (1.0 + int(E.n) * .12) * float(E.t) / 5.0 * (1.0 if ok else .35) * (.65 if Game.has("tw_e_" + id) else 1.0))
func hear(q: Dictionary) -> String:
	## they tell you about it. Answers what they said
	var E: Dictionary = Parish.ERRANDS[q.id]; var n := pay(q.id, q.ok); var first: bool = q.ok and not Game.has("tw_e_" + q.id); parties().erase(q); var lead: String = q.who[0].name; if lead == "Nameless": lead = "Somebody with no name"
	var t: String = E.good if first else (Parish.AGAIN[int(q.say)] if q.ok else E.poor); if "%s" in t: t = t % lead
	Game.souls += n; Game.gain(int(n * (.6 if q.ok else .3))); Game.flags["tw_n"] = int(Game.flags.get("tw_n", 0)) + 1; t += "\n\n+%d souls" % n
	for e in q.who:
		_norm(e); e["seen"] = int(e.get("seen", 0)) + (9 if q.ok else 4)
		var room: bool = beds().size() < cap() or Game.used() + int(Data.UNITS[e.kind].get("cost", 1)) > Game.command()  # two to a bed, if it comes to that
		if room: beds().append(e); continue
		Game.roster.append(e); if not main.deep.on: Field.conscript(e, main.player.global_position + Field.spot(3, main.player.facing))
	if first:
		Game.put("tw_e_" + q.id); var x: Dictionary = E.get("x", {}); if x.has("deco"): Game.put("tw_deco_" + x.deco); _grounds()
		if x.has("beds"): Game.flags["tw_more"] = int(Game.flags.get("tw_more", 0)) + int(x.beds); t += "\n+%d beds" % int(x.beds)
		if x.has("serve"): var v: Array = x.serve; beds().append({"kind": v[0], "src": v[3], "name": v[1], "epi": v[2], "lv": 0, "kills": 10, "id": Game.next_id}); Game.next_id += 1; t += "\n%s has a bed" % v[1]
		if done() % 6 == 0: Game.points += 1; t += "\n+1 skill point"
		if done() == Parish.ERRANDS.size(): Game.give("re24")
	Game.changed.emit(); _beds(); pr_t = 0.0; Game.save_game(); return t
func done() -> int: return Parish.ERRANDS.keys().filter(func(k): return Game.has("tw_e_" + k)).size()

# ------------------------------------------------------------------ the grounds
func buy(k: String) -> bool:
	var G: Dictionary = Parish.GROUNDS[k]; if has_(k) or int(G.c) == 0 or Game.souls < int(G.c): Sfx.ui("deny", -8); return false
	Game.souls -= int(G.c); Game.put("tw_deco_" + k); Sfx.ui("quake", -10); Sfx.ui("evolve", -6); _grounds(); for u in Field.allies(): u.refresh()
	Game.changed.emit(); pr_t = 0.0; Game.save_game(); return true
func _grounds() -> void:
	for n in bits: if is_instance_valid(n): n.queue_free()
	bits = []; main.world.remove("tw"); main.world.open.erase("tw"); var z := c(); main.world.mow(([Vector4(z.x - 39.6, z.z - 44.6, 20.5, 12.0), Vector4(z.x - 43.5, z.z - 7.5, 10.0, 12.5), Vector4(z.x - 61.5, z.z + 4.0, 5.5, 5.5)] if open_() else []) + (main.brew.lawn() if main.brew.open_() else []) + main.wyrm.lawn())
	for k in Parish.GROUNDS:
		if not has_(k): continue
		for q in Parish.GROUNDS[k].p:
			var p := at(q[1], q[2]); var m := Mats.prop(q[0]); m.add_to_group("state"); m.visibility_range_end = 190.0; main.add_child(m); m.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(q[3])).scaled(Vector3.ONE * q[4]), p); bits.append(m)
			match q[0]:
				"town_arch": for s in [-1, 1]: main.world.add_circle(p.x, p.z + s * 2.3, .45, p.y + 4, "tw")
				"town_lamp": main.world.add_circle(p.x, p.z, .25, p.y + 3, "tw"); _glow(p + Vector3.UP * 2.9, Fx.SOUL, 1.7, 9.0)
				"town_willow": main.world.add_circle(p.x, p.z, .6, p.y + 5, "tw")
				"town_bench": main.world.add_box(p.x, p.z, .9, .35, deg_to_rad(q[3]), p.y + .5, "tw")
				"town_raven", "town_moondial", "town_tooth": main.world.add_circle(p.x, p.z, .75 if q[0] != "town_tooth" else 1.2, p.y + 2, "tw")
				"fountain": main.world.add_circle(p.x, p.z, 2.3, p.y + 1.2, "tw")
				"town_band": main.world.add_circle(p.x, p.z, 3.2, p.y + .4, "tw"); _glow(p + Vector3.UP * 3.2, Color(1, .8, .5), 1.6, 9.0)
				"town_plinth": main.world.add_box(p.x, p.z, .9, .9, 0.0, p.y + 4, "tw"); _likeness(p + Vector3.UP * 1.62, deg_to_rad(q[3])); _glow(p + Vector3(0, 1.2, 2.2), Fx.SOUL, 1.6, 6.0)
				"bell_frame": main.world.add_circle(p.x, p.z, .8, p.y + 3, "tw")
func _glow(p: Vector3, col: Color, e: float, r: float) -> void: var l := OmniLight3D.new(); l.light_color = col; l.light_energy = e; l.omni_range = r; l.distance_fade_enabled = true; l.distance_fade_begin = 55; l.distance_fade_length = 15; l.add_to_group("state"); main.add_child(l); l.global_position = p; bits.append(l)
func _likeness(p: Vector3, yaw: float) -> void: var a := carve(main, "necromancer", "staff_bone", "idle_staff", .6, p, yaw, 1.35); a.add_to_group("state"); bits.append(a)
static func carve(par: Node, k: String, w: String, clip: String, when_: float, p: Vector3, yaw: float, s := 1.0, col := Color(.5, .52, .55)) -> Puppet:
	## somebody, in stone
	var a := Puppet.new(); par.add_child(a); a.setup(k, w); a.global_position = p; a.rotation.y = yaw; a.scale = Vector3.ONE * s; a.play(clip, 1.0, 0); a.anim.advance(when_); a.anim.active = false; var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = .95; m.albedo_texture = Mats.tex("stone_a"); m.normal_enabled = true; m.normal_texture = Mats.tex("stone_n"); m.uv1_triplanar = true; m.uv1_scale = Vector3.ONE * .7
	for n in a.find_children("*", "MeshInstance3D", true, false): if (n as MeshInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: (n as MeshInstance3D).material_override = m
	return a

# ------------------------------------------------------------------ whoever is about
func place() -> void:
	bits = []; beds_ = []; folk = []; guest = {}; cat = null; bird = null; busy = false; awake = false; was = -1; dream = Game.time + DAY; pr_t = 0.0; if not Game.flags.has("tw_next"): Game.flags["tw_next"] = Game.time + 40.0
	_beds(); _grounds()
	main.thing(at(-41.0, -31.5), 4.0, func(): return "The beds   (%d of %d)%s" % [beds().size(), cap(), "   Somebody is back" if not back().is_empty() else ""], func(): main.menu.home_("beds" if back().is_empty() else "errands"), func(): return open_() and main.necro.siege.is_empty(), Color(.6, .9, .8))
	main.thing(at(-41.5, -14.5), 3.2, func(): return "Speak to %s" % (Parish.VISIT[guest.id].n as String).replace("A ", "a ").replace("Somebody", "somebody") if not guest.is_empty() else "", func(): meet(), func(): return not guest.is_empty() and not busy, Color(1, .85, .5))
func _put(a: Puppet, p: Vector3, yaw: float) -> void: a.add_to_group("state"); main.add_child(a); a.global_position = p; a.rotation.y = yaw
func _wake() -> void:
	awake = true; var B := beds().duplicate(); B.shuffle()
	for q in Parish.HANDS:
		if q[8] != "" and not Game.has(q[8]): continue
		var a := Puppet.new(); _put(a, at(q[4], q[5]), deg_to_rad(q[7])); a.setup(q[0], q[1])
		a.param("undeath", 1.0); a.param("rim", Fx.rim(.2)); a.play(q[2], q[3], 0); a.anim.advance(randf() * 2.0); folk.append({"p": a, "r": q[6], "a": randf() * TAU, "v": q[3], "c": at(q[4], q[5]), "say": q[9], "n": randi() % 2})
	for k in Parish.SETTLED:
		if int(Game.flags.get("tw_v_" + k, 0)) != 2: continue
		var q: Array = Parish.SETTLED[k]; var a := Puppet.new(); _put(a, at(q[4], q[5]), deg_to_rad(q[7])); a.setup(q[0], q[1]); a.play(q[2], q[3], 0); a.anim.advance(randf() * 2.0); a.param("livery", Color(.5, .55, .5)); folk.append({"p": a, "r": 0.0, "a": 0.0, "v": q[3], "c": Vector3.ZERO, "say": q[8], "n": randi() % 2})
	if Game.has("tw_cat"): _cat()
	if Game.has("tw_admiral"): bird = Node3D.new(); bird.add_to_group("state"); main.add_child(bird); var b := Mats.prop("fx_raven"); b.scale = Vector3.ONE * .34; bird.add_child(b); for s in [-1, 1]: var w := Mats.prop("fx_wing"); w.name = "w%d" % s; w.scale = Vector3(s, 1, 1) * .34; bird.add_child(w); w.position = Vector3(s * .02, .02, 0)
func _sleep() -> void:
	awake = false; for a in folk: if is_instance_valid(a.p): a.p.queue_free()
	folk = []
	for n in [cat, bird]: if is_instance_valid(n): n.queue_free()
	cat = null; bird = null; main.things = main.things.filter(func(t): return not t.has("cat"))
func _cat() -> void:
	## never in the same place twice
	var L := [[-41, -29.4], [8.6, 23.0], [-32.4, -9.8], [-53, -33], [-3.4, 29.0], [-46.4, 8.4], [-29.5, 13.0]]; var s: int = randi() % L.size(); if s == was: s = (s + 1) % L.size()
	was = s; var p := at(L[s][0], L[s][1]); cat = Mats.prop("town_cat"); cat.add_to_group("state"); main.add_child(cat); cat.global_position = p; cat.rotation.y = randf() * TAU; var t: Dictionary = main.thing(p, 2.4, "Stroke the cat", func(): _purr(), func(): return awake, Color(0, 0, 0, 0)); t["cat"] = 1
func _purr() -> void:
	var p: Player = main.player; p.act("devour" if p.puppet.anim.has_animation("devour") else "raise", 1.4); p.heal(Game.max_hp() * .15); Game.flags["tw_purr"] = int(Game.flags.get("tw_purr", 0)) + 1; Sfx.at("purr", cat.global_position, 2); Game.toast.emit(["It allows it", "It has had enough of that", "It pushes its head into your hand. It does not seem to notice the hand", "It is purring. Several people have stopped to listen"][int(Game.flags.tw_purr) % 4], "soul")

func tune() -> String:
	## three of them used to play
	return "" if not has_("band") or main.fight_hold > 0 or main.player.global_position.distance_to(at(-62, 4)) > 17.0 else ("fair" if Game.has("tw_song") else "softly")

# ------------------------------------------------------------------ the gate
func next_() -> String:
	for k in Parish.VISIT: if not Game.has("tw_v_" + k) and pr >= int(Parish.VISIT[k].at): return k
	return ""
func arrive(k: String) -> void:
	var V: Dictionary = Parish.VISIT[k]; var p := at(-41.5, -14.5); guest = {"id": k, "a": null}
	if V.m != "":
		var a := Puppet.new(); _put(a, at(-46.5, -19.5), .8); a.setup(V.m, V.get("w", "")); a.param("undeath", 1.0 if V.has("ud") else 0.0)
		guest.a = a; a.play("walk", .9, 0); var d := p - a.global_position; a.rotation.y = atan2(d.x, d.z); var tw := a.create_tween(); tw.tween_property(a, "global_position", p, 5.0); tw.tween_callback(func(): a.play("idle", .9, .3))
	else: var n := Mats.prop("town_cat"); n.add_to_group("state"); main.add_child(n); n.global_position = p; guest.a = n
	Sfx.at("bell", p, -6, 1.5); Game.toast.emit("Somebody has come to the gate", "quest")
func meet() -> void:
	if guest.is_empty() or busy: return
	busy = true; var k: String = guest.id; var V: Dictionary = Parish.VISIT[k]; var a: Variant = guest.a; var p: Vector3 = main.player.global_position
	if a is Puppet: var d: Vector3 = p - a.global_position; a.rotation.y = atan2(d.x, d.z); a.play("talk1", .9, .3); main.director.voice(V.v)
	get_tree().paused = true; var c_: int = await main.menu.choose("%s\n\n%s" % [V.n, V.q], V.a.map(func(q): return q[0])); get_tree().paused = false; main.capture(true); Sfx.hush(); var A: Array = V.a[clampi(c_, 0, 1)]; var o: Dictionary = A[2]
	if o.has("souls") and int(o.souls) < -Game.souls and int(o.souls) < 0: Game.toast.emit("You have not got it. He says that he will come back.", "warn"); busy = false; _go(a); guest = {}; Game.flags["tw_next"] = Game.time + 240.0; return
	Game.put("tw_v_" + k, 2 if o.has("stay") else 1); if V.v != "": main.director.voice("%s_%d" % [V.v, c_]); main.hud.subtitle(V.n if k != "cat" else "", A[1], 5.5)
	var u := {}; for q in ["xp", "serve", "flag"]: if o.has(q): u[q] = o[q]
	if o.has("souls") and int(o.souls) < 0: Game.souls += int(o.souls)
	elif o.has("souls"): u["souls"] = o.souls
	main.court._effect(u)
	if o.has("beds"): Game.flags["tw_more"] = int(Game.flags.get("tw_more", 0)) + int(o.beds); Game.toast.emit("+%d beds" % int(o.beds), "quest")
	if o.has("pride"): Game.flags["tw_pride"] = int(Game.flags.get("tw_pride", 0)) + int(o.pride)
	if o.has("item"): Game.give(o.item)
	if o.has("song"): Game.flags["tw_song"] = 1; Game.points += 1; Game.toast.emit("+1 skill point", "soul"); if main.boss_live == "": Sfx.play_music("fair", 2.0)
	if o.has("hp") or o.has("ess"): Game.flags["tw_soup"] = int(Game.flags.get("tw_soup", 0)) | (1 if o.has("hp") else 2); Game.toast.emit("+40 life, for as long as somebody cooks" if o.has("hp") else "+15 essence, for as long as somebody cooks", "soul")
	await get_tree().create_timer(3.2 if not main.director.fast else .1, false).timeout; _go(a); guest = {}; Game.flags["tw_next"] = Game.time + 150.0; busy = false; pr_t = 0.0; if awake and here(): _beds(); _settle(k, o); if k == "cat" and cat == null: _cat()
	Game.changed.emit(); Game.save_game()
func _settle(k: String, o: Dictionary) -> void:
	if not o.has("stay") or not Parish.SETTLED.has(k): return
	_sleep(); _wake()
func _go(a: Variant) -> void:
	if not is_instance_valid(a): return
	if not a is Puppet: a.queue_free(); return
	var p: Vector3 = a.global_position; a.rotation.y = -2.3; a.play("walk", .9, .3); var tw: Tween = a.create_tween(); tw.tween_property(a, "global_position", at(-52.0, -23.0), 7.0); tw.tween_callback(a.queue_free); a.fade("dissolve", 0.0, 1.0, 7.0); if p.distance_to(main.player.global_position) > 60: a.queue_free()

# ------------------------------------------------------------------ each frame
func update(dt: float) -> void:
	if not open_(): return
	think -= dt; talk -= dt; pr_t -= dt; var p: Vector3 = main.player.global_position
	if Game.time > dream: dream = Game.time + DAY; for e in beds(): e["seen"] = int(e.get("seen", 0)) + 1
	if bird and is_instance_valid(bird): _fly(dt)
	for a in folk: if a.r > 0.0 and is_instance_valid(a.p): _walk(a, dt)
	if think > 0: return
	think = 1.0; var near: bool = here() and main.necro.siege.is_empty(); if not awake and near: _wake()
	elif awake and not near: _sleep()
	if pr_t <= 0: pr_t = 5.0; if near and main.fight_hold <= 0 and not main.director.on and main.menu.page == "": _rise(); if beds_.is_empty(): _beds()
	for q in back(): if not q.has("told"): q["told"] = true; Game.toast.emit("They are back:  %s" % Parish.ERRANDS[q.id].h, "quest"); Sfx.ui("bell", -9, 1.3)
	if not near or main.fight_hold > 0 or main.boss_live != "" or main.director.on or not main.necro.siege.is_empty() or busy: return
	if guest.is_empty() and Game.time > float(Game.flags.get("tw_next", 0.0)): var k := next_(); if k != "": arrive(k)
	if talk <= 0 and not Sfx.speaking():
		talk = randf_range(6.0, 11.0); var L := folk.filter(func(a): return is_instance_valid(a.p) and a.p.global_position.distance_to(p) < 9.0); if not L.is_empty(): var a: Dictionary = L.pick_random(); main.hud.shout(a.p, a.say[a.n % a.say.size()]); a.n += 1
func _walk(a: Dictionary, dt: float) -> void:
	a.a += a.v * 1.15 / a.r * dt; var q: Vector2 = main.world.push(Vector2(a.c.x + sin(a.a) * a.r, a.c.z + cos(a.a) * a.r), .4); var n: Vector3 = main.world.at(q.x, q.y); var v := n - (a.p.global_position as Vector3); v.y = 0; if v.length() > .003: a.p.rotation.y = lerp_angle(a.p.rotation.y, atan2(v.x, v.z), 1.0 - exp(-dt * 4.0))
	a.p.global_position = n
func _fly(_dt: float) -> void:
	## he was always cross
	var t := Time.get_ticks_msec() * .001; var o := at(-40, -8); var q := o + Vector3(sin(t * .7) * 11.0 + sin(t * 1.9) * 3.0, 4.0 + sin(t * 1.3) * 1.4, cos(t * .83) * 9.0); var v := q - bird.global_position; bird.global_position = q; if v.length() > .01 and v.length() < 5.0: bird.look_at(q + v, Vector3.UP, true)
	for s in [-1, 1]: var w := bird.get_node_or_null("w%d" % s) as Node3D; if w: w.rotation.z = s * sin(t * 26.0) * .8
func markers() -> Array:
	var o := []; if not guest.is_empty(): o.append({"pos": at(-41.5, -14.5), "col": Color(1, .85, .5), "s": 7.0})
	if not back().is_empty() and here(): o.append({"pos": at(-41.0, -31.5), "col": Color(.6, .9, .8), "s": 7.0})
	return o
