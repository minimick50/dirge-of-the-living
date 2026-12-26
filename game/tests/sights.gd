extends Node
# the roadside scenes and signposts: reachable ground, a story each, paid once, saved
var main: Node; var bad := 0
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func _ready():
	main.director.fast = true; await main.begin(true); var w: World = main.world; var L: Life = main.life; Game.points = 0; var pts := 0; var texts := {}; var wrong := []
	for i in w.info.sights.size():
		var s: Dictionary = w.info.sights[i]; var t: Array = main.things.filter(func(q): return q.text is String and q.text == "Look closer" and Vector2(q.pos.x - s.x, q.pos.z - s.z).length() < .01)
		if t.size() != 1 or not Data.SIGHTS.has(s.k) or w.grad(s.x, s.z).length() > .7 or w.h(s.x, s.z) < 1: wrong.append([i, s.k]); continue
		var q := w.push(Vector2(s.x, s.z), .45); if q.distance_to(Vector2(s.x, s.z)) > 2.6: wrong.append([i, s.k, "blocked"])
		var u := Game.souls; t[0].call.call(); if Game.souls <= u or t[0].on.call(): wrong.append([i, "pay"])
		texts[Data.SIGHTS[s.k][int(s.n) % Data.SIGHTS[s.k].size()]] = 1
	ok(wrong.is_empty(), "%d scenes in place and readable %s" % [w.info.sights.size(), wrong]); ok(texts.size() == w.info.sights.size(), "no story is told twice: %d different" % texts.size()); ok(L.seen() == w.info.sights.size() and Game.points >= 3, "all noticed, %d skill points" % Game.points)
	var signs := main.get_children().filter(func(n): return n is Label3D); ok(signs.size() == w.info.signs.size() * 2, "%d signposts, lettered on both sides" % w.info.signs.size()); Game.save_game(); Game.load_game(); ok(L.seen() == w.info.sights.size(), "saved"); print("RESULT failures: ", bad); get_tree().quit()
