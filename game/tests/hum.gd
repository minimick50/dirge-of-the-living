extends Node
## What can be heard of the fountains, fires, mills, waystones and hives, and of the lake; and that nobody goes on hearing them after leaving
var main: Node; var bad := 0
func ok(c: bool, t: String) -> void: print("ok    " if c else "FAIL  ", t); bad += int(not c)
func heard() -> Dictionary:
	var D := {}; for k in main.hum.on: if main.hum.on[k].want: D[k[0]] = D.get(k[0], 0) + 1
	return D
func stand(p: Vector3) -> void: main.hum.listen(p + Vector3.UP * 1.7)
func _ready() -> void:
	get_viewport().disable_3d = true; main.director.fast = true; await main.begin(true); var p: Player = Game.player; p.invuln = 1e9; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9
	var W: World = main.world; main.hum.set_process(false)
	for q in [["fountain", "water", 6.0], ["campfire", "fire", 4.0], ["brazier", "fire", 4.0], ["windmill", "mill", 12.0], ["waystone", "stone", 4.0]]:
		var n := 0; for t: Transform3D in W.spots[q[0]]: stand(t.origin + Vector3(q[2], 0, 0)); n += int(heard().get(q[1], 0) > 0)
		ok(n == W.spots[q[0]].size(), "%s: heard beside %d of %d" % [q[0], n, W.spots[q[0]].size()])
	var j: Dictionary = W.info.jetties[0]; var J := W.at(j.x, j.z); stand(J); ok(heard().get("shore", 0) == 1, "the lake is heard from the jetty"); var far: Vector3 = main.where("start"); stand(far); ok(not heard().has("shore") and not heard().has("water"), "and not from the Paupers' Field, where there is %s" % heard())
	stand((W.spots.windmill[0] as Transform3D).origin + Vector3(300, 0, 300)); main.hum.set_process(true); main.hum.think = 99; for i in 60: await get_tree().process_frame
	ok(main.hum.on.is_empty(), "far away from all of it there is nothing left playing"); main.hum.think = 0; ok(main.hum.on.size() < 12, "never more than a dozen at once")
	for v in [0, 1]:  # the forge and the fire of a village; the hives
		var c: Vector3 = main.village.mid(v); p.global_position = W.ground(c + Vector3(0, 0, 45)); for i in 12: await get_tree().process_frame
		for q in Census.THINGS[v]: if q[0] in Census.STOOD[v] and Hum.THINGS.has(q[1]): var t: Transform3D = main.village.was[v].S[q[0]][0]; stand(t.origin + Vector3(2, 0, 0)); ok(heard().has(Hum.THINGS[q[1]]), "village %d: %s" % [v, q[1]])
	# how loud it comes out, on its own and against the sound of the land itself
	var bus := AudioServer.get_bus_index("Sfx"); var rec := AudioEffectCapture.new(); rec.buffer_length = 4.0; AudioServer.add_bus_effect(bus, rec); var cam := Camera3D.new(); add_child(cam); cam.current = true; p.control = false; main.life.process_mode = Node.PROCESS_MODE_DISABLED; main.village.process_mode = Node.PROCESS_MODE_DISABLED; main.wild.process_mode = Node.PROCESS_MODE_DISABLED
	for q in [["fountain", 7.0], ["fountain", 25.0], ["campfire", 4.0], ["windmill", 14.0], ["waystone", 4.0], ["", 0.0]]:
		var o: Vector3 = (W.spots[q[0]][0] as Transform3D).origin if q[0] != "" else J; p.global_position = W.ground(o + Vector3(q[1], 0, 0)); cam.global_position = p.global_position + Vector3.UP * 2; cam.look_at(o + Vector3(0, 2.01, .01)); for i in 6: await get_tree().process_frame
		main.mood(); Field.process_mode = Node.PROCESS_MODE_DISABLED; p.process_mode = Node.PROCESS_MODE_DISABLED
		var L := []
		for on in [true, false]:
			Field.process_mode = Node.PROCESS_MODE_DISABLED; p.process_mode = Node.PROCESS_MODE_DISABLED
			main.hum.set_process(on); if not on: for k in main.hum.on.keys(): main.hum.on[k].a.queue_free(); main.hum.on.erase(k)
			var t0 := Time.get_ticks_msec(); while Time.get_ticks_msec() - t0 < 4200: await get_tree().process_frame
			rec.clear_buffer(); t0 = Time.get_ticks_msec(); while Time.get_ticks_msec() - t0 < 2500: await get_tree().process_frame
			var B := rec.get_buffer(rec.get_frames_available()); var s := 0.0; for z in B: s += z.length_squared() * .5
			L.append(linear_to_db(sqrt(s / maxf(1, B.size())) + 1e-6))
		main.hum.set_process(true); print("      %-9s from %2d m: with it %.1f dB, without %.1f dB" % [q[0] if q[0] != "" else "the lake", q[1], L[0], L[1]])
	# underground: its fires, and none of the weather
	Field.process_mode = Node.PROCESS_MODE_INHERIT; for n in [p, main.life, main.village, main.wild]: n.process_mode = Node.PROCESS_MODE_PAUSABLE
	cam.queue_free(); await main.deep.enter("cellar", 0); for i in 30: await get_tree().process_frame
	var below := Time.get_ticks_msec()
	for i in 400:
		main.atmos.now.rain = 1.0; main.atmos.now.bolt = 1.0; main.wild.bolt_t = minf(main.wild.bolt_t, .1); main.wild.ft = minf(main.wild.ft, .1); await get_tree().process_frame
	ok(not Sfx.loops.has("rain"), "no rain is heard underground"); var L := []; for a in get_tree().root.find_children("*", "AudioStreamPlayer", true, false) + get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false): if a.playing and a.bus == "Sfx": L.append(Sfx.cache.find_key(a.stream))
	print("      underground there is ", L, " and rain ", main.atmos.now.rain); ok(Sfx.last.get("crows", 0) < below, "and no birds")
	for q: String in main.deep.heard: var h: Vector3 = main.deep.heard[q][0].origin; stand(h + Vector3(1.5, 0, 0)); ok(heard().has(Hum.THINGS[q]), "underground: " + q)
	print("RESULT failures: ", bad); get_tree().quit()
