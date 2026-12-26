extends Node
# many moving sounds, busy processor cores, and frames far shorter than a mixing step: the old engine reads freed memory here and dies
var main: Node; var n := 0; var busy := true
func _spin() -> void: while busy: for i in 2000: sqrt(float(i))
func _ready():
	var cam := Camera3D.new(); add_child(cam); cam.make_current(); var s: Array = []; Engine.max_fps = 0; Engine.physics_ticks_per_second = 2000; Engine.max_physics_steps_per_frame = 1
	main.set_process(false); var th := []; for i in int(main.auto.get("spin", "6")): var t := Thread.new(); t.start(_spin); th.append(t)
	for i in int(main.auto.get("sounds", "160")):
		var a := AudioStreamPlayer3D.new(); var st: AudioStream = Sfx.stream("amb_wind"); (st as AudioStreamOggVorbis).loop = true; a.stream = st; a.bus = "Sfx"; a.max_distance = 70; var hold: Node3D = s[0] if i > 0 else null
		if hold: hold.add_child(a); a.position = Vector3(randf_range(-9, 9), 0, randf_range(-9, 9))
		else: add_child(a)
		a.play(randf() * 3); s.append(a)
	var t0 := Time.get_ticks_msec(); var secs := float(main.auto.get("secs", "40"))
	while Time.get_ticks_msec() - t0 < secs * 1000:
		s[0].position = Vector3(randf_range(-20, 20), 0, randf_range(-20, 20))
		n += 1; await get_tree().process_frame
	busy = false; for t in th: t.wait_to_finish()
	print("SOUND survived ", n, " frames in ", secs, " s"); get_tree().quit()
