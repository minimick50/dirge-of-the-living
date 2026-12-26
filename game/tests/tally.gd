extends Node
# test=tally : the numbers over a crowd in a fight. None may lie on another, and what they say is what was done
var main: Node; var bad := 0
func ok(c: bool, t: String) -> void: print("  ok   " if c else "  FAIL ", t); bad += 0 if c else 1
func _ready():
	main.director.fast = true; await main.begin(true); main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; var p: Player = Game.player; p.invuln = 1e9; p.control = true; var c: Vector3 = main.world.ground(main.where("start")); p.global_position = c; p.yaw = 0.0; p.pitch = -.12; for i in 30: await get_tree().process_frame
	var L: Array = []; for i in 9: var u := Field.spawn("guard", main.world.ground(c + Vector3((i % 3 - 1) * 1.1, 0, -5.0 - (i / 3) * 1.2)), Data.HUMAN, 20); u.awake = false; u.root_t = 1e9; u.hp = 1e6; u.mhp = 1e6; L.append(u)
	var pairs := 0; var seen := 0; var most := 0; var was: float = L[0].hp; var gap := 0.0
	for f in 240:
		for u in L: if randf() < .35: u.take(randf_range(8, 30), p if randf() < .3 else main, {"crit": randf() < .2})
		await get_tree().process_frame; if f % 6: continue
		var Q: Array = []; for q in Fx.tallies.values(): if is_instance_valid(q.l) and q.l.modulate.a > .5: Q.append([p.cam.unproject_position(q.l.global_position), q.l.text.length() * (9.0 if q.l.pixel_size < .0045 else 13.0)])
		seen += Q.size(); most = maxi(most, Q.size())
		for i in Q.size(): for j in range(i + 1, Q.size()): if absf(Q[i][0].x - Q[j][0].x) < (Q[i][1] + Q[j][1]) * .5 and absf(Q[i][0].y - Q[j][0].y) < 15.0: pairs += 1
	print("  numbers seen %d, at most %d at once, pairs lying on each other %d" % [seen, most, pairs]); ok(seen > 200, "there are numbers over the fight"); ok(pairs < seen * .12, "they hardly ever lie on one another (%.0f in a hundred)" % (100.0 * pairs / maxi(1, seen)))
	for i in 60: await get_tree().process_frame
	Fx.tallies.clear(); was = L[4].hp; for i in 5: L[4].take(10.4, p, {}); await get_tree().process_frame
	var one: Array = Fx.tallies.keys().filter(func(k): return (k as String).begins_with(str(L[4].get_instance_id()))); ok(one.size() == 1, "five blows of yours in a row are one number"); var says := int(Fx.tallies[one[0]].l.text) if one.size() else 0; ok(absf(says - (was - L[4].hp)) < 1.01, "and it says what they did together (%d, %.1f)" % [says, was - L[4].hp])
	for i in 110: await get_tree().process_frame
	ok(Fx.tallies.is_empty(), "all of them go away again")
	# a level gained while somebody has the stage waits its turn, and three at once are one occasion
	var H: Hud = main.hud; H.title_n.text = ""; main.director.on = true; Game.gain(Data.need(Game.level) + Data.need(Game.level + 1) + Data.need(Game.level + 2)); var lv := Game.level
	for i in 60: await get_tree().process_frame
	ok(H.title_n.text == "", "nobody mentions a level in the middle of a scene"); main.director.on = false
	for i in 30: await get_tree().process_frame
	ok(H.title_n.text == "Level %d" % lv and not Game.player.rising, "and afterwards it is said once: " + H.title_n.text)
	for k in ["Ann", "Bob", "Cat"]: H.several("x", k, "%s has gone", "%s have each gone")
	var W := H.toasts.get_children().map(func(l): return l.text); ok("Ann, Bob and 1 more have each gone" in W and not "Bob has gone" in W, "the same news three times over is one line: %s" % [W])
	H.banner("Somewhere"); for i in 40: await get_tree().process_frame
	ok(H.title_box.modulate.a > .9, "a title is up"); main.director.open(); for i in 16: await get_tree().process_frame
	ok(H.title_box.modulate.a < .05, "and goes when a scene begins"); main.director.close(false)
	print("TALLY %s" % ("failures 0" if bad == 0 else "failures %d" % bad)); get_tree().quit()
