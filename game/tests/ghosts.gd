extends Node
# the six restless dead: placed on open ground, both answers work, rewards given, saved
var main: Node; var bad := 0
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func _ready():
	main.director.fast = true; await main.begin(true); var L: Life = main.life; var w: World = main.world; var p: Player = Game.player; Game.step = 5; Game.level = 10; main.state = "test"
	for k in Sfx.lines: if k.begins_with("rl") and not Ahead.index.has("vo/" + k) and not ResourceLoader.exists("res://assets/audio/vo/%s.ogg" % k): ok(false, "voice line missing: " + k)
	for pass_ in 2:
		for i in 6: Game.flags.erase("rest%d" % i)
		main.things = main.things.filter(func(t): return not (t.text is String and t.text.begins_with("Speak with the restless"))); L.place_ghosts(); Game.roster.clear(); main.auto["end"] = str(pass_); var pts := Game.points
		for i in 6:
			var q: Array = Data.RESTLESS[i]; var at: Vector3 = main.where(q[4]) + q[5]; p.global_position = w.ground(at + Vector3(2, 0, 2)); L.think = 0; L.update(.01); var t: Dictionary = main.nearest_thing(p.global_position); var g: Puppet = L.ghosts[i]; var land: int = w.region_at(g.global_position.x, g.global_position.z)
			ok(not t.is_empty() and t.text == "Speak with the restless dead" and g.visible and land == q[6] and w.h(g.global_position.x, g.global_position.z) > .3, "%s stands in land %d, moved %.1f m, prompt shows" % [q[0], land, Vector2(g.global_position.x - at.x, g.global_position.z - at.z).length()]) if pass_ == 0 else null
			t.call.call(); var tt := 0.0
			while tt < 9 and (not Game.has("rest%d" % i) or main.director.on): await get_tree().process_frame; tt += get_process_delta_time()
			ok(int(Game.flags.get("rest%d" % i, 0)) == pass_ + 1 and p.control and not L.ghosts.has(i), "%s answered %s" % [q[0], ["kindly", "cruelly"][pass_]])
		if pass_ == 0: ok(Game.points >= pts + 6 and "re9" in Game.bag and Game.roster.is_empty(), "mercy: +%d skill points and Six Empty Lanterns" % (Game.points - pts))
		else: ok(Game.roster.size() == 6 and Game.used() == 0 and Field.allies().all(func(u): return u.trait_ != "" and u.plate != null), "binding: six named servants who cost no command: " + ", ".join(Field.allies().map(func(u): return "%s (%s, hp %d)" % [u.entry.name, u.def.n, u.mhp])))
	Game.save_game(); Game.load_game(); ok(Game.roster.size() == 6 and Game.used() == 0, "saved and loaded"); Field.muster(p.global_position); main.menu.book("journal"); await get_tree().process_frame; main.menu.book("horde"); await get_tree().process_frame; main.menu.close(); print("RESULT failures: ", bad); get_tree().quit()
