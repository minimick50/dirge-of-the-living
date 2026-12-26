class_name World extends Node3D
## Terrain, scenery, collision and the spreading blight.

static var I: World
const SIZE := 1280.0
const N := 1025
const CELL := SIZE / (N - 1)
const HC := 8.0
const BN := 256
# what grows: how far off they still have all their petals, before the light ones take over
const PETALS := {"flowers0": 12.0, "flowers1": 12.0, "flowers2": 12.0, "poppies": 13.0, "sunflowers": 17.0, "roses": 15.0, "heather": 11.0, "lavender": 11.0, "bush": 24.0, "fern": 11.0}
const KIN := {"grave0": ["grave0", "grave0b", "grave0"], "grave1": ["grave1", "grave1b"]}  # not every stone in the row is the same stone
const FAR := {"pine0": 115.0, "pine1": 105.0, "pine2": 125.0, "snowpine0": 115.0, "snowpine1": 105.0, "oak0": 120.0, "oak1": 110.0}
const SMALL := {"barrel": 95, "crate": 95, "haybale": 130, "fence": 110, "cart": 140, "grave0": 130, "grave0b": 130, "grave1": 130, "grave1b": 130, "grave2": 150, "grave3": 130, "iron_fence": 130, "mushrooms": 60, "fern": 48, "bush": 95, "rock0": 90, "bone_pile": 120, "barricade": 140, "lamp_post": 170, "stall": 150, "brazier": 140, "campfire": 120, "signpost": 120, "scarecrow": 160, "gibbet": 200, "rock1": 210, "reeds": 85, "flowers0": 60, "flowers1": 60, "flowers2": 60, "log": 110, "stump": 95, "drift": 130, "hedge": 130, "net_rack": 110, "shot_pile": 110, "bunting": 190, "rowboat": 170}

var info: Dictionary
var hm: PackedFloat32Array
var cells := {}
var marks := {}  # which cells hold each wall that can be taken away again
var open := {}  # broken wards
var blights: Array = []
var bbytes := PackedByteArray()
var btex: ImageTexture
var chunks: Array = []
var lods: Array[ArrayMesh] = []
var grass_mats: Array[ShaderMaterial] = []; var mown := PackedVector4Array([Vector4(0, 0, -99, -99), Vector4(0, 0, -99, -99), Vector4(0, 0, -99, -99), Vector4(0, 0, -99, -99), Vector4(0, 0, -99, -99)])
var spots := {}
var nodes := {}  # drawn groups by prop name
var sails: Array[Node3D] = []
var glows: Array[OmniLight3D] = []  # every lamp, fire and lit window there is
var fires: Array[OmniLight3D] = []  # the ones near you that flicker
var under := -1  # which land you are beneath, while you are beneath one
var _t := 0.0
var _bt := 0.0

func _init() -> void: I = self

func build() -> void:
	info = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	hm = floats("height", N * N)
	RenderingServer.global_shader_parameter_set("world_noise", Mats.tex("noise")); RenderingServer.global_shader_parameter_set("vein_map", Mats.tex("veins_m")); RenderingServer.global_shader_parameter_set("crack_map", Mats.tex("cracks_m"))
	bbytes.resize(BN * BN); btex = ImageTexture.create_from_image(Image.create_from_data(BN, BN, false, Image.FORMAT_R8, bbytes))
	RenderingServer.global_shader_parameter_set("corrupt_map", btex)
	_terrain(); _scenery(); _grass(); _water(); _lights(); add_child(Tracks.new())

func floats(n: String, count: int) -> PackedFloat32Array: return FileAccess.get_file_as_bytes("res://data/%s.zst" % n).decompress(count * 4, FileAccess.COMPRESSION_ZSTD).to_float32_array()
var trod := {}  # maps with the ground worn away where people have stood about
func data_tex(n: String) -> Texture2D:
	if not n in ["biome", "splat0"]: return load("res://data/%s.webp" % n)
	if trod.has(n): return trod[n]
	var im: Image = (load("res://data/%s.webp" % n) as Texture2D).get_image(); if im.is_compressed(): im.decompress()
	var k := im.get_width() / SIZE
	for q in JSON.parse_string(FileAccess.get_file_as_string("res://data/toil.json")):
		var c := Vector2(q.x + SIZE * .5, q.z + SIZE * .5) * k; var r := 4.6 * k
		for x in range(int(c.x - r) - 1, int(c.x + r) + 2): for y in range(int(c.y - r) - 1, int(c.y + r) + 2):
			var d := Vector2(x + .5, y + .5).distance_to(c) / r; if d >= 1.0: continue
			var v := im.get_pixel(x, y); var w := smoothstep(1.0, .55, d); if n == "biome": v.a *= 1.0 - w
			else: v.r = maxf(v.r, w * .85)
			im.set_pixel(x, y, v)
	trod[n] = ImageTexture.create_from_image(im); return trod[n]

func h(x: float, z: float) -> float:
	if x > 2000.0: return Deep.Y
	var u := clampf((x + SIZE * 0.5) / CELL, 0.0, N - 1.001); var v := clampf((z + SIZE * 0.5) / CELL, 0.0, N - 1.001)
	var i := int(v); var j := int(u); var a := v - i; var b := u - j; var k := i * N + j
	return lerpf(lerpf(hm[k], hm[k + 1], b), lerpf(hm[k + N], hm[k + N + 1], b), a)

func at(x: float, z: float) -> Vector3: return Vector3(x, h(x, z), z)
func ground(p: Vector3) -> Vector3: return Vector3(p.x, h(p.x, p.z), p.z)
func grad(x: float, z: float) -> Vector2: return Vector2(h(x + 0.8, z) - h(x - 0.8, z), h(x, z + 0.8) - h(x, z - 0.8)) / 1.6
func normal(x: float, z: float) -> Vector3: var g := grad(x, z); return Vector3(-g.x, 1, -g.y).normalized()

func region_at(x: float, z: float) -> int:
	if x > 2000.0: return maxi(under, 0)
	var a := fposmod(rad_to_deg(atan2(z, x)), 360.0)
	return [5, 0, 1, 2, 3, 4][int(a / 60.0) % 6]
func region_weights(x: float, z: float) -> PackedFloat32Array:
	var a := fposmod(rad_to_deg(atan2(z, x)), 360.0); var out := PackedFloat32Array([0, 0, 0, 0, 0, 0]); var s := 0.0
	for i in 6: var c: float = [90.0, 150.0, 210.0, 270.0, 330.0, 30.0][i]; var d := absf(wrapf(a - c, -180, 180)); out[i] = clampf((38.0 - d) / 16.0, 0, 1); s += out[i]
	for i in 6: out[i] /= maxf(s, 0.001)
	return out

# ------------------------------------------------------------------ terrain
func _grid(n: int) -> ArrayMesh:
	var L := 80.0; var v := PackedVector3Array(); var ix := PackedInt32Array(); var m := n + 3
	for i in m:
		for j in m:
			var a := clampi(i - 1, 0, n); var b := clampi(j - 1, 0, n); var sk := i == 0 or j == 0 or i == m - 1 or j == m - 1
			v.append(Vector3((float(b) / n - 0.5) * L, -5.0 if sk else 0.0, (float(a) / n - 0.5) * L))
	for i in m - 1:
		for j in m - 1: var k := i * m + j; ix.append_array([k, k + 1, k + m, k + 1, k + m + 1, k + m])
	var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_INDEX] = ix
	var me := ArrayMesh.new(); me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar); return me

func _terrain() -> void:
	for n in [64, 32, 16, 8]: lods.append(_grid(n))
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/terrain.gdshader")
	var ht := ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_RF, hm.to_byte_array())); set_meta("height_t", ht)
	mat.set_shader_parameter("height_t", ht)
	for k in ["splat0", "splat1", "biome"]: mat.set_shader_parameter(k, data_tex(k))
	for k in [["alb", "_a"], ["nrm", "_n"]]:
		var im: Array[Image] = []
		for t in ["grass", "dirt", "rock", "snow", "cobble", "ash"]: im.append(Mats.image(t + k[1]))
		var ta := Texture2DArray.new(); ta.create_from_images(im); mat.set_shader_parameter(k[0], ta)
	for i in 16:
		for j in 16:
			var c := MeshInstance3D.new(); c.position = Vector3((j + 0.5) * 80 - 640, 0, (i + 0.5) * 80 - 640); var lo := 1e9; var hi := -1e9
			for a in range(i * 64, i * 64 + 65, 4):
				for b in range(j * 64, j * 64 + 65, 4): var q := hm[a * N + b]; lo = minf(lo, q); hi = maxf(hi, q)
			c.mesh = lods[3]; c.material_override = mat; c.custom_aabb = AABB(Vector3(-40, lo - 8, -40), Vector3(80, hi - lo + 14, 80)); c.gi_mode = GeometryInstance3D.GI_MODE_STATIC; add_child(c); chunks.append(c); if hi - lo > 26.0: c.set_meta("high", true)

func _process(dt: float) -> void:
	_t -= dt; _bt -= dt
	for s in sails: s.rotate_object_local(Vector3.BACK, dt * 0.22)
	var now := Time.get_ticks_msec() * .001
	for l in fires: var k: float = l.get_meta("fire"); l.light_energy = l.get_meta("e") * (.86 + .16 * sin(now * 7.0 + k) * sin(now * 11.3 + k * 2.0) + .08 * sin(now * 23.0 + k))
	var cam := get_viewport().get_camera_3d()
	if cam and under < 0:
		for m in grass_mats: m.set_shader_parameter("centre", cam.global_position)
		if _t <= 0:
			var rw := region_weights(cam.global_position.x, cam.global_position.z)
			_tend(cam.global_position, rw[1] > .02)
		if _t <= 0:
			_t = 0.25; _tint(cam.global_position)
			for c in chunks:
				var d := Vector2(c.position.x - cam.global_position.x, c.position.z - cam.global_position.z).length(); var l: int = 0 if d < 110 else (1 if d < 210 else (2 if d < 380 else 3)); if c.has_meta("high"): l = 0 if d < 150 else (1 if d < 520 else 2)  # ridges against the sky keep their edges
				if c.mesh != lods[l]: c.mesh = lods[l]
	if _bt <= 0:
		_bt = 0.12; var grew := false
		for b in blights:
			if b.r < b.goal: b.r = minf(b.goal, b.r + b.speed * 0.12); _stamp(b); grew = true
		if grew: _upload()

# ------------------------------------------------------------------ blight
func blight(x: float, z: float, goal: float, speed := 16.0, start := 0.0) -> void:
	var b := {"x": x, "z": z, "r": start, "goal": goal, "speed": speed}; blights.append(b)
	if start >= goal: b.r = goal; _stamp(b); _upload()
func _upload() -> void: btex.update(Image.create_from_data(BN, BN, false, Image.FORMAT_R8, bbytes))
func _stamp(b: Dictionary) -> void:
	var px := SIZE / BN; var r: float = b.r + 14.0; var i0 := maxi(0, int((b.z - r + 640) / px)); var i1 := mini(BN - 1, int((b.z + r + 640) / px)); var j0 := maxi(0, int((b.x - r + 640) / px)); var j1 := mini(BN - 1, int((b.x + r + 640) / px))
	for i in range(i0, i1 + 1):
		var dz: float = (i + 0.5) * px - 640 - b.z
		for j in range(j0, j1 + 1):
			var k := i * BN + j
			if bbytes[k] >= 255: continue
			var dx: float = (j + 0.5) * px - 640 - b.x; var d := sqrt(dx * dx + dz * dz); var q := int(clampf((b.r + 14.0 - d) / 28.0, 0, 1) * 255.0)
			if q > bbytes[k]: bbytes[k] = q
func cleanse(x: float, z: float, r: float) -> void:
	## for one night, as it was before you came
	var px := SIZE / BN
	for i in range(maxi(0, int((z - r + 640) / px)), mini(BN - 1, int((z + r + 640) / px)) + 1):
		for j in range(maxi(0, int((x - r + 640) / px)), mini(BN - 1, int((x + r + 640) / px)) + 1): bbytes[i * BN + j] = int(bbytes[i * BN + j] * smoothstep(r - 14.0, r, Vector2((j + .5) * px - 640 - x, (i + .5) * px - 640 - z).length()))
	_upload()
func restain() -> void:
	bbytes.fill(0)
	for b in blights: _stamp(b)
	_upload()
func corrupt(x: float, z: float) -> float:
	if x > 2000.0: return 0.0
	var i := clampi(int((z + 640) / SIZE * BN), 0, BN - 1); var j := clampi(int((x + 640) / SIZE * BN), 0, BN - 1); return bbytes[i * BN + j] / 255.0

# ------------------------------------------------------------------ scenery and collision
func _scenery() -> void:
	var total := 0; for n in info.inst: total += int(info.inst[n])
	var raw := floats("inst", total * 7); var o := 0; var foot: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/footprints.json"))
	for n: String in info.inst:
		var loose := n.begins_with("rock") or n in ["mushrooms", "bush", "fern", "log", "stump", "reeds"] or n.begins_with("flowers"); var cnt := int(info.inst[n]); var groups := {}; var me := Mats.prop_mesh(n); var ab := me.get_aabb(); spots[n] = []; var fp: Dictionary = foot.get(n, {})
		var side := side_of(n)
		for i in cnt:
			var x := raw[o]; var y := raw[o + 1]; var z := raw[o + 2]; var yaw := raw[o + 3]; var s := raw[o + 4]; var b := Basis.from_euler(Vector3(raw[o + 5], yaw, raw[o + 6])).scaled(Vector3(s, s, s)); o += 7
			if loose and grad(x, z).length() > 1.05: continue
			var t := Transform3D(b, Vector3(x, y, z)); spots[n].append(t); var key := Vector2i(floori(x / side), floori(z / side))
			if not groups.has(key): groups[key] = []
			groups[key].append(t)
			for c in fp.get("circles", []): var p := t * Vector3(c[0], 0, c[1]); add_circle(p.x, p.z, c[2] * s, y + fp.h * s, n if n.begins_with("titan") or n == "halcyon" else "")
			for c in fp.get("boxes", []) if n != "gate_door" else []: var p := t * Vector3(c[0], 0, c[1]); add_box(p.x, p.z, c[2] * s, c[3] * s, yaw + deg_to_rad(c[4]), y + fp.h * s, n if n.begins_with("titan") or n == "halcyon" else "")
		if n == "gate_door": continue
		for key in groups:
			if PETALS.has(n): _petals(me, groups[key], key, float(SMALL.get(n, 0)), ab, n); continue
			if KIN.has(n):
				var K: Array = KIN[n]; var L := {}
				for t: Transform3D in groups[key]: var k: String = K[absi(int(t.origin.x * 7.0 + t.origin.z * 13.0)) % K.size()]; L[k] = L.get(k, []) + [t]
				for k in L: var m := Mats.prop_mesh(k); _multi(m, L[k], key, 0.0, float(SMALL[k]), m.get_aabb(), k, side)
				continue
			_multi(me, groups[key], key, 0.0, FAR.get(n, float(SMALL.get(n, 0)) if SMALL.has(n) else 0.0), ab, n, side)
			if FAR.has(n): _multi(Mats.prop_mesh(n + "_far"), groups[key], key, FAR[n], 0.0, ab, n, side)
	_dress(foot); _coast(foot)
	for t: Transform3D in spots.get("windmill", []): var s := Mats.prop("windmill_sails"); s.transform = t * Transform3D(Basis.IDENTITY, Vector3(0, 10.4, 3.5)); add_child(s); sails.append(s)

# prop: land, how many, how far you can see it, how clumped, size from and to, and where: "" anywhere open, or beside one of the things already there
const DRESS := [["votives", 0, 60, 70, 0.0, .9, 1.2, "grave0,grave1,grave2,grave3"], ["heather", 0, 1500, 62, .5, .8, 1.35, ""], ["poppies", 1, 1100, 60, .54, .9, 1.3, ""], ["sunflowers", 1, 110, 100, .5, .85, 1.15, ""], ["washing", 1, 16, 110, 0.0, .95, 1.05, "house_a,house_b,house_c"], ["foxfire", 2, 150, 70, .42, .8, 1.5, ""], ["toadstools", 2, 420, 45, .45, .8, 1.5, ""],
	["crystals", 3, 90, 130, .5, .7, 1.5, ""], ["prayer_flags", 3, 22, 130, 0.0, .95, 1.15, "shrine,standing_stone,ruin_pillar"], ["roses", 4, 170, 80, 0.0, .8, 1.25, "cityhouse_a,cityhouse_b,house_b,statue,shrine"], ["lavender", 4, 1200, 62, .5, .85, 1.25, ""], ["obsidian", 5, 150, 120, .46, .7, 1.7, ""], ["leavings", 5, 90, 90, .4, .85, 1.15, ""]]
const GROWN := ["heather", "poppies", "sunflowers", "foxfire", "toadstools", "lavender"]
var by_road := {}  # squares of ground too near a road to put anything on
# what grows on each shore and nowhere else: what, where, how many, how near and how far, how low and how high, how small and how big, from how far off
const COAST := [["lilypads", "weir", 54, 7, 46, -3.2, -.3, .8, 1.4, 90], ["pumpkins", "fair", 30, 13, 40, .8, 30, .75, 1.25, 110], ["rowan", "sawyer", 22, 13, 44, .8, 40, .85, 1.35, 170], ["iceflower", "harbour", 150, 8, 48, .2, 30, .8, 1.7, 70], ["lilies", "kings", 170, 8, 46, .6, 40, .8, 1.25, 80], ["ironthistle", "engine", 120, 9, 50, .5, 40, .8, 1.45, 90], ["thrift", "isle", 260, 5, 46, .3, 30, .8, 1.7, 70]]
const CLEAR := {"fair": [[-24, 19, 6], [-18, 19, 6], [10, 18, 4], [16, 19, 4], [0, 10, 4], [-20, 28, 5], [-13, 28, 5], [-6, 28, 5], [1, 28, 5], [8, 28, 5], [15, 28, 5], [21, 28, 5]], "sawyer": [[4, 17, 7], [9, 17, 6], [-8, 8, 2], [8, -16, 2], [1, -4, 2], [3, 12, 2], [-11, -12, 2], [9, 4, 2]], "harbour": [[-6, 3, 9], [-14, 12, 3]]}  # and where it had better not
func _coast(foot: Dictionary) -> void:
	for D: Array in COAST:
		var P: Dictionary = {}; for q in info.pois: if q.id == D[1]: P = q
		var rn := RandomNumberGenerator.new(); rn.seed = absi((D[0] as String).hash()); var out: Array = []; var c := Vector2(P.x, P.z); var u := -c.normalized() if c.length() > 60 else Vector2(0, 1); var r := Vector2(u.y, -u.x)
		for tries in int(D[2]) * 16:
			if out.size() >= int(D[2]): break
			var g := rn.randf() * TAU; var R := sqrt(rn.randf_range(D[3] * D[3], D[4] * D[4])); var q := c + Vector2(sin(g), cos(g)) * R; var y := h(q.x, q.y); var a := (q - c).dot(r); var b := (q - c).dot(u)
			if y < D[5] or y > D[6] or absf(a) < 3.4 and b > -8.0 or grad(q.x, q.y).length() > .7 or by_road.has(Vector2i(roundi(q.x / 1.5), roundi(q.y / 1.5))) or push(q, .7).distance_squared_to(q) > .001 or CLEAR.get(D[1], []).any(func(k): return Vector2(a - k[0], b - k[1]).length() < k[2]): continue
			out.append(Transform3D(Basis(Vector3.UP, rn.randf() * TAU).scaled(Vector3.ONE * rn.randf_range(D[7], D[8])), Vector3(q.x, maxf(y - .03, .01), q.y)))
		_lay(D[0], out, D[9], foot)
func _dress(foot: Dictionary) -> void:
	## what makes one field different from the next. It is the same every time, because the numbers start from the same place
	for rd in info.roads: for i in rd.size() - 1:
		var a := Vector2(rd[i][0], rd[i][1]); var b := Vector2(rd[i + 1][0], rd[i + 1][1]); var L := a.distance_to(b)
		for k in int(L / 1.5) + 1: var q := a.lerp(b, minf(k * 1.5 / maxf(L, .1), 1.0)); for x in range(-2, 3): for y in range(-2, 3): var c := Vector2i(roundi(q.x / 1.5) + x, roundi(q.y / 1.5) + y); by_road[c] = mini(by_road.get(c, 9), maxi(absi(x), absi(y)))
	var noise := FastNoiseLite.new(); noise.seed = 5; noise.frequency = .021; var towns := []; for p in info.camps + info.pois: towns.append(Vector2(p.x, p.z))
	var wild := func(x: float, z: float) -> bool: return not towns.any(func(q): return absf(q.x - x) < 23 and absf(q.y - z) < 23)  # nothing comes up through a street
	for D: Array in DRESS:
		var rn := RandomNumberGenerator.new(); rn.seed = absi((D[0] as String).hash()); var out: Array = []; var by := []
		for n in (D[7] as String).split(",", false): for t: Transform3D in spots.get(n, []): if region_at(t.origin.x, t.origin.z) == D[1]: by.append(t)
		for tries in int(D[2]) * 14:
			if out.size() >= int(D[2]): break
			var x := 0.0; var z := 0.0; var yaw := rn.randf() * TAU
			if D[7] != "":
				if by.is_empty(): break
				var t: Transform3D = by[rn.randi() % by.size()]; var far: float = {"votives": 1.0, "washing": 7.5, "prayer_flags": 5.0}.get(D[0], 4.6); var g := t.basis.get_euler().y + (rn.randf_range(-.3, .3) if D[0] == "votives" else rn.randf() * TAU); x = t.origin.x + sin(g) * far; z = t.origin.z + cos(g) * far
			else:
				var g := deg_to_rad(rn.randf_range(-31, 31) - 60.0 * D[1]); var r := rn.randf_range(205, 555); x = sin(g) * r; z = cos(g) * r
				if noise.get_noise_2d(x + int(D[1]) * 900.0 + (400.0 if D[0] in ["sunflowers", "toadstools", "leavings"] else 0.0), z) * .5 + .5 < D[4]: continue
			if by_road.has(Vector2i(roundi(x / 1.5), roundi(z / 1.5))) or region_at(x, z) != D[1] or h(x, z) < 1.3 or grad(x, z).length() > .5 or push(Vector2(x, z), .1 if D[0] == "votives" else .7).distance_squared_to(Vector2(x, z)) > .001: continue
			if D[0] in ["crystals", "obsidian", "washing", "prayer_flags"] and towns.any(func(q): return absf(q.x - x) < 13 and absf(q.y - z) < 13): continue
			if D[0] in GROWN and not wild.call(x, z): continue
			if D[0] in ["heather", "poppies", "lavender", "toadstools"]:  # these come in drifts
				for i in rn.randi_range(3, 7):
					var a := rn.randf() * TAU; var r := rn.randf_range(.7, 3.4); var u := x + sin(a) * r; var v := z + cos(a) * r * .7
					if not by_road.has(Vector2i(roundi(u / 1.5), roundi(v / 1.5))) and region_at(u, v) == D[1] and h(u, v) > 1.3 and grad(u, v).length() < .6 and wild.call(u, v) and push(Vector2(u, v), .3).distance_squared_to(Vector2(u, v)) < .001: out.append(Transform3D(Basis(Vector3.UP, a * 3.0).scaled(Vector3.ONE * rn.randf_range(D[5], D[6])), Vector3(u, h(u, v) - .03, v)))
			var s := rn.randf_range(D[5], D[6]); out.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3(x, h(x, z) - .03, z)))
		_lay(D[0], out, D[3], foot)
	var look := Vector2(info.grave[0], info.grave[1]) + Vector2(3.1, 5.6)  # where the title is seen from
	var posts := []; var side := 1.0  # lanterns, along every road the living still use
	for rd in info.roads:
		var run := 9.0
		for i in rd.size() - 1:
			var a := Vector2(rd[i][0], rd[i][1]); var b := Vector2(rd[i + 1][0], rd[i + 1][1]); run += a.distance_to(b); if run < 24.0: continue
			var d := (b - a).normalized(); var q := a + Vector2(-d.y, d.x) * 3.3 * side; if region_at(q.x, q.y) != 0 or h(q.x, q.y) < 1.2 or grad(q.x, q.y).length() > .5 or push(q, .5).distance_squared_to(q) > .001 or by_road.get(Vector2i(roundi(q.x / 1.5), roundi(q.y / 1.5)), 9) <= 1 or q.distance_to(look) < 7.0 or posts.any(func(t): return absf(t.origin.x - q.x) + absf(t.origin.z - q.y) < 14.0): continue
			run = 0.0; side = -side; posts.append(Transform3D(Basis(Vector3.UP, atan2(q.y - a.y, a.x - q.x)), Vector3(q.x, h(q.x, q.y), q.y)))
	_lay("crook", posts, 170, foot)
func _lay(n: String, ts: Array, far: float, foot: Dictionary) -> void:
	spots[n] = ts; if ts.is_empty(): return
	var me := Mats.prop_mesh(n); var ab := me.get_aabb(); var groups := {}; var side := side_of(n)
	for t: Transform3D in ts:
		var key := Vector2i(floori(t.origin.x / side), floori(t.origin.z / side)); if not groups.has(key): groups[key] = []
		groups[key].append(t); for c in foot.get(n, {}).get("circles", []): var p := t * Vector3(c[0], 0, c[1]); var s := t.basis.get_scale().x; add_circle(p.x, p.z, c[2] * s, t.origin.y + foot[n].h * s)
	for key in groups:
		if PETALS.has(n): _petals(me, groups[key], key, far, ab, n)
		else: _multi(me, groups[key], key, 0.0, far, ab, n)
func side_of(n: String) -> float: return 80.0 if FAR.has(n) else (16.0 if PETALS.has(n) else 160.0)  # trees and flowers change to their far selves a small square at a time, and never close by
func _petals(me: Mesh, ts: Array, key: Vector2i, far: float, ab: AABB, n: String) -> void:
	var close := _multi(me, ts, key, 0.0, PETALS[n], ab, n, 16.0); var light := Mats.prop_mesh(n + "_far"); _multi(light, ts, key, PETALS[n], far, ab, n, 16.0)
	if close.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: close.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _multi(light, ts, key, 0.0, PETALS[n], ab, n, 16.0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY  # nobody can count the petals of a shadow

# where the light comes from in each thing that has one: right, up, forward, strength, reach
const HUE := {"foxfire": Color(.25, 1.0, .8), "crystals": Color(.4, .7, 1.0), "obsidian": Color(1, .36, .1), "pumpkins": Color(1, .55, .15), "ironthistle": Color(1, .4, .1)}
const GLOW := {"crook": [.4, 1.9, 0, 1.7, 9], "votives": [0, .5, 0, .8, 4.5], "foxfire": [0, .6, 0, .7, 5], "pumpkins": [0, .5, .7, 1.3, 5], "ironthistle": [0, 1.0, 0, .5, 4], "crystals": [0, .9, 0, 1.1, 6], "lamp_post": [.6, 2.3, 0, 2.6, 10], "brazier": [0, 1.7, 0, 3.0, 11], "campfire": [0, .9, 0, 3.0, 11], "house_a": [0, 1.9, 5.2, 1.3, 8], "house_b": [0, 1.9, 5.7, 1.3, 8], "house_c": [0, 1.9, 4.5, 1.2, 8], "cityhouse_a": [0, 2.2, 6.0, 1.2, 9], "cityhouse_b": [0, 2.2, 5.3, 1.2, 9], "barn": [0, 2.2, 8.2, 1.0, 8], "keep_tower": [0, 4.6, 5.6, 2.2, 12], "chapel": [0, 5.2, 12.0, 2.2, 14], "lodge": [0, 2.0, 5.2, 1.8, 10], "windmill": [0, 3.2, 4.6, 1.2, 8], "college": [0, 3.4, 9.4, 2.2, 14], "town_row": [0, 2.4, 6.4, 1.5, 11], "star_tower": [0, 2.6, 6.2, 1.4, 9], "cloister": [0, 2.4, .4, 1.6, 7], "orrery": [0, 4.2, 0, 2.0, 11], "observatory": [0, 4.0, 9.2, 2.0, 14], "big_tent": [0, 2.4, 7.0, 2.4, 11], "bunting": [4, 3.3, .6, 1.3, 7], "keeper_hut": [0, 1.9, 3.9, 1.4, 8], "lighthouse": [1.4, 2.7, 6.0, 1.8, 9], "mausoleum": [0, 2.2, 7.6, 2.0, 12]}
func _lights() -> void:
	for n: String in GLOW:
		var g: Array = GLOW[n]
		for t: Transform3D in spots.get(n, []):
			var l := OmniLight3D.new(); l.position = t * Vector3(g[0], g[1], g[2]); l.light_energy = g[3] * (1.0 if region_at(l.position.x, l.position.z) in [1, 4] else 1.8); l.omni_range = g[4]; l.omni_attenuation = 1.25; l.light_specular = .35; l.light_volumetric_fog_energy = 1.6; l.distance_fade_enabled = true; l.distance_fade_begin = 48; l.distance_fade_length = 18; l.light_bake_mode = Light3D.BAKE_DISABLED; add_child(l); glows.append(l); l.set_meta("e", l.light_energy); if HUE.has(n): l.set_meta("hue", HUE[n])
			if n in ["brazier", "campfire"]: l.set_meta("fire", randf() * 9.0)
func _tint(p: Vector3) -> void:
	## the light in a taken house is not the same light
	fires.clear()
	for l in glows:
		if absf(l.position.x - p.x) > 70.0 or absf(l.position.z - p.z) > 70.0: continue
		if l.has_meta("fire"): fires.append(l)
		var c := corrupt(l.position.x, l.position.z); l.light_color = (l.get_meta("hue", Color(1, .7, .4)) as Color).lerp(Fx.SOUL.lerp(Color(.72, .82, .86), .5), c); l.light_volumetric_fog_energy = lerpf(1.6, .55, c); if not l.has_meta("fire"): l.light_energy = l.get_meta("e") * lerpf(1.0, .8, c)

func _multi(me: Mesh, ts: Array, key: Vector2i, r0: float, r1: float, ab: AABB, n: String, side := 160.0) -> MultiMeshInstance3D:
	var c := Vector3((key.x + 0.5) * side, 0, (key.y + 0.5) * side); c.y = (ts[0] as Transform3D).origin.y
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = me; mm.instance_count = ts.size(); var box := AABB()
	for i in ts.size(): var t: Transform3D = ts[i]; t.origin -= c; mm.set_instance_transform(i, t); var q := t * ab; box = q if i == 0 else box.merge(q)
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.position = c; mi.custom_aabb = box; mi.lod_bias = Mats.bias(n)
	# ranges are measured to the group centre, so small groups keep a margin
	if r0 > 0: mi.visibility_range_begin = r0 + (11.0 if PETALS.has(n) else 20.0)
	if r1 > 0: mi.visibility_range_end = r1 + (20.0 if FAR.has(n) else (11.0 if PETALS.get(n, 0.0) == r1 else 60.0))
	if n in ["fern", "mushrooms", "rock0", "flowers0", "flowers1", "flowers2", "drift"] or r0 > 0 and not PETALS.has(n): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if not nodes.has(n): nodes[n] = []
	nodes[n].append(mi); return mi

func _put(shape: Array, x: float, z: float, r: float) -> void:
	for i in range(floori((x - r) / HC), floori((x + r) / HC) + 1):
		for j in range(floori((z - r) / HC), floori((z + r) / HC) + 1):
			var k := i * 4096 + j
			if not cells.has(k): cells[k] = []
			cells[k].append(shape)
			if shape[8] != "":
				if not marks.has(shape[8]): marks[shape[8]] = {}
				marks[shape[8]][k] = true
func add_circle(x: float, z: float, r: float, top := 99.0, id := "") -> void: var s := [0, x, z, r, 0.0, 1.0, 0.0, top, id]; _put(s, x, z, r + 1.6)
func add_box(x: float, z: float, hx: float, hz: float, yaw: float, top := 99.0, id := "") -> void: var s := [1, x, z, hx, hz, cos(yaw), sin(yaw), top, id]; _put(s, x, z, Vector2(hx, hz).length() + 1.6)
func remove(id: String) -> void:
	open[id] = true
	for k in marks.get(id, {}): cells[k] = cells[k].filter(func(s): return s[8] != id)
	marks.erase(id)

func dry(p: Vector3, to: Vector3) -> Vector3:
	## as near to p as anybody could stand without swimming
	for i in 11: var q := p.lerp(to, i * .1); if h(q.x, q.z) > -.7: return q
	return to
func settle(p: Vector2, r: float) -> Vector2:
	## the nearest place somebody can stand: out of one wall, and not into the next
	for i in 24:
		var q := push(p, r)
		if push(q, r).distance_squared_to(q) < .0004: return q
		var a := i * 2.4; p = q + Vector2(sin(a), cos(a)) * (.8 + i * .35)
	return push(p, r)
func push(p: Vector2, r: float) -> Vector2:
	var c: Array = cells.get(floori(p.x / HC) * 4096 + floori(p.y / HC), [])
	for s in c:
		var dx: float = p.x - s[1]; var dz: float = p.y - s[2]
		if s[0] == 0:
			var R: float = s[3] + r; var d2 := dx * dx + dz * dz
			if d2 < R * R: var d := sqrt(d2); p = Vector2(s[1], s[2]) + (Vector2(dx, dz) / d if d > 0.001 else Vector2.RIGHT) * R
		else:
			var lx: float = dx * s[5] - dz * s[6]; var lz: float = dx * s[6] + dz * s[5]; var ex: float = s[3] + r - absf(lx); var ez: float = s[4] + r - absf(lz)
			if ex > 0 and ez > 0:
				if ex < ez: lx += ex if lx >= 0 else -ex
				else: lz += ez if lz >= 0 else -ez
				p = Vector2(s[1] + lx * s[5] + lz * s[6], s[2] - lx * s[6] + lz * s[5])
	return p

func inside(x: float, y: float, z: float, r := 0.0) -> bool:
	if y < h(x, z): return true
	for s in cells.get(floori(x / HC) * 4096 + floori(z / HC), []):
		if y > s[7]: continue
		var dx: float = x - s[1]; var dz: float = z - s[2]
		if s[0] == 0:
			if dx * dx + dz * dz < (s[3] + r) * (s[3] + r): return true
		elif absf(dx * s[5] - dz * s[6]) < s[3] + r and absf(dx * s[6] + dz * s[5]) < s[4] + r: return true
	return false

func walk(p: Vector3, d: Vector2, r: float, fly := false) -> Vector3:
	## collide-and-slide on the heightfield
	var q := Vector2(p.x, p.z); var L := d.length()
	if L < 0.00001: var s := push(q, r); return at(s.x, s.y)
	var n := q + d; var g := grad(n.x, n.y); var gl := g.length()
	if gl > (1.9 if fly else 1.02) and g.dot(d) > 0: var u := g / gl; d -= u * d.dot(u) * 1.02; n = q + d
	n = push(n, r); n = push(n, r)
	if n.length_squared() > 7000.0 and region_at(n.x, n.y) != region_at(q.x, q.y) and not may_cross(n):
		var rad := q.normalized(); n = q + rad * d.dot(rad)  # slide along the border
		n = push(n, r)
		if region_at(n.x, n.y) != region_at(q.x, q.y): n = q
	if h(n.x, n.y) < -0.75:
		var gg := grad(n.x, n.y).normalized(); n = q + d - gg * minf(0.0, d.dot(gg))
		if h(n.x, n.y) < -0.9: n = q
	return at(n.x, n.y)

func may_cross(p: Vector2) -> bool:
	## lands meet only at the passes, and only once the ward there is broken
	for g in info.wards: if Vector2(g.x - p.x, g.z - p.y).length_squared() < 625.0: return open.has(g.id)
	return false

func clear(a: Vector3, b: Vector3, step := 1.0) -> bool:
	var n := maxi(1, int(a.distance_to(b) / step))
	for i in range(1, n): var p := a.lerp(b, float(i) / n); if inside(p.x, p.y, p.z): return false
	return true

# ------------------------------------------------------------------ grass and water
func _clump(blades: int, hgt: float, wid: float, spread: float, segs: int, wheat := false) -> ArrayMesh:
	var v := PackedVector3Array(); var u := PackedVector2Array(); var u2 := PackedVector2Array(); var ix := PackedInt32Array(); var rn := RandomNumberGenerator.new(); rn.seed = 5
	for b in blades:
		var a := rn.randf() * TAU; var o := Vector3(cos(a), 0, sin(a)) * sqrt(rn.randf()) * spread; var f := rn.randf() * TAU; var s := Vector3(cos(f), 0, sin(f)); var l := Vector3(-s.z, 0, s.x) * rn.randf_range(0.1, 0.45) * hgt; var H := hgt * rn.randf_range(0.65, 1.1); var k := v.size()
		for i in segs:
			var t := i / float(segs); var w := wid * (1.0 - t * 0.55); var c := o + Vector3(0, H * t, 0) + l * t * t; v.append(c - s * w); v.append(c + s * w); u.append(Vector2(0, t)); u.append(Vector2(1, t)); var q := k + i * 2
			if i < segs - 1: ix.append_array([q, q + 1, q + 3, q, q + 3, q + 2])
			else: ix.append_array([q, q + 1, q + 2])
		v.append(o + Vector3(0, H, 0) + l); u.append(Vector2(0.5, 1))
		var own := Vector2(rn.randf(), f + (10.0 if b > 5 else 0.0)); while u2.size() < v.size(): u2.append(own)  # no two blades alike. And which way it is wide, and whether it is one of those that are only there when you are
		if wheat:
			var e := v.size(); var top := o + Vector3(0, H, 0) + l
			for q in [[-1, 0.0], [1, 0.0], [1, 1.0], [-1, 1.0]]: v.append(top + s * wid * 2.3 * q[0] + Vector3(0, -.13 + .34 * q[1], 0) + l * .25 * q[1]); u.append(Vector2(2, 1)); u2.append(Vector2(q[0], q[1]))
			ix.append_array([e, e + 1, e + 2, e, e + 2, e + 3])
	var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_TEX_UV] = u; ar[Mesh.ARRAY_TEX_UV2] = u2; ar[Mesh.ARRAY_INDEX] = ix; var nn := PackedVector3Array(); nn.resize(v.size()); nn.fill(Vector3.UP); ar[Mesh.ARRAY_NORMAL] = nn
	var me := ArrayMesh.new(); me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar); return me

func _wheat() -> ArrayMesh:
	## a clump of wheat to stand in: straws with a leaf or two that hangs, and ears with two sides to them, each leaning its own way
	var v := PackedVector3Array(); var u := PackedVector2Array(); var u2 := PackedVector2Array(); var ix := PackedInt32Array(); var rn := RandomNumberGenerator.new(); rn.seed = 11
	for b in 10:
		var a := rn.randf() * TAU; var o := Vector3(cos(a), 0, sin(a)) * sqrt(rn.randf()) * .40; var f := rn.randf() * TAU; var s := Vector3(cos(f), 0, sin(f)); var d := Vector3(-s.z, 0, s.x); var l := d * rn.randf_range(.04, .26); var H := rn.randf_range(.84, 1.12); var own := rn.randf(); var k := v.size()
		for i in 4:
			var t := i / 3.0; var c := o + Vector3(0, H * t, 0) + l * t * t; var w := .0062 - .0022 * t; v.append(c - s * w); v.append(c + s * w); u.append(Vector2(0, t)); u.append(Vector2(1, t)); var q := k + i * 2
			if i < 3: ix.append_array([q, q + 1, q + 3, q, q + 3, q + 2])
		while u2.size() < v.size(): u2.append(Vector2(own, f))
		for i in 1 + b % 2:
			var t := rn.randf_range(.28, .62); var c := o + Vector3(0, H * t, 0) + l * t * t; var g := rn.randf() * TAU; var e := Vector3(cos(g), 0, sin(g)); var n := Vector3(-e.z, 0, e.x) * .008; var L := rn.randf_range(.16, .28); var q := v.size()
			for p in [[c, .5, t], [c + e * L * .45 + Vector3(0, L * .42, 0), 1.0, t + .1], [c + e * L * .85 + Vector3(0, L * .22, 0), .8, t + .12]]: v.append(p[0] - n * p[1]); v.append(p[0] + n * p[1]); u.append(Vector2(0, p[2])); u.append(Vector2(1, p[2]))
			v.append(c + e * L * 1.05 - Vector3(0, L * .12, 0)); u.append(Vector2(.5, t + .1)); ix.append_array([q, q + 1, q + 3, q, q + 3, q + 2, q + 2, q + 3, q + 5, q + 2, q + 5, q + 4, q + 4, q + 5, q + 6])
			while u2.size() < v.size(): u2.append(Vector2(own, g + PI * .5))
		var top := o + Vector3(0, H, 0) + l; var ax := (Vector3(0, 1, 0) + l * 1.9 + d * rn.randf_range(-.05, .5)).normalized(); var len := rn.randf_range(.16, .22)
		for x in [s, ax.cross(s).normalized()]:
			var e := v.size()
			for q in [[-1, 0.0], [1, 0.0], [1, 1.0], [-1, 1.0]]: v.append(top + x * .027 * q[0] + ax * (len * q[1] - .012)); u.append(Vector2(3, 1)); u2.append(Vector2(q[0], q[1]))
			ix.append_array([e, e + 1, e + 2, e, e + 2, e + 3])
	var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_TEX_UV] = u; ar[Mesh.ARRAY_TEX_UV2] = u2; ar[Mesh.ARRAY_INDEX] = ix; var nn := PackedVector3Array(); nn.resize(v.size()); nn.fill(Vector3.UP); ar[Mesh.ARRAY_NORMAL] = nn
	var me := ArrayMesh.new(); me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar); return me

# Grass lives on tiles that hop ahead of you as you walk. A tile is only drawn when something grows on it,
# it is near enough to see, and the camera faces it.
# spacing, reach, tile size, starts at, clump, wheat, height
const COVER := 160
var tiles: Array = []; var cover: PackedByteArray; var tended := Vector3.INF
func mow(L: Array) -> void:
	## short, in these few places
	for i in 5: mown[i] = L[i] if i < L.size() else Vector4(0, 0, -99, -99)
	for m in grass_mats: m.set_shader_parameter("mown", mown)
func _grass() -> void:
	for c in get_tree().get_nodes_in_group("grass"): c.queue_free()
	grass_mats.clear(); tiles.clear(); tended = Vector3.INF; var dens: float = [0.0, 0.6, 1.0, 1.35][Settings.grass]
	if dens <= 0: return
	cover = (info.cover as String).to_ascii_buffer()
	for g in [[0.42, 34.0, 10.5, 0.0, _clump(11, 0.62, 0.0115, 0.26, 3), false, 1.0], [1.0, 86.0, 21.0, 30.0, _clump(7, 0.8, 0.042, 0.6, 2), false, 1.05], [0.6, 25.0, 12.0, 0.0, _wheat(), true, 1.0], [0.74, 58.0, 14.8, 22.0, _clump(5, 1.15, 0.014, 0.36, 3, true), true, 1.0], [2.3, 165.0, 34.5, 52.0, _clump(8, 1.15, 0.062, 1.2, 2, true), true, 1.0]]:
		var n := int(round(g[2] / g[0] * sqrt(dens))); var sp: float = g[2] / n; var side := int(ceil(g[1] * 1.96 / g[2])) + 1; var span: float = side * g[2]; var mms: Array = []; var rn := RandomNumberGenerator.new(); rn.seed = 7
		for q in 4:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = g[4]; mm.instance_count = n * n; var buf := PackedFloat32Array(); buf.resize(n * n * 12); var k := 0
			for i in n:
				for j in n: buf[k] = 1; buf[k + 3] = (j + rn.randf()) * sp; buf[k + 5] = 1; buf[k + 10] = 1; buf[k + 11] = (i + rn.randf()) * sp; k += 12
			mm.buffer = buf; mms.append(mm)
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/grass.gdshader"); m.set_shader_parameter("mown", mown); m.set_shader_parameter("height_t", get_meta("height_t")); m.set_shader_parameter("splat1", data_tex("splat1")); m.set_shader_parameter("biome", data_tex("biome")); m.set_shader_parameter("fade0", g[1] * 0.72); m.set_shader_parameter("fade1", g[1] * 0.98); m.set_shader_parameter("near0", g[3]); m.set_shader_parameter("wheat", g[5]); m.set_shader_parameter("tall", g[6]); m.set_shader_parameter("fine", (.0062 if g[5] else .0115) if g[3] < 1.0 else 0.0); grass_mats.append(m)
		for i in side:
			for j in side:
				var mi := MultiMeshInstance3D.new(); mi.multimesh = mms[(i * 7 + j * 3) % 4]; mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visible = false; mi.add_to_group("grass"); add_child(mi)
				tiles.append([mi, Vector2(j, i) * g[2], span, g[2], g[1] * .98, g[3] - 3.0, 2 if g[5] else 1, Vector2.INF, false])
func _grows(p: Vector2, size: float, bit: int) -> bool:
	## does anything of this kind grow on the square at p
	var c := SIZE / COVER; var i0 := int((p.y + SIZE * .5) / c); var j0 := int((p.x + SIZE * .5) / c)
	for i in range(maxi(i0, 0), mini(int((p.y + size + SIZE * .5) / c), COVER - 1) + 1):
		for j in range(maxi(j0, 0), mini(int((p.x + size + SIZE * .5) / c), COVER - 1) + 1): if cover[i * COVER + j] & bit: return true
	return false
func _tend(c: Vector3, wheat: bool) -> void:
	## move the grass tiles with the camera and hide the ones with nothing to show
	if tended.distance_squared_to(c) < 1.0: return
	tended = c; var o := Vector2(c.x, c.z)
	for t in tiles:
		var s: float = t[3]; var half := Vector2(s, s) * .5; var b: Vector2 = t[1] + half; var p: Vector2 = t[1] + ((o - b) / t[2] + Vector2(.5, .5)).floor() * t[2]; var mi: MultiMeshInstance3D = t[0]
		if p != t[7]:
			t[7] = p; t[8] = _grows(p, s, t[6])
			if t[8]:
				var lo := 1e9; var hi := -1e9
				for i in 5: for j in 5: var q := h(p.x + j * s * .25, p.y + i * s * .25); lo = minf(lo, q); hi = maxf(hi, q)
				var pad := s * .3; mi.position = Vector3(p.x, 0, p.y); mi.custom_aabb = AABB(Vector3(-1.5, lo - pad, -1.5), Vector3(s + 3.0, hi - lo + pad * 2 + 2.0, s + 3.0))
		var d := (p + half - o).abs(); var near := Vector2(maxf(d.x - half.x, 0), maxf(d.y - half.y, 0)).length(); var far := (d + half).length()
		mi.visible = t[8] and near < t[4] and far > t[5] and (wheat or t[6] == 1)

func _water() -> void:
	var w := MeshInstance3D.new(); var p := PlaneMesh.new(); p.size = Vector2(560, 560); w.mesh = p; var m := ShaderMaterial.new(); m.shader = load("res://shaders/water.gdshader"); m.set_shader_parameter("height_t", get_meta("height_t")); w.material_override = m; w.position.y = 0.0; w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(w)
