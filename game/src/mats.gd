extends Node
## Shared materials, assigned to imported meshes by material name.

var cache := {}
var keep := []  # imported placeholder materials: holding them stops their shader being rebuilt for every model

func image(n: String) -> Image:
	## finished builds carry each texture ready for the graphics card, packed small; the editor reads the original picture
	if not FileAccess.file_exists("res://assets/tex/%s.bc7" % n): return (load("res://assets/tex/%s.webp" % n) as Texture2D).get_image()
	return Ahead.take("tex/" + n) if Ahead.jobs.has("tex/" + n) else Ahead.picture(n)
var pics := {}
func tex(n: String) -> Texture2D:
	if not pics.has(n): pics[n] = ImageTexture.create_from_image(image(n)) if FileAccess.file_exists("res://assets/tex/%s.bc7" % n) else load("res://assets/tex/%s.webp" % n)
	return pics[n]

func character(n: String) -> Material:
	if cache.has(n): return cache[n]
	var m := ShaderMaterial.new()
	var two := n in ["cloth", "cape", "hair", "fur", "quilt", "straw", "void"]
	m.shader = load("res://shaders/char_ghost.gdshader" if n == "ghost" else ("res://shaders/char2.gdshader" if two else "res://shaders/char.gdshader"))
	m.set_shader_parameter("noise_t", tex("noise"))
	var s := func(nt: String, kind: int, metal: float, rough: float, tile: float, bump: float):
		m.set_shader_parameter("nrm", tex(nt)); m.set_shader_parameter("kind", kind); m.set_shader_parameter("metal", metal)
		m.set_shader_parameter("rough_mul", rough); m.set_shader_parameter("tile", tile); m.set_shader_parameter("bump", bump)
	match n:
		"skin":
			s.call("skin_n", 1, 0.0, 1.0, 7.0, 0.5); m.set_shader_parameter("mask_t", tex("skin_m"))
		"flesh": s.call("leather_n", 0, 0.0, 1.0, 1.6, 0.8)
		"cloth", "cape": s.call("cloth_n", 2, 0.0, 1.15, 1.6, 0.7)
		"quilt": s.call("quilt_n", 2, 0.0, 1.0, 0.8, 1.0)
		"ghost":
			s.call("cloth_n", 7, 0.0, 1.2, 1.0, 0.6); m.set_shader_parameter("tatter", 0.55)
		"rune": s.call("cloth_n", 8, 0.0, 1.1, 1.6, 0.7)
		"leather": s.call("leather_n", 0, 0.0, 1.0, 1.4, 0.8)
		"metal": s.call("metal_n", 0, 0.88, 1.0, 1.0, 0.45)
		"holyblade":
			s.call("metal_n", 5, 0.8, 0.5, 1.0, 0.3); m.set_shader_parameter("glow", 1.4)
		"mail": s.call("mail_n", 0, 0.85, 1.0, 2.6, 1.0)
		"bone": s.call("bone_n", 0, 0.0, 1.0, 1.7, 0.9)
		"wood": s.call("bone_n", 0, 0.0, 1.3, 1.0, 1.0)
		"straw": s.call("cloth_n", 0, 0.0, 1.4, 1.2, 1.4)
		"fur": s.call("fur_n", 0, 0.0, 1.0, 1.9, 1.3)
		"fur2": s.call("fur_n", 9, 0.0, 1.0, 2.7, 1.0)  # the coat of a beast
		"wool": s.call("wool_n", 9, 0.0, 1.0, 2.3, 1.1)
		"hair": s.call("locks", 4, 0.0, 1.0, 1.0, 0.8)
		"eye": s.call("skin_n", 3, 0.0, 1.0, 1.0, 0.0)
		"void": s.call("skin_n", 6, 0.0, 1.0, 1.0, 0.0)
		"soul":
			s.call("skin_n", 5, 0.0, 1.0, 1.0, 0.0); m.set_shader_parameter("glow", 4.5); m.set_shader_parameter("tatter", 1.0)
		"holy", "lamp":
			s.call("skin_n", 5, 0.0, 1.0, 1.0, 0.0); m.set_shader_parameter("glow", 2.6 if n == "holy" else 6.0)
		_: s.call("cloth_n", 0, 0.0, 1.0, 1.0, 0.5)
	cache[n] = m
	return m

func dress(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for c in root.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(i)
			if sm: keep.append(sm); mi.set_surface_override_material(i, character(sm.resource_name))
		out.append(mi)
	return out

# ---------------------------------------------------------------- world props
var wcache := {}
const ROUGH := {"stone": .88, "marble": .5, "plaster": .92, "planks": .82, "shingle": .85, "thatch": .95, "hay": .95, "bark": .93, "rock": .85, "dirt": .92}
func world(n: String) -> Material:
	if wcache.has(n): return wcache[n]
	var m := ShaderMaterial.new()
	if n in ["leaf", "needle", "needle_snow"]:
		m.shader = load("res://shaders/foliage.gdshader"); m.set_shader_parameter("alb", tex(n)); m.set_shader_parameter("bare", 1.25 if n == "leaf" else 0.8); m.set_shader_parameter("tint", Color(1, 1, 1)); m.set_shader_parameter("fall", 1.0 if n == "leaf" else 0.0)
		wcache[n] = m; return m
	if n in ["pool", "fall"]: m.shader = load("res://shaders/flow.gdshader"); m.set_shader_parameter("falling", float(n == "fall")); wcache[n] = m; return m
	if n in ["fire", "shaft", "petal"]: m.shader = load("res://shaders/%s.gdshader" % n); wcache[n] = m; return m
	m.shader = load("res://shaders/%s.gdshader" % ("rock" if n == "rock" else "prop"))
	var tx := {"stone": "stone", "marble": "marble", "plaster": "plaster", "planks": "planks", "shingle": "shingle", "thatch": "thatch", "hay": "hay", "bark": "bark", "rock": "rock", "dirt": "dirt", "wood": "planks", "slab": "plaster"}
	var p := func(d: Dictionary): for k in d: m.set_shader_parameter(k, d[k])
	if tx.has(n):
		m.set_shader_parameter("alb", tex(tx[n] + "_a")); m.set_shader_parameter("nrm", tex(tx[n] + "_n")); m.set_shader_parameter("rough_mul", ROUGH[tx[n]]); m.set_shader_parameter("motley", {"plaster": 1.0, "shingle": .85, "thatch": .6, "planks": .5}.get(n, 0.0)); m.set_shader_parameter("moss", {"marble": 0.12, "planks": 0.2, "rock": 0.5, "bark": 0.45}.get(n, 0.35)); m.set_shader_parameter("tint", {"stone": Color(1.35, 1.35, 1.35), "rock": Color(1.25, 1.25, 1.25), "planks": Color(1.92, 1.88, 1.82), "plaster": Color(.95, .94, .92), "marble": Color(1.02, 1.01, 1.0), "shingle": Color(1.25, 1.2, 1.2)}.get(n, Color(1.1, 1.1, 1.1)) if n != "slab" else Color(.62, .64, .7))
	else:
		m.set_shader_parameter("textured", 0.0); m.set_shader_parameter("moss", 0.0)
		match n:
			"iron", "metal": p.call({"textured": 1.0, "nrm": tex("metal_n"), "metal": 0.75, "bump": 0.5, "rough_mul": 1.4})
			"gold": p.call({"textured": 1.0, "nrm": tex("metal_n"), "metal": 0.9, "bump": 0.4, "tint": Color(1.2, 1.1, 0.95)})
			"bone": p.call({"textured": 1.0, "nrm": tex("bone_n"), "moss": 0.25})
			"smooth": p.call({"textured": 1.0, "nrm": tex("bone_n"), "moss": 0.2, "bump": 0.5, "rough_mul": 0.9})
			"kept": p.call({"textured": 1.0, "nrm": tex("bone_n"), "bump": 0.4, "rough_mul": 0.8, "spared": 1.0})
			"cloth", "banner": p.call({"textured": 1.0, "nrm": tex("cloth_n"), "rough_mul": 1.3, "weave": 2.8})
			"leather": p.call({"textured": 1.0, "nrm": tex("leather_n")})
			"soul": p.call({"glow": 3.6, "glow_soul": 1.0})
			"soulcap": p.call({"glow": 0.7, "glow_soul": 1.0, "cap": 1.0})
			"holy": p.call({"glow": 2.6})
			"glass": p.call({"glow": 1.7, "panes": 2.6})
			"lit": p.call({"glow": 2.2, "panes": 4.5})
			"room": p.call({"glow": 2.2, "panes": 4.5, "room": 1.0})
			"stained": p.call({"glow": 1.9, "stain": 1.0})
			"hall": p.call({"glow": 2.0, "panes": 2.6, "room": 2.7})
			"day": p.call({"glow": 1.0, "steady": 1.0})
			"ice": p.call({"glow": 0.42, "rough_mul": 0.4})
			"ember": p.call({"glow": 2.4})
			"dark": p.call({"tint": Color(0.3, 0.3, 0.3)})
			"far": p.call({"moss": 0.0})
	wcache[n] = m
	return m

var meshes := {}
func prop_mesh(n: String) -> Mesh:
	if meshes.has(n): return meshes[n]
	var s: Node = load("res://assets/props/%s.glb" % n).instantiate()
	var me: Mesh = (s.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh if not s is MeshInstance3D else (s as MeshInstance3D).mesh
	for i in me.get_surface_count(): var sm := me.surface_get_material(i); keep.append(sm); me.surface_set_material(i, world(sm.resource_name))
	s.free(); meshes[n] = me
	return me

var walls := {}
var near := 12.0
func bias(n: String) -> float:
	## how long a model keeps all of itself as you walk away. The engine takes a cut in a flat wall for waste, and the shade under the eaves hangs on those
	if walls.is_empty(): for w in FileAccess.get_file_as_string("res://data/walls.txt").split("\n", false): walls[w] = true
	return near if walls.has(n) else 1.0
func prop(n: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = prop_mesh(n); mi.lod_bias = bias(n); if Hum.THINGS.has(n): mi.set_meta("hum", n); mi.add_to_group("hum")
	return mi
