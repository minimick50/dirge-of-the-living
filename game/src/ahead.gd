class_name Ahead
## Fetches what the game is going to want, on whichever parts of the processor are doing nothing. A finished build is packed very small,
## and takes a moment to unpack; this is where that moment goes. The editor reads the original files, and none of this happens there.

const PACK := 5 as FileAccess.CompressionMode; const EARLY := 6 as FileAccess.CompressionMode; const TEX := ["stone_a", "stone_n", "grass_a", "grass_n", "dirt_a", "dirt_n", "rock_a", "rock_n", "snow_a", "snow_n", "ash_a", "ash_n", "cobble_a", "cobble_n", "bark_a", "bark_n", "leaf", "needle", "needle_snow", "planks_a", "planks_n", "plaster_a", "plaster_n", "thatch_a", "thatch_n", "hay_a", "hay_n", "shingle_a", "shingle_n", "marble_a", "marble_n", "metal_n", "bone_n", "cloth_n", "fur_n", "quilt_n", "mail_n", "locks", "wool_n", "veins_m", "cracks_m", "leather_n", "skin_n", "skin_m"]
static var on := false; static var jobs := {}; static var got := {}; static var lock := Mutex.new(); static var index := {}; static var base := 0; static var first: PackedStringArray = []; static var later: Array[String] = []; static var kept: Array[Resource] = []; static var busy := ""; static var settled := false
static func start() -> void:
	## the very first thing that happens
	on = FileAccess.file_exists("res://data/sound.bod"); if not on: return
	var f := FileAccess.open("res://data/sound.bod", FileAccess.READ); var raw := f.get_32(); var n := f.get_32(); base = 8 + n
	for l in f.get_buffer(n).decompress(raw, FileAccess.COMPRESSION_ZSTD).get_string_from_utf8().split("\n", false): var q := l.split(" "); index[q[0]] = [int(q[1]), int(q[2]), int(q[3]), float(q[4])]
	for t in TEX: if FileAccess.file_exists("res://assets/tex/%s.bc7" % t): task("tex/" + t, picture.bind(t))
	task("mus_title", sound.bind("mus_title")); first = FileAccess.get_file_as_string("res://data/ahead.txt").split("\n", false)
	for p in first: task(p, model.bind(p), false)
static func task(k: String, f: Callable, soon := true) -> void:
	## does it somewhere else, and keeps what comes of it until somebody wants it
	if jobs.has(k): return
	jobs[k] = WorkerThreadPool.add_task(func(): var r: Variant = f.call(); lock.lock(); got[k] = r; lock.unlock(), soon, k)
static func ready(k: String) -> bool: return not jobs.has(k) or WorkerThreadPool.is_task_completed(jobs[k])
static func take(k: String) -> Variant:
	## waits, if it has to
	WorkerThreadPool.wait_for_task_completion(jobs[k]); jobs.erase(k); lock.lock(); var r: Variant = got[k]; got.erase(k); lock.unlock(); return r
static func settle() -> void:
	## the title is up, and the first lot is all in use. That is once: whoever comes back to the title has all of it already
	if not on or settled: return
	settled = true
	for p in first: take(p)
	for d in ["props", "weapons", "chars"]: for f in ResourceLoader.list_directory("res://assets/%s" % d): var p := "res://assets/%s/%s" % [d, f]; if f.ends_with(".glb") and not first.has(p): later.append(p)
	for k in index: if not k.begins_with("vo/") and not k.begins_with("mus_"): task(k, sound.bind(k), false)
static func tick() -> void:
	## the rest of the world, one thing at a time, so that nothing has to be unpacked in front of you
	if busy != "":
		if not ready(busy): return
		take(busy); if not known(busy): kept.append(load(busy))
		busy = ""
	elif not later.is_empty() and Engine.get_process_frames() % 4 == 0:
		var p: String = later.pop_back(); if not known(p): busy = p; task(p, model.bind(p), false)
static func known(p: String) -> bool: return Puppet.scenes.has(p) or Mats.meshes.has(p.get_file().get_basename())

# ------------------------------------------------------------------ pictures, sounds and models
static func model(n: String) -> void:
	## unpacks what is inside, no more: the engine keeps it until the same thing is loaded, which only ever happens on the main thread, as it always has
	var p := n; if n.ends_with(".glb"): var s := FileAccess.get_file_as_string(n + ".import"); var i := s.find('path="') + 6; p = s.substr(i, s.find('"', i) - i)
	var b := FileAccess.get_file_as_bytes(p); if b.size() > 20 and b.decode_u32(4) == PACK: b.slice(20, 20 + b.decode_u32(16)).decompress(b.decode_u32(12), EARLY)
static func picture(n: String) -> Image:
	## a texture just as the graphics card wants it
	var b := FileAccess.get_file_as_bytes("res://assets/tex/%s.bc7" % n); var w := b.decode_u32(0); return Image.create_from_data(w, w, true, Image.FORMAT_BPTC_RGBA, b.slice(8).decompress(b.decode_u32(4), PACK if b.decode_u32(8) != 0xFD2FB528 else FileAccess.COMPRESSION_ZSTD))
static func sound(n: String) -> AudioStream:
	var q: Array = index[n]; var f := FileAccess.open("res://data/sound.bod", FileAccess.READ); f.seek(base + int(q[0])); return AudioStreamOggVorbis.load_from_buffer(f.get_buffer(int(q[1])).decompress(int(q[2]), PACK))
