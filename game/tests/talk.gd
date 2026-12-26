extends Node
# every written line has a voice; lieutenants speak each line once; servants murmur
var main: Node; var bad := 0
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func _ready():
	main.director.fast = true; await main.begin(true); var L: Life = main.life; var p: Player = Game.player; var miss := []
	for k in Sfx.lines: if not Ahead.index.has("vo/" + k) and not ResourceLoader.exists("res://assets/audio/vo/%s.ogg" % k): miss.append(k)
	ok(miss.is_empty(), "%d lines, all voiced %s" % [Sfx.lines.size(), miss]); main.director.fast = false; Game.step = 6; Game.level = 20; var said := {}
	for l in ["hale", "elowen", "bram", "ysolde", "cassian", "tobias"]:
		Game.lts = ["d_" + l]; Game.lt_on = ["d_" + l]; Field.muster(p.global_position); await get_tree().process_frame
		for r in ["start", "stones", "college", "plaza"]:
			p.global_position = main.world.ground(main.where(r)); for u in Field.allies(): u.global_position = p.global_position + Vector3(2, 0, 0)
			for i in 4: Sfx.hush(); main.fight_hold = 0; L._banter()
	for k in Game.flags: if (k as String).begins_with("bt_"): said[k] = 1
	ok(said.size() == 18, "%d of 18 lieutenant lines heard, each once" % said.size()); Game.lt_on = []; Game.roster = [{"kind": "zombie", "src": "woman", "name": "Tilda Marsh", "epi": "was the eldest of seven", "lv": 0, "kills": 0, "id": 1}]; Field.muster(p.global_position); await get_tree().process_frame; var heard := {}
	for i in 60:
		main.fight_hold = 0; L._murmur()
		for q in Field.allies()[0].get_children(): if q is Label3D and q.text != "": heard[q.text] = 1
	ok(heard.size() >= 9 and heard.keys().any(func(x): return x.contains("Tilda")), "the dead murmur: " + " ".join(heard.keys())); print("RESULT failures: ", bad); get_tree().quit()
