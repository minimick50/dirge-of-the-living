class_name Puppet extends Node3D
## A visible, animated character: body, weapons, undeath and dissolve effects.

const LOOPS := ["idle", "idle_guard", "idle_staff", "idle_zombie", "idle_bow", "idle_heavy", "float_idle", "float_move", "walk", "run", "zombie_walk2", "shamble", "hurt_walk", "sneak", "dig", "channel", "kneel_idle", "knees_idle", "pray", "cower", "talk1", "talk2", "talk_angry", "cheer", "bound", "throne", "ride", "lantern", "sit", "sup", "hammer", "scrub", "sweep", "mow", "stir", "fiddle", "dance", "sew", "sew_up"]
static var lib: AnimationLibrary
static var info := {}
static var scenes := {}

var model: Node3D
var skel: Skeleton3D
var anim: AnimationPlayer
var meshes: Array[MeshInstance3D] = []
var held := {}
var limp := false  # dead weight
var current := ""
var is_hound := false
var kind := ""

static func anims() -> AnimationLibrary:
	if lib == null:
		var s: Node = load("res://assets/chars/anims.glb").instantiate()
		var ap: AnimationPlayer = s.find_children("*", "AnimationPlayer", true, false)[0]
		lib = ap.get_animation_library(ap.get_animation_library_list()[0])
		for n in LOOPS:
			if lib.has_animation(n): lib.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		info = JSON.parse_string(FileAccess.get_file_as_string("res://assets/chars/anims.json"))
		s.free()
	return lib

static func scene(path: String) -> PackedScene:
	if not scenes.has(path): scenes[path] = load(path)
	return scenes[path]

func setup(k: String, weapon := "", off := "") -> Puppet:
	kind = k
	is_hound = k in ["hound", "bone_hound", "steed", "warhorse", "hart", "bear", "bear_dead", "rat", "sheep", "pig", "cat", "cow", "wyrm"]
	model = scene("res://assets/chars/%s.glb" % k).instantiate()
	add_child(model)
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	meshes = Mats.dress(model)
	shade()
	if is_hound:
		anim = model.find_children("*", "AnimationPlayer", true, false)[0]
		for n in ["idle_guard", "idle", "run", "walk", "fly", "fly_fire", "glide", "glide_fire", "hover", "hover_fire", "dive"]: if anim.has_animation(n): anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	else:
		anims()
		anim = AnimationPlayer.new()
		model.add_child(anim)
		anim.root_node = anim.get_path_to(model)
		anim.add_animation_library("", lib)
		skel.motion_scale = skel.get_bone_rest(0).origin.y / 0.939
	anim.playback_default_blend_time = 0.18; param("seed", randf_range(.01, 1.0))
	if weapon != "": hold(weapon, "R")
	if off != "": hold(off, "L")
	return self

func be(v: float) -> void:
	## the same coat on somebody else: their own build, colouring and cloth
	param("vary", v + (1.0 if kind in ["peasant", "peasant2", "peasant3", "woman", "woman2", "woman3", "stout", "lad", "maid", "granny"] else 0.0)); var h := fposmod(v * 137.7, 1.0); model.scale = Vector3(lerpf(.92, 1.1, fposmod(v * 57.3, 1.0)), lerpf(.955, 1.045, h), lerpf(.93, 1.1, fposmod(v * 57.3, 1.0)))
static var shapes := {}; static var shade_mat: StandardMaterial3D
func shade() -> void:
	## one plain shape throws the shadow for the whole body
	if shapes.is_empty(): shapes = (load("res://assets/chars/shades.res") as Resource).get_meta("shapes"); shade_mat = StandardMaterial3D.new()
	for m in meshes: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var b := meshes[0]; var s := MeshInstance3D.new(); s.mesh = shapes[kind]; s.skin = b.skin; s.skeleton = b.skeleton; s.transform = b.transform; s.material_override = shade_mat; s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; b.get_parent().add_child(s)
func hold(w: String, side: String) -> Node3D:
	if held.has(side): held[side].queue_free(); held.erase(side)
	if w == "": return null
	var at := BoneAttachment3D.new()
	skel.add_child(at)
	at.bone_name = "RightHand" if side == "R" else "LeftHand"
	var it: Node3D = scene("res://assets/weapons/%s.glb" % w).instantiate()
	at.add_child(it)
	var s := Vector3(1 if side == "R" else -1, 1, 1); var f := Vector3(-0.217, -0.652, 0.727) * s; var t := Vector3(0.469, 0.583, 0.663) * s; var palm := Vector3(-0.013, -0.075, 0.066) * s  # which way the fingers go, which way the thumb goes, and where a handle lies between them
	f = f.normalized(); t = (t - f * t.dot(f)).normalized()
	var x := t.cross(f)
	it.transform = Transform3D(Basis(x, t, f), palm)
	if w in ["shield", "bone_shield", "tower", "tower_bone"]:
		it.transform = Transform3D(Basis(Vector3(0.75, 0.0, -0.66), Vector3(0, 1, 0), Vector3(0.66, 0, 0.75)), Vector3(0.07, 0.03, 0.02))
		if w.begins_with("tower"): skel.skeleton_updated.connect(upright)
	elif w in ["lantern", "bucket", "basket"]:
		it.transform = Transform3D(Basis.IDENTITY, palm); var h := hang.bind(it); skel.skeleton_updated.connect(h); at.tree_exiting.connect(func(): if skel.skeleton_updated.is_connected(h): skel.skeleton_updated.disconnect(h))
	var ms := Mats.dress(it)
	meshes.append_array(ms)
	held[side] = at
	at.tree_exiting.connect(func(): for m in ms: meshes.erase(m))
	return it

func adorn(n: int) -> void:
	## what the grave has given back to you so far
	for i in n:
		var q: Array = [["mor_ribs", "Spine1"], ["mor_antlers", "Head"], ["mor_wings", "Spine1"]][i]; if held.has(q[0]): continue
		var at := BoneAttachment3D.new(); skel.add_child(at); at.bone_name = q[1]; var it: Node3D = scene("res://assets/weapons/%s.glb" % q[0]).instantiate(); at.add_child(it); it.transform.basis = skel.get_bone_global_rest(skel.find_bone(q[1])).basis.inverse(); meshes.append_array(Mats.dress(it)); held[q[0]] = at

func wear(m: String) -> void:
	## somebody else's face, over your own
	if held.has("mask"): held["mask"].queue_free(); held.erase("mask")
	if m == "": return
	var at := BoneAttachment3D.new(); skel.add_child(at); at.bone_name = "Head"; var it: Node3D = scene("res://assets/weapons/%s.glb" % m).instantiate(); at.add_child(it); it.transform.basis = skel.get_bone_global_rest(skel.find_bone("Head")).basis.inverse(); var ms := Mats.dress(it); meshes.append_array(ms); held["mask"] = at; at.tree_exiting.connect(func(): for q in ms: meshes.erase(q))
func hang(it: Node3D) -> void:
	## a lantern hangs, whatever the hand is doing
	if limp or not is_instance_valid(it) or not it.is_inside_tree(): return
	it.global_basis = Basis(Vector3.UP, global_rotation.y).scaled(Vector3.ONE * global_basis.get_scale().x)
func upright() -> void:
	## a tall shield stands on its foot whatever the arm behind it is doing
	if limp or not held.has("L"): return
	var s: Node3D = held.L.get_child(0); var k := global_basis.get_scale().x; s.global_basis = (Basis(Vector3.UP, global_rotation.y + .3) * Basis(Vector3.RIGHT, -.1)).scaled(Vector3.ONE * k); s.global_position = (s.get_parent() as Node3D).global_position + global_basis.z.normalized() * .1 + Vector3(0, .08 * k, 0)
func play(n: String, speed := 1.0, blend := -1.0, restart := false) -> float:
	if not anim.has_animation(n):
		n = fallback(n)
		if n == "": return 0.0
	if current == n and not restart and anim.is_playing():
		anim.speed_scale = speed
		return anim.get_animation(n).length
	if restart: anim.stop(true)
	anim.speed_scale = speed
	anim.play(n, blend)
	if (n in SITS) != (current in SITS): _sit(n in SITS, blend)
	current = n
	return anim.get_animation(n).length / maxf(speed, 0.01)

const SITS := ["sit", "sup", "sew"]; const SEAT := .40; var low: Tween
func _sit(on: bool, t: float) -> void:
	## on the bench, whoever they are: the short ones have their feet off the ground, and the tall ones their knees up
	if is_hound: return
	var i := skel.find_bone("LeftUpLeg"); var y := clampf(SEAT - skel.get_bone_global_rest(i).origin.y * .44, -.03, .14) if on else 0.0; if low: low.kill()
	param("seat", SEAT - y if on else 0.0); if t <= 0.0 or not is_inside_tree(): model.position.y = y; return
	low = create_tween(); low.tween_property(model, "position:y", y, t)

func fallback(n: String) -> String:
	if is_hound:
		if n.begins_with("idle"): return "idle_guard"
		if n.begins_with("death"): return "death_back"
		if n.begins_with("rise"): return "rise_back"
		if n.begins_with("hit") or n in ["stagger", "block"]: return "hit"
		if n in ["shamble", "sneak", "hurt_walk"]: return "walk"
		return "claw1"
	return ""

func length(n: String) -> float:
	return anim.get_animation(n).length if anim.has_animation(n) else 1.0

func param(n: String, v: Variant) -> void:
	for m in meshes: m.set_instance_shader_parameter(n, v)

func fade(n: String, from: float, to: float, t: float) -> Tween:
	var tw := create_tween()
	tw.tween_method(func(v: float): param(n, v), from, to, t)
	return tw

func bone_pos(b: String) -> Vector3:
	var i := skel.find_bone(b)
	if i < 0: return global_position + Vector3.UP
	return skel.global_transform * skel.get_bone_global_pose(i).origin
