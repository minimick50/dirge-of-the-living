extends Node
## Sound: effects, voice lines, layered music.

var cache := {}; var music: Array[AudioStreamPlayer] = []; var cur := ""; var voice: AudioStreamPlayer; var loops := {}
var fades := {}; var duck := 0.0; var bark_t := 0.0; var last := {}; var lines := {}
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in ["Music", "Sfx", "Voice", "Hall"]: AudioServer.add_bus(); var i := AudioServer.bus_count - 1; AudioServer.set_bus_name(i, b); AudioServer.set_bus_send(i, "Master")
	var rv := AudioEffectReverb.new(); rv.room_size = .75; rv.wet = .28; rv.damping = .5; AudioServer.add_bus_effect(AudioServer.get_bus_index("Hall"), rv); AudioServer.set_bus_send(AudioServer.get_bus_index("Hall"), "Voice"); var lim := AudioEffectHardLimiter.new(); AudioServer.add_bus_effect(0, lim)
	for i in 2: var p := AudioStreamPlayer.new(); p.bus = "Music"; p.volume_db = -80; add_child(p); music.append(p)
	voice = AudioStreamPlayer.new(); voice.bus = "Voice"; add_child(voice); var amp := AudioEffectAmplify.new(); amp.volume_db = 2.5; AudioServer.add_bus_effect(AudioServer.get_bus_index("Voice"), amp); volumes()
	if FileAccess.file_exists("res://data/lines.json"): lines = JSON.parse_string(FileAccess.get_file_as_string("res://data/lines.json"))
func volumes() -> void: for b in Settings.vol: AudioServer.set_bus_volume_db(AudioServer.get_bus_index(b), linear_to_db(maxf(Settings.vol[b], .0001)))
func stream(n: String) -> AudioStream:
	if cache.has(n): return cache[n]
	if Ahead.on: cache[n] = (Ahead.take(n) if Ahead.jobs.has(n) else Ahead.sound(n)) if Ahead.index.has(n) else null
	else: cache[n] = load("res://assets/audio/%s.ogg" % n) if ResourceLoader.exists("res://assets/audio/%s.ogg" % n) else null
	return cache[n]
func at(n: String, p: Vector3, db := 0.0, pitch := 1.0) -> void:
	var s := stream(n); if s == null: return
	var now := Time.get_ticks_msec(); if now - last.get(n, -999) < 45: return
	var cam := get_viewport().get_camera_3d(); if cam and cam.global_position.distance_to(p) > 60: return
	last[n] = now; var a := AudioStreamPlayer3D.new(); a.stream = s; a.bus = "Sfx"; a.volume_db = db; a.pitch_scale = pitch * randf_range(.92, 1.08); a.unit_size = 9.0; a.max_distance = 70; a.attenuation_filter_cutoff_hz = 9000; Fx.where().add_child(a); a.global_position = p; a.finished.connect(a.queue_free); a.play()
func ui(n: String, db := 0.0, pitch := 1.0) -> void:
	var s := stream(n); if s == null: return
	var a := AudioStreamPlayer.new(); a.stream = s; a.bus = "Sfx"; a.volume_db = db; a.pitch_scale = pitch; add_child(a); a.finished.connect(a.queue_free); a.play()
func play_music(n: String, fade := 2.5) -> void:
	if n == cur: return
	fade_ = fade; cur = n; var o := music[0]; music.reverse(); var p := music[0]
	for q in [o, p]: if fades.has(q) and fades[q].is_valid(): fades[q].kill()
	var tw := create_tween(); fades[o] = tw; tw.tween_property(o, "volume_db", -60.0, fade); tw.tween_callback(o.stop)
	p.stop(); coming = n; if n != "": _begin()
var coming := ""; var fade_ := 2.5
func _begin() -> void:
	## a piece of music takes a moment to unpack, somewhere out of the way, and starts as soon as it can
	var k := "mus_" + coming; if Ahead.on and not cache.has(k) and Ahead.index.has(k): Ahead.task(k, Ahead.sound.bind(k)); if not Ahead.ready(k): return
	coming = ""; var s := stream(k); var p := music[0]; if s == null: return
	if s is AudioStreamOggVorbis: s.loop = true
	p.stream = s; p.volume_db = -40; p.play(); var tu := create_tween(); fades[p] = tu; tu.tween_property(p, "volume_db", 0.0, fade_ * .7)
func _process(dt: float) -> void:
	Ahead.tick(); if coming != "": _begin()
	if waiting != "" and Ahead.ready(waiting): voice.stream = stream(waiting); waiting = ""; voice.play()
	## the music leans back whenever somebody speaks
	duck = move_toward(duck, -9.0 if speaking() else 0.0, dt * (30.0 if speaking() else 9.0)); AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(Settings.vol["Music"], .0001)) + duck)
func say(id: String) -> float:
	## plays a spoken line and returns its length. In a finished build it is unpacked first, out of the way, which takes a frame or so
	var n := "vo/" + id; if Ahead.on and Ahead.index.has(n) and not cache.has(n): hush(); Ahead.task(n, Ahead.sound.bind(n)); waiting = n; return Ahead.index[n][3]
	var s := stream(n); if s == null: return 0.0
	hush(); voice.stream = s; voice.play(); return s.get_length()
var waiting := ""
func speaking() -> bool: return voice.playing or waiting != ""
func hush() -> void: waiting = ""; voice.stop()
func bark(u: Node3D) -> void:
	if Time.get_ticks_msec() < bark_t: return
	bark_t = Time.get_ticks_msec() + 7000; var f: bool = u.def.m in Data.WOMEN; if u.puppet.is_hound:
		if u.kind != "rat": at("growl", u.global_position, -4, 1.0 if u.tall < 1.4 else .6)
		return
	var n := "vo/bark_%s%d" % ["f" if f else "m", randi() % (4 if f else 8)]; at(n, u.global_position, 2)
	if Game.hud and lines.has(n.trim_prefix("vo/")): Game.hud.shout(u, lines[n.trim_prefix("vo/")].text)
func ambience(n: String, on: bool) -> void:
	if on == loops.has(n): return
	if on: var s := stream("amb_" + n); if s == null: return
	if on: var a := AudioStreamPlayer.new(); var s := stream("amb_" + n); (s as AudioStreamOggVorbis).loop = true; a.stream = s; a.bus = "Sfx"; a.volume_db = -50; add_child(a); a.play(); create_tween().tween_property(a, "volume_db", -9.0, 3.0); loops[n] = a
	else: var a: AudioStreamPlayer = loops[n]; loops.erase(n); var tw := create_tween(); tw.tween_property(a, "volume_db", -60.0, 3.0); tw.tween_callback(a.queue_free)
