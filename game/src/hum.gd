class_name Hum extends Node
## What can be heard of a thing for as long as you are near it: water coming down, a fire, the sails of a mill, the lake on its stones.
## Each plays from where it stands. Whatever is listed here is found by its name, wherever in the game it has been put.

const THINGS := {"fountain": "water", "campfire": "fire", "brazier": "fire", "vl_forge": "fire", "flame": "fire", "windmill": "mill", "waystone": "stone", "soul_well": "stone", "vl_hives": "bees"}
# how far off you can hear it, how loud, how high up it is, and how close you stand to have all of it
const KINDS := {"water": [46.0, -3.0, 1.5, 6.0], "fire": [22.0, -3.0, .6, 3.0], "mill": [60.0, -1.0, 9.0, 9.0], "shore": [34.0, -6.0, 0.0, 7.0], "stone": [20.0, -7.0, 1.6, 4.0], "bees": [11.0, -10.0, .8, 2.0]}
const MOST := 2  # of one kind at a time
var main: Node; var still := {}; var on := {}; var think := 0.0
func _ready() -> void:
	for n: String in THINGS:
		for t: Transform3D in main.world.spots.get(n, []): still.get_or_add(THINGS[n], []).append(t.origin)
func _process(dt: float) -> void:
	for k in on.keys():
		var a: AudioStreamPlayer3D = on[k].a; var o: Dictionary = on[k]; o.v = move_toward(o.v, 1.0 if o.want else 0.0, dt * .9); a.volume_db = KINDS[o.kind][1] + linear_to_db(maxf(o.v, .0005))
		if o.v <= 0.0 and not o.want: a.queue_free(); on.erase(k)
	think -= dt; if think > 0: return
	think = .3; var cam := get_viewport().get_camera_3d(); if cam == null: return
	listen(cam.global_position)
func listen(c: Vector3) -> void:
	var near := {}  # of each kind: how far, which one, and where
	if main.deep.on:
		for n in main.deep.heard: for t: Transform3D in main.deep.heard[n]: _hear(near, THINGS[n], c, t.origin, t.origin)
	else:
		for k in still: for p: Vector3 in still[k]: _hear(near, k, c, p, p)
		var s := lap(c); if s != Vector3.INF: _hear(near, "shore", c, s, "lake")
	for n: Node3D in get_tree().get_nodes_in_group("hum"): if n.is_visible_in_tree(): _hear(near, THINGS[n.get_meta("hum")], c, n.global_position, n.get_instance_id())
	for k in on: on[k].want = false
	for kind: String in near:
		var L: Array = near[kind]; L.sort_custom(func(a, b): return a[0] < b[0])
		for q in L.slice(0, MOST): _play(kind, q[1], q[2])
func _hear(near: Dictionary, kind: String, c: Vector3, p: Vector3, who: Variant) -> void: var d := c.distance_to(p); if d < KINDS[kind][0]: near.get_or_add(kind, []).append([d, who, p])
func _play(kind: String, who: Variant, p: Vector3) -> void:
	var k := [kind, who]; var K: Array = KINDS[kind]; p.y += K[2]
	if on.has(k): on[k].want = true; on[k].a.global_position = p; return
	var n := "hum_" + kind; if Ahead.on and Ahead.jobs.has(n) and not Ahead.ready(n): return
	var s := Sfx.stream(n) as AudioStreamOggVorbis; if s == null: return
	s.loop = true; var a := AudioStreamPlayer3D.new(); a.stream = s; a.bus = "Sfx"; a.volume_db = -66; a.unit_size = K[3]; a.max_distance = K[0]; a.attenuation_filter_cutoff_hz = 7000; add_child(a); a.global_position = p; a.play(randf() * s.get_length()); on[k] = {"a": a, "kind": kind, "want": true, "v": 0.0}
func lap(c: Vector3) -> Vector3:
	## the nearest edge of the lake
	if absf(c.x) > 275.0 or absf(c.z) > 275.0 or c.y > 40.0: return Vector3.INF
	for r in [0.0, 4.0, 8.0, 13.0, 19.0, 26.0]:
		var best := Vector3.INF; var low := 0.0
		for i in 1 if r == 0.0 else 14: var x: float = c.x + sin(i * TAU / 14) * r; var z: float = c.z + cos(i * TAU / 14) * r; var y: float = main.world.h(x, z); if y < low - .1: low = y; best = Vector3(x, 0, z)
		if best != Vector3.INF: return best
	return Vector3.INF
