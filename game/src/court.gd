class_name Court extends Node
## Two kinds of justice, on two shores: seven people who were hanged for being you, and whoever still writes to a dead queen

var main: Node; var bits: Array = []; var busy := false

func S() -> Shore: return main.shore
func place() -> void:
	busy = false; for m in bits: if is_instance_valid(m): m.queue_free()
	bits = []; _yard()
	main.thing(S().spot("kings", -3.4, -9.4), 3.2, func(): return "Hear the petitions" if ready_() else "Listen", hear, func(): return S().done("kings") and not busy, Color(1, .85, .5))

# ------------------------------------------------------------------ Sawyer's End: who said so
func guilty() -> int:
	## not the same one every time you are born
	if not Game.flags.has("liar"): Game.flags["liar"] = randi() % 3
	return int(Game.flags.liar)
func case_open() -> bool: return S().done("sawyer") and not Game.has("case_done")
func clues() -> int: return range(5).filter(func(i): return Game.has("clue%d" % i)).size()
func _yard() -> void:
	if not S().done("sawyer") or Game.has("case_done"): return
	var P := [[2.6, 17.6], [5.4, 19.4], [8.4, 17.4]]; var f := Mats.prop("campfire"); f.add_to_group("state"); main.add_child(f); f.global_position = S().spot("sawyer", 5.4, 16.6); bits.append(f); var fl := OmniLight3D.new(); fl.light_color = Color(1, .6, .3); fl.light_energy = 2.2; fl.omni_range = 9; f.add_child(fl); fl.position.y = 1.0
	for i in 3:
		var q: Array = Data.WITNESS[i]; var a := Puppet.new(); a.add_to_group("state"); main.add_child(a); a.setup(q[1]); var p := S().spot("sawyer", P[i][0], P[i][1]); a.global_position = p; var o := f.global_position; a.rotation.y = atan2(o.x - p.x, o.z - p.z); a.play("idle", randf_range(.8, 1.0), 0); bits.append(a); a.set_meta("who", i)
		main.thing(p, 2.6, "Ask %s" % q[0], _ask.bind(a, q[3]), func(): return case_open() and not busy, Color(1, .85, .5))
	var C := [[-8, 8], [8, -16], [1, -4], [3, 12], [-11, -12]]
	for i in 5:
		var p := S().spot("sawyer", C[i][0], C[i][1]); if Game.has("clue%d" % i): continue
		var m := Mats.prop("note"); m.add_to_group("state"); main.add_child(m); m.global_position = p + Vector3(0, .02, 0); m.rotation.y = i * 1.3; bits.append(m); var gl := OmniLight3D.new(); gl.light_color = Color(1, .85, .5); gl.light_energy = .8; gl.omni_range = 3; m.add_child(gl); gl.position.y = .5
		main.thing(p, 2.4, "Look at %s" % Data.CLUES[i][0], func(): _clue(i, m), func(): return case_open() and not Game.has("clue%d" % i) and not busy, Color(1, .85, .5))
	main.thing(S().spot("sawyer", 5.4, 14.6), 2.6, func(): return "Say which of them it was" if clues() >= 3 else "Say which of them it was   (you have looked at %d of 5 things)" % clues(), func(): accuse(), func(): return case_open() and not busy, Color(1, .6, .4))
func _ask(a: Puppet, l: String) -> void:
	main.director.voice(l); if is_instance_valid(a): a.play("talk1", .9, .3)
func _clue(i: int, m: Node3D) -> void:
	if is_instance_valid(m): m.queue_free()
	Game.put("clue%d" % i); var q: Array = Data.CLUES[i]; var t: String = q[1] if q[2].is_empty() else q[1] % q[2][guilty()]; Sfx.ui("page"); main.menu.leaf((q[0] as String).capitalize(), t); Game.gain(20 + 6 * Game.level); if not Game.has("ca_said"): Game.put("ca_said"); main.director.voice("iq1")
	if clues() == 5: Game.toast.emit("That is everything there is to look at", "quest")
func accuse() -> void:
	busy = true; get_tree().paused = true; var c: int = await main.menu.choose("Seven people were hanged because somebody gave the Reeve their names, at two crowns each.   Which of these was it?", Data.WITNESS.map(func(q): return "%s, %s" % [q[0], q[2]]) + ["I am still thinking"]); get_tree().paused = false; main.capture(true); if c >= 3: busy = false; return
	var right := c == guilty(); var a: Puppet = null; for b in bits: if is_instance_valid(b) and b.has_meta("who") and b.get_meta("who") == c: a = b
	Game.put("case_done", 1 if right else 2); await main.director.say_("iq2"); if is_instance_valid(a): a.play("talk_angry", 1.0, .3)
	if right: await main.director.say_(Data.WITNESS[c][4])
	else: await main.director.say_(Data.WITNESS[c][5])
	var p: Vector3 = a.global_position if is_instance_valid(a) else S().spot("sawyer", 5.4, 18); Sfx.at("banshee", p, -2); for i in 7: var g := i / 7.0 * TAU; Fx.apparition(main.world.ground(p + Vector3(sin(g), 0, cos(g)) * 3.0) + Vector3.UP * 1.6, g, 2.2, Fx.SOUL if right else Color(.6, .65, .7), 2.0)
	await get_tree().create_timer(1.6, false).timeout; if is_instance_valid(a): a.play("death_front", 1.0, .1, true)
	if right:
		await main.director.say_("iq3"); Game.give("st14"); Game.points += 1; Game.toast.emit("+1 skill point", "soul"); var n := 0
		for e in Game.roster: if Data.HANGED.any(func(h): return h[0] == e.name): e["seen"] = int(e.get("seen", 0)) + 16; n += 1
		for u in Field.allies(): if Data.HANGED.any(func(h): return h[0] == u.entry.get("name", "")): u.credit(0)
		if n > 0: Game.toast.emit("%d of the seven are here to see it, and stand a little straighter" % n, "soul")
	else: await main.director.say_("iq4"); Game.souls += 60 * Game.level; Game.toast.emit("One of the others has gone, and has taken the good horse.   +%d souls" % (60 * Game.level), "warn")
	main.shore.after("sawyer", 1 if right else 2); Game.gain(int(Data.need(Game.level) * (.4 if right else .15))); await get_tree().create_timer(1.6, false).timeout; await main.hud.fade(1, .5).finished; place_again(); main.hud.fade(0, .8); busy = false; Game.changed.emit(); Game.save_game()
func place_again() -> void:
	for m in bits: if is_instance_valid(m): m.queue_free()
	bits = []

# ------------------------------------------------------------------ the Kings' Rest: she still opens everything
func heard() -> int: return int(Game.flags.get("pleas", 0))
func ready_() -> bool: return heard() < Data.PLEAS.size() and Game.time > float(Game.flags.get("court_at", -1.0))
func hear() -> void:
	if ready_(): sit()
	else: listen()
func listen() -> void: Game.flags["petition"] = int(Game.flags.get("petition", -1)) + 1; main.hud.subtitle("Queen Rosamund", Data.PETITIONS[int(Game.flags.petition) % Data.PETITIONS.size()], 7.0)
func mercy() -> int: return int(Game.flags.get("just", 0))
func sit() -> void:
	if busy: return
	busy = true; if not Game.has("co_met"): Game.put("co_met"); await main.director.say_("co1")
	for k in 3:
		if heard() >= Data.PLEAS.size(): break
		var q: Array = Data.PLEAS[heard()]; var c: int = await main.menu.plea(q); var r: Array = q[2 + c]; Game.flags["pleas"] = heard() + 1; Game.flags["just"] = mercy() + int(r[2]); main.menu.close(); _effect(r[3]); main.hud.subtitle("Queen Rosamund", r[1], 5.0); Sfx.ui("page", -4); await get_tree().create_timer(4.4 if not main.director.fast else .1, false).timeout
	Game.flags["court_at"] = Game.time + 300.0; busy = false
	if heard() >= Data.PLEAS.size() and not Game.has("court_done"):
		Game.put("court_done", 1 if mercy() >= 0 else 2); main.shore.after("kings", 1 if mercy() >= 0 else 2); await main.director.say_("co2" if mercy() >= 0 else "co3"); Game.give("ch29" if mercy() >= 0 else "ch30"); Game.points += 1; Game.toast.emit("+1 skill point", "soul")
	else: Game.toast.emit("That is all for today.   %d more to come" % (Data.PLEAS.size() - heard()), "quest")
	Game.changed.emit(); Game.save_game()
func _effect(d: Dictionary) -> void:
	for k in d:
		match k:
			"souls": var n := int(d[k]) * (10 + Game.level); n = maxi(n, -Game.souls); Game.souls += n; Game.toast.emit("%+d souls" % n, "soul" if n > 0 else "warn")
			"xp": Game.gain(int(d[k]) * (10 + Game.level))
			"serve":
				if Game.used() < Game.command(): var v: Array = d[k]; var e := {"kind": v[0], "src": v[3], "name": v[1], "epi": v[2], "lv": 0, "kills": 10, "id": Game.next_id}; Game.next_id += 1; Game.roster.append(e); Field.conscript(e, main.player.global_position + Vector3(2, 0, 1)); Game.raised += 1; Game.toast.emit("%s is waiting outside" % v[1], "soul")
				else: Game.souls += 200; Game.toast.emit("+200 souls", "soul")
			"flag": Game.put(d[k])
	Game.changed.emit()
