class_name Beast extends Node3D
## Something that lives here, and has made up its mind about you already.

var kind := ""; var home := Vector3.ZERO; var reach := 6.0; var body: Node3D; var pup: Puppet; var to := Vector3.ZERO; var rest := 0.0; var scare := 0.0; var pen := Vector3.INF; var penned := false; var t := 0.0; var cry := 0.0; var bark := false; var flock: Array = []; var jam := 0.0
const HEN := ["vl_hen", "vl_hen2"]
const LOOK := {"sheep": 1.0, "pig": .92, "cat": .4, "cow": 1.72, "hound": .84}
const NEAR := {"vl_hen": 3.4, "vl_hen2": 3.4, "sheep": 6.4, "pig": 3.6, "cat": 4.2, "cow": 4.0, "hound": 6.0}
const RUN := {"vl_hen": 3.7, "vl_hen2": 3.7, "sheep": 4.3, "pig": 3.4, "cat": 6.0, "cow": 2.0, "hound": 4.4}
static func add(par: Node, k: String, p: Vector3, r: float) -> Beast:
	var b := Beast.new(); b.kind = k; b.home = p; b.reach = r; b.to = p; b.rest = randf_range(0, 4); b.t = randf() * 9.0; par.add_child(b); b.add_to_group("state"); b.global_position = p; b.rotation.y = randf() * TAU
	if k in HEN: b.body = Mats.prop(k); b.add_child(b.body); b.scale = Vector3.ONE * randf_range(.95, 1.15)
	else:
		b.pup = Puppet.new(); b.add_child(b.pup); b.pup.setup(k); b.pup.param("rim", Color(1, .85, .6, .06)); b.pup.scale = Vector3.ONE * LOOK[k] * randf_range(.94, 1.06); b.pup.play("idle_guard", randf_range(.7, 1.0), 0)
	return b
func tick(dt: float, p: Vector3, quick: bool) -> bool:
	## true when it has just made a noise about you
	t += dt; rest -= dt; scare -= dt; cry -= dt; bark = false; var W := World.I; var d := Vector2(global_position.x - p.x, global_position.z - p.z); var L := d.length(); var near: float = NEAR[kind] * (1.35 if quick else 1.0)
	if kind == "hound":
		if L < near and cry <= 0: cry = randf_range(2.2, 3.6); bark = true; Sfx.at("growl", global_position, -7, randf_range(1.15, 1.35))
		if L < near * 1.5: rest = .6; to = global_position; rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.y), 1.0 - exp(-dt * 6.0))
		if L < 2.0: var o := d.normalized() * 3.0; to = global_position + Vector3(o.x, 0, o.y); rest = -1.0; scare = .5
	elif L < near:
		if scare <= 0 and cry <= 0: cry = randf_range(1.5, 4.0); bark = true; Sfx.at({"sheep": "baa", "cow": "moo", "pig": "oink"}.get(kind, "cluck"), global_position, -9, randf_range(.9, 1.15))
		scare = .7; var a := d.normalized()
		if pen != Vector3.INF and not penned:
			var q := Vector2(pen.x - global_position.x, pen.z - global_position.z)
			if q.length() > 17.0: a = q.normalized()
			elif a.dot(q.normalized()) > -.25 and q.length() < 15.0: a = a.lerp(q.normalized(), .72).normalized()
		to = global_position + Vector3(a.x, 0, a.y).rotated(Vector3.UP, sin(t * 2.3) * .35) * 3.4
	var goal := pen if penned else home; var r := 1.5 if penned else reach
	if scare <= 0 and rest <= 0:
		rest = randf_range(2.0, 7.0); to = goal + Vector3(randf_range(-r, r), 0, randf_range(-r, r))
		if kind == "sheep" and not flock.is_empty() and not penned: var f: Beast = flock.pick_random(); if is_instance_valid(f): to = f.global_position + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
	var v := to - global_position; v.y = 0; var far := v.length(); var sp := 0.0
	if far > .25 and (scare > 0 or not kind in HEN or fmod(t, 3.1) > .9):
		sp = float(RUN[kind]) if scare > 0 else (.55 if kind in HEN else .8); var s := v / far * minf(sp * dt, far); var q: Vector3 = W.walk(global_position, Vector2(s.x, s.z), .22)
		if penned and Vector2(q.x - pen.x, q.z - pen.z).length() > 2.7: q = global_position; to = pen; rest = .4
		jam = jam + dt if scare > 0 and q.distance_to(global_position) < sp * dt * .25 else maxf(0.0, jam - dt); if jam > .15 and jam < 1.0: to = global_position + v.rotated(Vector3.UP, 1.3 if fmod(t, 4.0) < 2.0 else -1.3)
		if jam > 1.0: jam = 0.0; var o := goal - global_position; var z := W.settle(Vector2(global_position.x, global_position.z) + Vector2(o.x, o.z).normalized() * 1.6, .35); q = W.at(z.x, z.y)  # over the fence, then
		global_position = q; rotation.y = lerp_angle(rotation.y, atan2(v.x, v.z), 1.0 - exp(-dt * 7.0))
	else: global_position.y = W.h(global_position.x, global_position.z)
	if pup: pup.play("run" if sp > 2.4 else ("walk" if sp > 0 else "idle_guard"), clampf(sp / (3.6 if sp > 2.4 else 1.0) / LOOK[kind], .7, 1.8) if sp > 0 else .8, .2)
	elif sp > 0: body.rotation = Vector3(0, 0, sin(t * (26.0 if scare > 0 else 13.0)) * .13); body.position.y = absf(sin(t * (26.0 if scare > 0 else 13.0))) * .035
	else: body.rotation = Vector3(maxf(0.0, sin(t * 7.0)) * .75 if fmod(t, 3.1) < .9 else 0.0, 0, 0); body.position.y = 0
	if pen != Vector3.INF and not penned and Vector2(global_position.x - pen.x, global_position.z - pen.z).length() < 2.5: penned = true; scare = 0; rest = 0
	return bark
