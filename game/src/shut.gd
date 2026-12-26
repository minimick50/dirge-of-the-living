class_name Shut extends Node
## Tallowcross. They shut the gates themselves, from the inside, so that nobody else would get it

const LV := 14
const NAMES := ["", "The Long Fence", "Tallow Row", "The Pits", "Saint Orrin's", "The Passing Bell"]
const SUBS := ["", "Nobody in, and nobody out", "Bring out your dead", "They have stopped putting up names", "Please do not shout", "Once for each"]
# which way the cart goes, down one side and across and down the other
const ROAD := [Vector2(-14, 41), Vector2(-14, 9), Vector2(-9, 2.5), Vector2(9, -2.5), Vector2(14, -9), Vector2(14, -38)]
# the doors: how far along, which side, what is behind it, and what may be said to them
const DOORS := [
	[8.0, -1, "two", []], [15.0, 1, "rats", []], [23.0, -1, "deny", ["\"There is.\"   (one more for the cart)", "\"Then I am sorry to have troubled you.\"   (leave them)"]], [31.0, 1, "sorry", []],
	[60.0, -1, "wait", ["Sit down with him.   (it will take a while)", "\"I have got a round to do.\"   (put him on the cart)"]], [68.0, 1, "basket", []], [76.0, -1, "surgeons", []], [84.0, 1, "five", []]]
const PITS := [Vector3(-23, 0, 14), Vector3(22, 0, 4), Vector3(-10, 0, -16)]
const PAPERS := {1: ["Nailed to a post", "BY ORDER. Nobody is to go in. Nobody is to come out. Bread at noon, at the north basket. Do not touch the basket. Do not touch the rope.\n\nUnder it, in pencil: Tell Maudie that I can see her window from here, and I am going to stand where she can see me until it is over."],
	2: ["Chalked on a door", "2 taken Monday\n1 taken Tuesday\n1 taken Tuesday\nTHANK YOU FOR COMING\n\nand lower down, in another hand: there is nobody here now. there is some soap if you want it."],
	3: ["The sexton's book, the last page", "The ninth: 41. The tenth: 38. The eleventh: 44, and the priest.\nThe twelfth: I have stopped putting names. I asked Doctor Sorrel, and she said put them, so I am putting them on the other side of the page, very small.\n\nThe other side of the page is black."],
	4: ["Pinned up by the still, in very neat writing", "TWO SPOONS MORNING AND NIGHT. FINISH THE BOTTLE.\nIt does not matter if you feel better. FINISH THE BOTTLE.\nNine out of ten. I have checked it four times. Nine out of ten.\n\n   A. Sorrel"]}
var main: Node; var on := false; var q := 0; var t := 0.0; var beat := 0.0; var busy := false; var cleared := false; var foes: Array = []; var fires: Array = []; var foot := {}
var cart: Node3D; var s_ := 3.0; var len_ := 0.0; var pulling := false; var load_ := 0; var doors: Array = []; var loads: Array = []; var bell_t := 0.0; var wheel_t := 0.0
var pits: Array = []; var valves: Array = []; var still: Node3D; var censers: Array = []; var boss: Boss; var leaves: Node3D; var chief: Unit; var ended := false; var gate_p := Vector3.ZERO; var way_ := Vector3.FORWARD

func at(x: float, y: float, z: float) -> Vector3: return Vector3(Deep.X0 + x, Deep.Y + y, z)
func done() -> bool: return Game.has("tc_done")
func far() -> int: return clampi(int(Game.flags.get("tc_q", 1)), 1, 5)
func rounds() -> int: return int(Game.flags.get("tc_rounds", 0))

func _ready() -> void: Game.levelled.connect(func(l: int): if l == LV and Game.main == main and not deep_(): get_tree().create_timer(7.0, false).timeout.connect(func(): main.hud.hint("There is a town at the far edge of the Ashfields that shut its own gates in the spring. It is on your map.", 11)))
func deep_() -> bool: return main.deep != null and main.deep.on
# ------------------------------------------------------------------ the gate, out in the Ashfields
func place() -> void:
	var o := Vector3(444, 0, 344); way_ = -Vector3(o.x, 0, o.z).normalized(); var yaw := atan2(way_.x, way_.z); var side := Vector3(way_.z, 0, -way_.x); gate_p = main.world.ground(o); main.places["tallow"] = gate_p; var W: World = main.world; W.remove("tallow"); W.open.erase("tallow"); var low := gate_p.y
	for s in [-20.8, -14.7, -8.5, 8.5, 14.7, 20.8]: low = minf(low, W.h(o.x + side.x * s, o.z + side.z * s))
	_out("tc_gate", Vector3(o.x, gate_p.y - .3, o.z), yaw); _out("tc_doors", Vector3(o.x, gate_p.y - .3, o.z) - way_ * .4, yaw)
	for s in [-20.8, -14.7, -8.5, 8.5, 14.7, 20.8]: var p: Vector3 = o + side * s; _out("tc_wall", Vector3(p.x, minf(W.h(p.x, p.z), gate_p.y) - .8, p.z), yaw)
	W.add_box(o.x, o.z, 24.0, 1.7, yaw, gate_p.y + 12, "tallow")
	for s in [-15.0, 15.0]: var p: Vector3 = o - way_ * 11.0 + side * s; _out("tc_skyline", Vector3(p.x, gate_p.y - 3.5, p.z), yaw + (.12 if s > 0 else -.12))
	for k in [["tc_sign", 7.0, 5.5, .3], ["tc_rope", 9.5, -4.0, .2], ["tc_rope", 9.5, 4.6, -.3], ["tc_censer", 4.5, -6.2, 0.0], ["tc_censer", 4.5, 6.6, 0.0], ["tc_lime", 8.0, -9.0, 1.1], ["tc_coffins", 3.4, 11.5, .4], ["tc_stack", 4.2, -12.0, 1.4]]: var p: Vector3 = W.ground(o + way_ * k[1] + side * k[2]); _out(k[0], p, yaw + k[3]); W.add_circle(p.x, p.z, .9 if k[0] != "tc_rope" else .3, p.y + 1.6, "tallow")
	for s in [-6.2, 6.6]: var p: Vector3 = W.ground(o + way_ * 4.5 + side * s); var l := OmniLight3D.new(); l.light_color = Color(1, .6, .25); l.light_energy = 2.4; l.omni_range = 10; l.distance_fade_enabled = true; l.distance_fade_begin = 70; l.add_to_group("state"); main.add_child(l); l.global_position = p + Vector3.UP * 2.6
	main.thing(gate_p + way_ * 3.4, 5.0, func(): return "Tallowcross   -   needs a level %d necromancer  (you are %d)" % [LV, Game.level] if Game.level < LV else ("Go in to Tallowcross" if far() == 1 and not done() else "Go in to Tallowcross   (%s)" % NAMES[far()]), go_in, func(): return true, Color(.7, .85, .3))
func _out(k: String, p: Vector3, yaw: float) -> void: var n := Mats.prop(k); n.add_to_group("state"); main.add_child(n); n.global_position = p; n.rotation.y = yaw
func go_in() -> void:
	if Game.level < LV: Sfx.ui("deny", -8); main.director.voice("ts1" if not Game.has("tc_saw") else "ts2"); Game.put("tc_saw"); return
	if busy or main.fight_hold > 0: Game.toast.emit("Not while you are fighting", "warn"); return
	var to := far()
	if to > 1:
		busy = true; get_tree().paused = true; var L := range(1, to + 1).filter(func(i): return done() or i in [1, to] or i == 2); if L.size() > 4: L = [2, 3, 4, 5]
		var c: int = await main.menu.choose("Which part of Tallowcross?", L.map(func(i): return NAMES[i] + ("   (the round)" if i == 2 and Game.has("tc_round") else "")) + ["Not now"]); get_tree().paused = false; busy = false
		if c >= L.size(): return
		to = L[c]
	main.deep.enter("shut", 0, to)
func air() -> void:
	var day := done() and int(Game.flags.tc_done) == 2
	var A: Dictionary = [{}, {"top": Color(.03, .035, .03), "hor": Color(.2, .15, .07), "sunc": Color(.75, .78, .6), "e": 0.74, "el": 24.0, "az": 150.0, "amb": Color(.4, .42, .35), "ae": 1.86, "fog": Color(.12, .11, .07), "fd": 0.0109},
		{"top": Color(.075, .06, .035), "hor": Color(.42, .27, .09), "sunc": Color(1.0, .72, .36), "e": 1.15, "el": 20.0, "az": 118.0, "amb": Color(.46, .4, .29), "ae": 1.66, "fog": Color(.23, .17, .08), "fd": 0.0102}, {"top": Color(.03, .04, .035), "hor": Color(.26, .28, .1), "sunc": Color(.8, .92, .62), "e": 0.94, "el": 30.0, "az": 210.0, "amb": Color(.42, .47, .35), "ae": 1.92, "fog": Color(.13, .15, .07), "fd": 0.0116},
		{"top": Color(.06, .05, .035), "hor": Color(.34, .24, .1), "sunc": Color(1, .8, .5), "e": 0.94, "el": 34.0, "az": 160.0, "amb": Color(.46, .41, .32), "ae": 1.73, "fog": Color(.19, .15, .08), "fd": 0.0088}, {"top": Color(.03, .025, .03), "hor": Color(.3, .13, .06), "sunc": Color(.9, .82, .7), "e": 1.08, "el": 38.0, "az": 200.0, "amb": Color(.38, .34, .33), "ae": 1.60, "fog": Color(.13, .09, .06), "fd": 0.0082}][q].duplicate()
	A.merge({"cloud": (A.hor as Color) * .7, "cov": .75, "st": .1, "au": 0.0, "di": 0.0, "v": .45})
	if day: for k in ["top", "hor", "sunc", "amb", "fog", "cloud"]: A[k] = (A[k] as Color).lerp(Color(1.0, .74, .5) * (.5 if k == "top" else .8), .45)
	if day: A.fd = .007; A.e = 1.5
	main.atmos.override = Atmos.profile(-1, A); main.atmos.sun.visible = true

# ------------------------------------------------------------------ putting it up
func _many(k: String, L: Array, shade := true) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = Mats.prop_mesh(k); mm.instance_count = L.size(); for i in L.size(): mm.set_instance_transform(i, L[i])
	var m := MultiMeshInstance3D.new(); m.multimesh = mm; m.lod_bias = Mats.bias(k); main.deep.add_child(m); m.global_position = at(0, 0, 0); if not shade: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
var stock := {}
func _lay(k: String, x: float, z: float, yaw := 0.0, s := 1.0, solid := true, dy := 0.0) -> void:
	## one more of something there are a lot of
	if not stock.has(k): stock[k] = []
	stock[k].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3(x, dy, z))); if solid: _solid(k, x, z, yaw, s)
func _solid(k: String, x: float, z: float, yaw: float, s: float) -> void:
	if foot.is_empty(): foot = JSON.parse_string(FileAccess.get_file_as_string("res://assets/footprints.json"))
	var f: Dictionary = foot.get(k, {}); var W: World = main.world; var c := cos(yaw); var n := sin(yaw)
	for b in f.get("boxes", []): W.add_box(Deep.X0 + x + (b[0] * c + b[1] * n) * s, z + (-b[0] * n + b[1] * c) * s, b[2] * s, b[3] * s, yaw + b[4], Deep.Y + f.h * s, "deep")
	for b in f.get("circles", []): W.add_circle(Deep.X0 + x + (b[0] * c + b[1] * n) * s, z + (-b[0] * n + b[1] * c) * s, b[2] * s, Deep.Y + f.h * s, "deep")
func _put(k: String, x: float, z: float, yaw := 0.0, s := 1.0, solid := true) -> MeshInstance3D:
	var n := Mats.prop(k); main.deep.add_child(n); n.global_transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), at(x, 0, z)); if solid: _solid(k, x, z, yaw, s)
	return n
func _ground(k: String, i0 := -8, i1 := 8, j0 := -8, j1 := 8) -> void:
	var L := []; for i in range(i0, i1 + 1): for j in range(j0, j1 + 1): L.append(Transform3D(Basis(Vector3.UP, (absi(i * 7 + j * 3) % 4) * PI / 2), Vector3(i * 6.0, 0, j * 6.0)))
	_many(k, L, false)
func _edge(x: float, z: float) -> void:
	for s in [-1, 1]: main.world.add_box(Deep.X0 + s * (x + 1), 0, 1.0, 46, 0, Deep.Y + 14, "deep"); main.world.add_box(Deep.X0, s * (z + 1), 46, 1.0, 0, Deep.Y + 14, "deep")
func _lamp(x: float, z: float, c := Color(1, .74, .34), e := 1.9) -> void: _lay("tc_lamp", x, z); main.deep.glow(at(x, 3.6, z), c, e, 12)
func _censer(x: float, z: float) -> void:
	_lay("tc_censer", x, z, x); main.deep.glow(at(x, 2.5, z), Color(1, .6, .25), 1.7, 9); var e := Fx.emitter({"n": 16, "loop": true, "pic": "smoke", "col": Color(.5, .46, .36, .34), "col2": Color(.2, .19, .16, 0), "speed": .5, "size": 1.7, "grav": .9, "add": false, "life": 4.0, "r": .2, "turb": .4, "grow": true}); main.deep.add_child(e); e.global_position = at(x, 2.0, z); e.emitting = true
func _fire(x: float, z: float) -> void: _lay("campfire", x, z); main.world.add_circle(Deep.X0 + x, z, .8, Deep.Y + 1, "deep"); fires.append(main.deep.glow(at(x, 1.3, z), Color(1, .55, .2), 2.6, 14))
func _folk(L: String, x: float, z: float, r := 3.0) -> Array:
	var o := []
	for i in L.length(): var a := i * 2.4 + x; var u := Field.spawn(Data.LETTER[L[i]], at(x + sin(a) * r * (.5 + .5 * (i % 2)), 0, z + cos(a) * r), Data.HUMAN, main.deep.level); u.rotation.y = randf() * TAU; foes.append(u); o.append(u)
	return o
func _sky(L: Array) -> void: for k in L: _lay("tc_skyline", k[0], k[1], k[2], 1.0, false, -1.0)
func build() -> void:
	var D: Deep = main.deep; on = true; q = clampi(D.depth, 1, 5); D.goal = "shut"; D.rooms[0]["mid"] = at(0, 0, 0); stock = {}; main.world.remove("shutdoor"); main.world.open.erase("shutdoor"); foes = []; fires = []; doors = []; pits = []; valves = []; censers = []; loads = []; cart = null; boss = null; still = null; leaves = null; chief = null; ended = false; cleared = done(); pulling = false; busy = false; t = 0.0; s_ = 4.0; load_ = 0
	match q:
		1: _fence()
		2: _row()
		3: _pits()
		4: _orrins()
		5: _bell()
	for k in stock: _many(k, stock[k], not k in ["tc_skyline", "tc_shroud", "tc_garland"])
	stock = {}
	var ash := Fx.emitter({"n": 70, "loop": true, "col": Color(.75, .7, .6, .5), "speed": .3, "size": .06, "grav": -.25, "add": false, "life": 9.0, "disc": 26.0, "turb": .7}); D.add_child(ash); ash.global_position = D.start_at + Vector3.UP * 7.0; ash.emitting = true; fires.append(ash)
func _door(p: Vector3, r: float, on_: Callable) -> void:
	var to := q + 1; main.deep.thing(p, r, func(): return "Go on   (%s)" % NAMES[to], func(): move_on(to), on_, Color(.7, .95, .3))
func _back(p: Vector3) -> void: main.deep.thing(p, 3.6, "Leave Tallowcross", func(): main.deep.leave(), func(): return main.fight_hold <= 0 and not busy and not pulling, Color(.6, .72, .95))
func _paper(x: float, z: float, yaw := 0.0) -> void:
	_lay("tc_sign", x, z, yaw); var i := q; main.deep.thing(at(x, 0, z) + Vector3(sin(yaw), 0, cos(yaw)) * .8, 2.4, "Read it", func(): main.menu.leaf(PAPERS[i][0], PAPERS[i][1]), func(): return not pulling, Color(.8, .75, .6))
func move_on(to: int) -> void:
	if busy or main.deep.busy: return
	busy = true; Game.put("tc_q", maxi(far(), to)); Game.player.control = false; Sfx.ui("ward_break", -10); await main.hud.fade(1, .6).finished; Game.toast.emit("%s is behind you" % NAMES[q], "soul"); Game.gain(int(Data.need(Game.level) * .08)); await main.deep.floor_(to); busy = false; Game.save_game(); greet()
func begin() -> void: greet()
func greet() -> void:
	if not Game.has("tc_in%d" % q) and not done(): Game.put("tc_in%d" % q); main.director.voice(["", "ts3", "tr1", "tp1", "or1", ""][q])
	if q == 5 and not done(): _meet()

# ------------------------------------------------------------------ one: the fence
func _fence() -> void:
	_ground("tc_mud"); _edge(41, 42); main.deep.start_at = at(0, 0, 37); _back(at(0, 0, 40))
	for x in [-39.0, -32.9, -26.8, -20.7, -14.6, -8.5, 8.5, 14.6, 20.7, 26.8, 32.9, 39.0]: _lay("tc_wall", x, -36)
	_lay("tc_gate", 0, -36); leaves = _put("tc_doors", 0, -36.4, 0, 1, false); main.world.add_box(Deep.X0, -36.4, 2.7, .5, 0, Deep.Y + 7, "shutdoor"); _sky([[-30, -47, .1], [0, -49, 0], [30, -47, -.1]])
	for x in range(-12, 13, 3): if absi(x) > 2: _lay("tc_rope", x * 1.05, 22, .06 * x); _lay("tc_rope", x * 1.05, -2, -.04 * x)
	for k in [[-20, 13, .5], [-26, 6, .9], [21, 14, -.6], [28, 7, -1.0], [-24, -14, .4], [24, -13, -.5], [-31, -20, .7], [32, -21, -.6]]: _lay("tc_tent", k[0], k[1], k[2])
	for k in [[-14, 12], [15, 10], [-15, -16], [15, -17]]: _fire(k[0], k[1])
	for k in [[-7, -29], [7, -29], [-5, 24], [5, 24]]: _censer(k[0], k[1])
	for k in [["tc_lime", -31, 16, .4], ["tc_stack", -34, -6, .2], ["tc_stack", -34, -9.5, .1], ["tc_coffins", 34, -4, 1.2], ["crate", 18, 7, .3], ["crate", 19, 6.4, .9], ["barrel", 17.2, 6.4, 0], ["barrel", -18, 8, 0], ["cart", -9, -20, .7], ["deadtree0", -37, 28, 0], ["deadtree1", 36, 26, 1], ["deadtree2", 31, 33, 2], ["deadtree0", -28, 34, 3], ["tc_lime", 11, -27, 2.0], ["gibbet", 27, 27, -.6]]: _lay(k[0], k[1], k[2], k[3])
	for i in 9: _lay("grave%d" % (i % 4), -36 + (i % 3) * 2.5, 4 + (i / 3) * 3.0, .2 * i - .8)
	for k in [["barricade", -8, 13, .2], ["barricade", 9, 12, -.3], ["barricade", -9, -11, .1], ["barricade", 8, -10, -.2], ["stakes", -21, 24, .3], ["stakes", 21, 24, -.3], ["stakes", -27, 24, .1], ["stakes", 28, 23, -.1], ["tc_tent", -11, 30, 1.2], ["tc_tent", 14, 31, -1.3], ["tc_tent", -34, 20, 1.4], ["tc_tent", 35, 9, -1.5], ["brazier", -4.5, 14, 0], ["brazier", 4.5, 4, 0], ["brazier", -5, -8, 0], ["brazier", 5, -18, 0], ["log_pile", -26, -4, .8], ["crate", -12.6, 26.6, .4], ["crate", -13.4, 27.3, 1.0], ["barrel", 12, 27.6, 0], ["barrel", 11.2, 28.4, 0], ["cart", 22, 1, 2.2], ["tc_rope", -21, -29, .2], ["tc_rope", -16, -28, -.1], ["tc_rope", 17, -28, .1], ["tc_rope", 22, -29, -.2], ["tc_basket", -14.6, -34.6, 0], ["tc_coffins", -30, -30, .3], ["tc_stack", 30, -31, .1], ["signpost", 3.6, 33, .4], ["deadtree1", -39, -26, 1], ["deadtree2", 38, -28, 2], ["deadtree0", 38, 16, 0], ["tc_sign", -4.4, 9, -.2], ["tc_sign", 4.6, -21.4, .2]]: _lay(k[0], k[1], k[2], k[3], 1.0, k[0] != "tc_basket")
	for k in [[-4.5, 14], [4.5, 4], [-5, -8], [5, -18]]: fires.append(main.deep.glow(at(k[0], 1.8, k[1]), Color(1, .55, .2), 2.0, 11))
	_paper(3.4, 28, .1); _door(at(0, 0, -33.4), 4.4, func(): return cleared and not busy)
	if done(): _open(true); return
	_folk("oogy", -14, 14); _folk("oogi", 16, 12); _folk("aohh", 0, 2, 5.0); _folk("oodg", -15, -14); _folk("ooiag", 16, -15)
	chief = _folk("o", 0, -24)[0]; chief.make_elite("Captain Ferrow", "stone"); _folk("oo", 0, -26, 3.0)
func _open(now := false) -> void:
	cleared = true; main.world.remove("shutdoor"); if leaves == null: return
	main.deep._cells()
	if now: leaves.position.y -= 6.4; return
	Sfx.at("quake", leaves.global_position, 2, .8); Fx.shake(.4); Fx.dust(leaves.global_position, 4, 40); leaves.create_tween().tween_property(leaves, "position:y", leaves.position.y - 6.4, 2.6).set_ease(Tween.EASE_IN_OUT)

# ------------------------------------------------------------------ two: the row, and the cart
func path(s: float) -> Array:
	## where that is, and which way it is going
	var L := s
	for i in ROAD.size() - 1:
		var a: Vector2 = ROAD[i]; var b: Vector2 = ROAD[i + 1]; var d := a.distance_to(b); if L <= d or i == ROAD.size() - 2: return [a.lerp(b, clampf(L / d, 0, 1)), (b - a).normalized()]
		L -= d
	return [ROAD[-1], Vector2.UP]
func whole() -> float: return range(ROAD.size() - 1).reduce(func(a, i): return a + (ROAD[i] as Vector2).distance_to(ROAD[i + 1]), 0.0)
func _row() -> void:
	_ground("tc_ground"); _edge(44, 43); len_ = whole(); var H := ["tc_house_a", "tc_house_b", "tc_house_c", "tc_house_d"]; var n := 0; main.deep.start_at = at(-14, 0, 39); _back(at(-14, 0, 41.5))
	for i in 5: for s in [[-22.6, PI / 2, 36.6 - i * 6.3], [-5.4, -PI / 2, 36.6 - i * 6.3], [22.6, -PI / 2, -36.6 + i * 6.3], [5.4, PI / 2, -36.6 + i * 6.3]]: _lay(H[(n * 3 + i) % 4], s[0], s[2], s[1]); n += 1
	for k in [[-22.6, -12.6, 0], [-16.2, -12.9, 0], [-9.8, -12.6, 0], [-3.2, -12.9, 0], [3.2, 12.9, PI], [9.8, 12.6, PI], [16.2, 12.9, PI], [22.6, 12.6, PI], [-29.0, -4.0, PI / 2], [29.0, 4.0, -PI / 2], [-29.0, 3.0, PI / 2], [29.0, -3.2, -PI / 2]]: _lay(H[n % 4], k[0], k[1], k[2]); n += 1
	_sky([[-36, 26, PI / 2], [36, -26, -PI / 2], [-26, -26, .1], [26, 26, PI], [2, 32, PI / 2], [-2, -32, -PI / 2], [-14, 50, PI], [14, -50, 0], [-12, -30, 0], [12, 30, PI]])
	for k in [[-18.2, 33], [-9.8, 24], [-18.2, 14], [-10, -7.4], [10, 7.4], [18.2, -14], [9.8, -24], [18.2, -33]]: _lamp(k[0], k[1])
	for z in [31.0, 19.0, -17.0, -29.0]: _lay("tc_garland", -14 if z > 0 else 14, z, 0, 1.0, false)
	_lay("tc_saint", 3.5, 6.0, PI * .9); _lay("tc_pump", -6.5, -6.0, .4); _censer(-20, 2); _censer(20, -2); _lay("tc_coffins", -18.6, 27.4, .1); _lay("tc_coffins", 18.8, -21, 1.6); _lay("barrel", -9.7, 34, 0); _lay("crate", 9.6, -13, .4); _lay("tc_lime", -23, -7, .9); _lay("tc_rope", 23.6, 7.2, PI / 2); _lay("tc_stack", 24.6, -6.6, .3); _paper(-19.4, 7.4, .6)
	for k in [[-9.9, 28.2, 0], [9.9, -30.8, 0]]: _lay("tc_basket", k[0], k[1], .5, 1.0, false)
	for i in DOORS.size(): var d: Array = DOORS[i]; var c: Array = path(d[0]); var w: Vector2 = c[1]; var side := Vector2(-w.y, w.x) * float(d[1]); var p: Vector2 = c[0] + side * 4.7; doors.append({"i": i, "s": d[0], "p": at(p.x, 0, p.y), "k": d[2], "done": false})
	_door(at(14, 0, -40.6), 4.4, func(): return Game.has("tc_round") and not busy and not pulling); _lay("tc_rope", 11, -41.4); _lay("tc_rope", 17, -41.4)
	cart = _put("tc_cart", 0, 0, 0, 1, false); for i in 14: var b := Mats.prop("tc_shroud"); cart.add_child(b); b.position = Vector3([-.45, 0, .45][i % 3], 1.35 + .24 * (i / 3), -.15 + .08 * (i % 2)); b.rotation.y = (PI if i % 2 else 0.0) + .1 * sin(i * 3.0); b.visible = false; loads.append(b)
	if Game.has("tc_round"): var K := ["two", "rats", "deny", "sorry", "basket", "surgeons", "five", "nobody", "nobody"]; for d in doors: d.k = K.pick_random() if not done() or int(Game.flags.tc_done) == 1 else ["nobody", "basket", "nobody", "soup", "rats"].pick_random()
	_seat(); main.deep.thing(at(0, 0, 0), 3.4, func(): return "Take the handles" if not pulling else "Let go of the handles", handles, func(): return not busy and not ended, Color(1, .8, .4)); cart.set_meta("thing", main.things[-1])
	for d in doors: main.deep.thing(d.p, 3.3, "Knock", func(): knock(d), func(): return not d.done and not busy and absf(s_ - float(d.s)) < 5.0, Color(1, .8, .4)); d["th"] = main.things[-1]
	main.deep.thing(at(14, 0, -36), 5.0, func(): return "Tip it out   (%d)" % load_, tip, func(): return not ended and not busy and s_ > len_ - 5.0, Color(.7, .95, .3))
	if not Game.has("tc_round"): _folk("oog", -14, 20); _folk("eR", 0, 0, 3.0)
	else: _folk("oo", 0, 2, 4.0)
func _seat() -> void:
	## the cart stands wherever it has got to
	var c: Array = path(s_ - 1.2); var w: Vector2 = c[1]; var ahead: Vector2 = path(s_ + 1.6)[0]; var v := (ahead - (path(maxf(s_ - 3.4, 0.0))[0] as Vector2)); var yaw := atan2(v.x, v.y) if v.length() > .1 else atan2(w.x, w.y); cart.global_position = at(c[0].x, 0, c[0].y); cart.rotation = Vector3(sin(s_ * 2.2) * .012, yaw, sin(s_ * 3.1) * .014); if cart.has_meta("thing"): var h := cart.global_position + Vector3(sin(yaw), 0, cos(yaw)) * 3.2; cart.get_meta("thing").pos = h
func handles() -> void:
	var p: Player = main.player
	if pulling: pulling = false; return
	pulling = true; p.dismount(); var c: Array = path(s_ + 2.0); p.global_position = at(c[0].x, 0, c[0].y); p.yaw = atan2(-c[1].x, -c[1].y); Sfx.at("crate", cart.global_position, -6)
	if main.wants_tips("tip_cart"): main.hud.hint("Walk, and it comes with you. Stop at the doors with a red cross on them, and knock. The dead will look after you while your hands are full.", 11)
	if not Game.has("tc_call"): Game.put("tc_call"); _call_out()
func _call_out() -> void: await main.director.say_("tr2"); await main.director.say_("mt1")
func _ring() -> void: Sfx.at("bell", cart.global_position, -4, 1.4); Fx.ring(cart.global_position + Vector3.UP * .1, 5, Color(1, .8, .4), .7)
func take_on(n: int) -> void:
	for i in n:
		if load_ < loads.size(): loads[load_].visible = true; loads[load_].scale = Vector3.ONE * .1; loads[load_].create_tween().tween_property(loads[load_], "scale", Vector3.ONE, .3)
		load_ += 1; Sfx.at("body", cart.global_position, -4); await get_tree().create_timer(.35, false).timeout
	Game.toast.emit("%d on the cart" % load_, "quest")
func knock(d: Dictionary) -> void:
	if busy or d.done: return
	busy = true; pulling = false; d.done = true; var p: Player = main.player; p.facing = atan2(d.p.x - p.global_position.x, d.p.z - p.global_position.z); Sfx.at("knock", d.p, 3); await get_tree().create_timer(1.0, false).timeout
	if not on: return
	if randf() < .5 or d.i < 2: await main.director.say_("mt1" if d.i % 2 else "mt2")
	var first := not Game.has("tc_round")
	match d.k:
		"two": await _says(first, "td1", "td_a"); await take_on(2)
		"rats": Sfx.at("rats", d.p, 4); Fx.dust(d.p, 1.6, 20); await _says(first, "td2", ""); for i in 8: var u := Field.spawn("rat", d.p + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)), Data.HUMAN, main.deep.level); u.awake = true
		"deny":
			await _says(first, "td3", "td_b"); var c := await _ask("\"There is nobody dead here.\"", DOORS[2][3])
			if c == 0: await main.director.say_("td3a"); await take_on(1); Game.put("tc_deny", 1)
			else: await main.director.say_("td3b"); Game.put("tc_deny", 2); Game.souls += 60 + 6 * Game.level; Game.toast.emit("Something is pushed under the door.   +%d souls" % (60 + 6 * Game.level), "soul")
		"sorry": await _says(first, "td4", "td_c"); await take_on(1); _ambush("lllll" if first else "lll")
		"wait":
			await main.director.say_("td5"); var c := await _ask("\"I was hoping that you could wait.\"", DOORS[4][3])
			if c == 0:
				p.control = false; await main.hud.fade(1, 1.2).finished; await main.director.say_("td5a"); await main.director.say_("td5b"); await main.hud.fade(0, 1.4).finished; p.control = true; Game.put("tc_sat"); if on: main.shore.serve("b_ossie", "Ossie Tull", "had a boat", "swift", main.deep.near(d.p))
			else: await main.director.say_("td5c"); await take_on(1); Game.points += 1; Game.toast.emit("+1 skill point", "soul")
		"basket":
			await _says(first, "td6", "td_d")
			if first: Game.give("ch34")
			else: Game.souls += 40 + 5 * Game.level; Game.toast.emit("+%d souls" % (40 + 5 * Game.level), "soul")
		"surgeons": await _says(first, "td7", ""); _ambush("dzz" if first else "dz"); await take_on(1)
		"five": await _says(first, "td8", "td_e"); await take_on(5 if first else 3)
		"nobody": await main.director.say_(["td_n1", "td_n2", "td_n3"].pick_random())
		"soup": await main.director.say_("td_s"); p.heal(Game.max_hp()); Game.put("tw_rest", Game.time + 420.0); Game.toast.emit("Soup.   10% more experience for a while", "soul")
	busy = false; main.deep._cells()
func _says(first: bool, a: String, b: String) -> void:
	if first and a != "": await main.director.say_(a)
	elif b != "": await main.director.say_(b)
func _ask(h: String, L: Array) -> int: get_tree().paused = true; var c: int = await main.menu.choose(h, L); get_tree().paused = false; return c
func _ambush(L: String) -> void:
	var c: Array = path(s_ + 12.0); for u in _folk(L, c[0].x, c[0].y, 2.6): u.awake = true; u.target = main.player
func tip() -> void:
	if busy or ended: return
	busy = true; ended = true; pulling = false; Sfx.at("crate", cart.global_position, 3); Fx.dust(cart.global_position, 2.6, 30); Fx.shake(.25); var first := not Game.has("tc_round")
	for b in loads: b.visible = false
	if first: await main.director.say_("mt3")
	var N := load_; var got := 0; Sfx.at("raise", cart.global_position, 3)
	for i in N:
		var a := i * 2.4; var p: Vector3 = main.deep.near(cart.global_position + Vector3(sin(a), 0, cos(a)) * (2.4 + .4 * i)); Fx.rise(p)
		if Forms.room("zombie") and got < 6: var nm := Data.person("peasant"); var e := {"kind": "zombie", "src": ["peasant", "peasant2", "woman"][i % 3], "name": nm.name, "epi": "came out when you called", "lv": 0, "kills": 8, "id": Game.next_id}; Game.next_id += 1; Game.roster.append(e); Field.conscript(e, p); Game.raised += 1; got += 1
		else: var u := Field.spawn("shade", p, Data.UNDEAD, Game.level); u.life = 40.0; u.appear()
		await get_tree().create_timer(.12, false).timeout
	var pay := N * (24 + 4 * Game.level); Game.souls += pay; Game.toast.emit("%d off the cart.   +%d souls" % [N, pay], "soul"); Game.flags["tc_rounds"] = rounds() + 1; Game.flags["tc_carried"] = int(Game.flags.get("tc_carried", 0)) + N; Game.gain(int(Data.need(Game.level) * (.2 if first else .07)))
	if first: Game.put("tc_round"); Game.give("st18"); await main.director.say_("tr3")
	elif rounds() == 5: Game.give("ch35")
	Game.changed.emit(); Game.save_game(); busy = false

# ------------------------------------------------------------------ three: the pits
func _pits() -> void:
	_ground("tc_mud"); _edge(41, 41); main.deep.start_at = at(14, 0, 36); _back(at(14, 0, 39.4))
	for i in 14: for k in [[-39.6 + i * 6.1, -40, 0], [-39.6 + i * 6.1, 40.5, PI]]: if not (k[2] > 0 and absf(k[0] - 14) < 3.5): _lay("tc_wall", k[0], k[1], k[2])
	for i in 13: _lay("tc_wall", -41, -36.6 + i * 6.1, PI / 2); _lay("tc_wall", 41, -36.6 + i * 6.1, -PI / 2)
	_sky([[-30, 51, PI], [8, 53, PI], [-52, 0, PI / 2], [52, 0, -PI / 2], [30, -52, 0]]); _lay("chapel", 12, -31, 0.0, 1.0, false); main.world.add_box(Deep.X0 + 12, -31, 4.6, 8.0, 0, Deep.Y + 9, "deep")
	for i in PITS.size():
		var p: Vector3 = PITS[i]; var yaw: float = [.2, -.15, .1][i]; _lay("tc_pit", p.x, p.z, yaw); main.world.add_box(Deep.X0 + p.x, p.z, 4.6, 2.9, yaw, Deep.Y + .8, "deep"); _lay("tc_lime", p.x + 7.2, p.z + 2.4, .7); _lay("tc_stack", p.x - 7.4, p.z + 1.0, 1.4 + yaw); main.deep.glow(at(p.x, 2.6, p.z), Color(.75, .95, .4), 1.6, 13); var d := Fx.emitter({"n": 14, "loop": true, "pic": "smoke", "col": Color(.8, .8, .76, .3), "col2": Color(.4, .4, .38, 0), "speed": .4, "size": 2.0, "grav": .2, "add": false, "life": 3.4, "disc": 3.4, "turb": .4, "grow": true}); main.deep.add_child(d); d.global_position = at(p.x, .8, p.z)
		var w := {"i": i, "p": at(p.x, 0, p.z), "k": 0.0, "end": Game.has("tc_pit%d" % i) or done(), "men": [], "d": d, "yaw": yaw}; pits.append(w); if w.end: continue
		w.men = _folk("iii", p.x, p.z, 6.4); for m in w.men: m.lag = 1e9; m.rotation.y = atan2(w.p.x - m.global_position.x, w.p.z - m.global_position.z); d.emitting = true
		_folk(["oog", "ood", "oodn"][i], p.x + (9.5 if i == 0 else -9.5), p.z + 5.0, 2.6)
	for i in 26: var x := -34.0 + (i % 9) * 2.9; var z := -34.0 + (i / 9) * 3.4; if x < 4: _lay("grave%d" % (i % 4), x, z, .3 * sin(i * 5.0), 1.0, i % 2 == 0)
	var rn := RandomNumberGenerator.new(); rn.seed = 7
	for i in 120:
		var x := rn.randf_range(-38, 38); var z := rn.randf_range(-36, 37); if absf(x - 14) < 4 and z > 20 or PITS.any(func(w): return Vector2(w.x - x, w.z - z).length() < 11.0) or Vector2(x - 12, z + 31).length() < 12.0 or x < -20 and z < -28 or x < 5 and z < -24: continue
		if i % 3: _lay(["grave0", "grave1", "grave3", "mound", "tc_shroud"][i % 5], x, z, rn.randf_range(-.3, .3), rn.randf_range(.85, 1.15), i % 5 < 3 and i % 2 == 0)
		else: _lay(["briars", "bush", "stump", "bone_pile"][i / 3 % 4], x, z, rn.randf() * TAU, rn.randf_range(.7, 1.1), false)
	for k in [["cypress", -30, 24], ["cypress", 34, 6], ["cypress", 30, -24], ["cypress", -2, 33], ["iron_fence", 8, 12], ["iron_fence", 11.4, 12], ["iron_fence", -14, 24], ["iron_fence", -17.4, 24], ["iron_fence", 14, -14], ["deadtree1", 4, 12], ["deadtree2", -32, 2], ["deadtree0", 12, -18]]: _lay(k[0], k[1], k[2], 0.0)
	for k in [["deadtree0", 32, 20], ["deadtree1", -34, 28], ["deadtree2", 33, -14], ["deadtree0", -36, -10], ["tc_coffins", 27, -28], ["tc_coffins", 24, -31], ["bell_frame", 2, -26], ["cart", -30, 33], ["tc_stack", 32, 33]]: _lay(k[0], k[1], k[2], k[1] * .3)
	for k in [[4, 26], [18, 22], [-14, 2], [7, -8], [22, -20]]: _censer(k[0], k[1])
	_paper(6.5, -20, .3); _door(at(-26, 0, -37.4), 4.4, func(): return pits.all(func(w): return w.end) and not busy); _lamp(-30, -36.6); _lamp(-22, -36.6)
	if done() or Game.has("tc_walk"): return
	var R := [at(20, 0, 26), at(-10, 0, 28), at(-12, 0, 4), at(8, 0, -6), at(28, 0, 14)]; chief = _folk("l", 20, 26)[0]; chief.make_elite("Brother Lash", "swift"); chief.route = R + R + R + R; chief.march = 1.2
	for i in 6: var u: Unit = _folk("l", 21 + i, 27)[0]; u.route = R + R + R + R; u.march = 1.2; u.lag = 1.4 * (i + 1); u.set_meta("walk", true)
func _pit_tick(dt: float) -> void:
	for w in pits:
		if w.end: continue
		var n := (w.men as Array).filter(func(u): return is_instance_valid(u) and not u.dead and u.team == Data.HUMAN); if n.is_empty(): _pit_end(w, true); continue
		var near: bool = Game.player.global_position.distance_to(w.p) < 34.0; if near or w.k > 0: w.k += dt * .32 * n.size()
		for u: Unit in n: if not u.awake and randf() < dt * .3: u.puppet.play("slash3", .7, .15, true); Fx.dust(w.p + Vector3(randf_range(-2, 2), .6, randf_range(-1, 1)), 1.2, 8); Sfx.at("crumble", w.p, -16)
		if w.k >= 100.0: _pit_end(w, false)
func _pit_end(w: Dictionary, good: bool) -> void:
	w.end = true; w.d.emitting = false; Game.put("tc_pit%d" % w.i, 2 if good else 1); var left := pits.filter(func(z): return not z.end).size()
	if good:
		Sfx.at("raise", w.p, 4); Sfx.at("quake", w.p, 0); Fx.shake(.4); Fx.sigil(w.p, 6, .8, 1.6); Fx.pillar(w.p, Fx.SOUL, 10, 1.6, 1.6); main.director.voice("tp2"); Game.points += 1; Game.toast.emit("That pit is yours.   +1 skill point", "soul")
		for i in 7: var a: float = i * .9; var u := Field.spawn("shade", main.deep.near(w.p + Vector3(sin(a) * 6.4, 0, cos(a) * 5.0)), Data.UNDEAD, Game.level); u.life = 55.0; u.appear(); Fx.rise(u.global_position)
	else: _put("drift", w.p.x - Deep.X0, w.p.z, w.yaw, 2.2, false); main.director.voice("tp3"); Game.toast.emit("They have limed it. Nothing will get up out of that one", "warn")
	if left == 0: Game.toast.emit("There is a gate, in the corner", "quest"); if pits.filter(func(z): return int(Game.flags.get("tc_pit%d" % z.i, 0)) == 2).size() >= 2: Game.give("sh15")
	Game.changed.emit(); Game.save_game()

# ------------------------------------------------------------------ four: Saint Orrin's
func _orrins() -> void:
	_ground("tc_ground"); _edge(43, 43); main.deep.start_at = at(0, 0, 27); _back(at(0, 0, 30)); var n := 0
	for i in 10: for s in [1, -1]: _lay("tc_arcade", s * 30, -27 + i * 6, -s * PI / 2)
	for i in 10: var x := -27.0 + i * 6; if absf(x) > 4: _lay("tc_arcade", x, -31, 0); _lay("tc_arcade", x, 33, PI)
	_lay("tc_wall", 0, 33.4, PI); _lay("tc_gate", 0, -32, 0); leaves = _put("tc_doors", 0, -32.4, 0, 1, false); main.world.add_box(Deep.X0, -32.4, 2.7, .5, 0, Deep.Y + 7, "shutdoor"); _sky([[0, -46, 0], [-42, -10, PI / 2], [42, 10, -PI / 2], [0, 46, PI]])
	for i in 5: for s in [1, -1]: _lay("town_bed_full" if (i + s) % 3 else "cot", s * 7.6, 21.5 - i * 4.4 - (6.0 if i > 1 else 0.0), PI / 2 * s, 1.0, true)
	for k in [["tc_screen", 7.6, 19.4, 0], ["tc_screen", -7.6, 19.4, 0], ["tc_screen", 7.6, 6.2, 0], ["tc_screen", -7.6, 6.2, 0], ["washing", 19, -17, .2], ["washing", -19, -17, -.2], ["washing", 20, 14, 1.5], ["tc_pump", -12, -8, .4], ["well", 13, -8, 0], ["tc_table", 0, 12.5, 0], ["tc_lime", 24, -20, .8], ["crate", -24, 20, .4], ["crate", -24.9, 20.6, 1.0], ["barrel", -23, 21.2, 0], ["tc_stack", 25, 14, 1.5], ["tc_coffins", -25, -20, 1.5], ["cypress", 12, -26, 0], ["cypress", -12, -26, 0], ["tc_saint", 0, -21, 0]]: _lay(k[0], k[1], k[2], k[3])
	for s in [1, -1]:
		for i in 9: _lay("town_bed_full" if (i * 5 + s) % 3 else "town_bed", s * 31.6, -25 + i * 6.0, -s * PI / 2)
		for i in 4: for j in 2: _lay("town_bed_full" if (i + j) % 3 else "cot", s * (13 + j * 5.0), 22 - i * 5.2, 0, 1.0, true); if j == 0: _lay("tc_screen", s * 15.6, 22 - i * 5.2, PI / 2)
		_lay("tc_table", s * 9.0, -20, s * .3); _censer(s * 6.5, 14); _censer(s * 9, -12); _lamp(s * 24, 24); _lamp(s * 24, -24); _lamp(s * 5, -28)
	still = _put("tc_still", 0, -3, .3, 1.25); var g: OmniLight3D = main.deep.glow(at(0, 2, 1.6), Color(1, .55, .2), 3.0, 18); fires.append(g); var e := Fx.emitter({"n": 30, "loop": true, "pic": "smoke", "col": Color(.8, .74, .6, .3), "col2": Color(.4, .36, .3, 0), "speed": 1.2, "size": 2.6, "grav": 1.2, "add": false, "life": 4.0, "r": .4, "turb": .5, "grow": true}); still.add_child(e); e.position = Vector3(0, 6.2, 0); e.emitting = true
	_lay("tc_coffins", 25, 4, 1.4); _lay("tc_stack", -25, 5, 1.6); _lay("crate", 7, -23, .3); _lay("barrel", 5.6, -23.4, 0); _lay("barrel", 6.2, -22.2, 0); _paper(4.2, 4.6, .3); _door(at(0, 0, -29.4), 4.4, func(): return cleared and not busy)
	if done(): _open(true); still.visible = true; return
	for k in [[-23, -14], [23, -14], [0, 17]]: var v := {"p": at(k[0], 0, k[1]), "end": false, "n": _put("tc_valve", k[0], k[1], 0 if k[0] == 0 else (PI / 2 if k[0] < 0 else -PI / 2))}; valves.append(v); main.deep.thing(v.p, 2.8, "Turn it off", func(): turn_off(v), func(): return not v.end and not busy, Color(1, .6, .3))
	_folk("dzo", 0, 20, 4.0); _folk("dzz", -22, -9, 3.0); _folk("dzno", 22, -9, 3.0); _folk("doo", 0, -14, 4.0)
func turn_off(v: Dictionary) -> void:
	if v.end or busy: return
	busy = true; var p: Player = main.player; p.lock_t = 1.2; p.act("raise", 1.0); Sfx.at("crate", v.p, 0, .7); v.n.create_tween().tween_property(v.n, "rotation:x", v.n.rotation.x + .0, .8); await get_tree().create_timer(1.1, false).timeout; busy = false
	if not on or p.dead: return
	v.end = true; Sfx.at("steam", v.p, 2); Fx.burst(v.p + Vector3.UP * 1.2, {"n": 40, "pic": "smoke", "col": Color(.9, .9, .88, .5), "speed": 7.0, "size": 1.4, "grav": 1.0, "add": false, "life": 1.4, "grow": true}); var n := valves.filter(func(z): return not z.end).size()
	if n > 0:
		Game.toast.emit("%d left" % n, "quest"); for u in _folk("dzz" if n == 2 else "dznn", 0, -20, 3.0): u.awake = true; u.target = p
		main.director.voice("or2" if n == 2 else "or3"); return
	busy = true; Sfx.at("steam", still.global_position, 5, .7); for i in 5: Fx.shake(.2 + .08 * i); Fx.burst(still.global_position + Vector3.UP * (2 + i), {"n": 30, "pic": "smoke", "col": Color(.9, .85, .75, .5), "speed": 8.0, "size": 2.0, "grav": .6, "add": false, "life": 1.6, "grow": true}); await get_tree().create_timer(.4, false).timeout
	if not on: return
	var c := still.global_position; Fx.explode(c + Vector3.UP * 2, 8.0); Fx.light(c + Vector3.UP * 3, Color(1, .6, .25), 12, 1.0, 26); Fx.shake(.8); Sfx.at("explode", c, 6, .7); Field.harm(c, Data.UNDEAD, 11.0, 120.0 * Game.power() * .5, p, {"knock": 14.0}); still.create_tween().tween_property(still, "rotation:z", .5, .5); still.create_tween().tween_property(still, "position:y", still.position.y - 2.6, .7); for f in fires: if f is OmniLight3D: f.light_energy = 0.0
	Game.gain(int(Data.need(Game.level) * .15)); Game.give("ma0"); _open(); busy = false; main.director.voice("or4"); Game.save_game()

# ------------------------------------------------------------------ five: the bell, and Doctor Sorrel
func _bell() -> void:
	_ground("tc_ground"); _edge(44, 44); main.deep.start_at = at(0, 0, 20); _back(at(0, 0, 23.4)); var H := ["tc_house_d", "tc_house_a", "tc_house_c", "tc_house_b"]; var k := 0
	for i in 18:
		var a := i * TAU / 18.0; if absf(wrapf(a - PI, -PI, PI)) < .3: continue
		if absf(wrapf(a, -PI, PI)) < .1: _lay("tc_wall", 0, 26.5, PI); continue
		_lay(H[k % 4], sin(a) * 29.0, cos(a) * 29.0, a + PI); k += 1
	for i in 40: var a := i * TAU / 40.0; main.world.add_box(Deep.X0 + sin(a) * 26.2, cos(a) * 26.2, 2.2, .8, a, Deep.Y + 9, "deep")
	_lay("tc_belfry", 0, -28, 0); _sky([[-36, -34, .7], [36, -34, -.7], [-42, 14, PI / 2], [42, 14, -PI / 2]]); for i in 8: var a := i * TAU / 8 + .39; _lamp(sin(a) * 22.5, cos(a) * 22.5)
	for i in 6: var a := -1.0 + i * .4; _lay("tc_stack", sin(PI + a) * 21.0, cos(PI + a) * 21.0, a) if i in [0, 5] else _lay("tc_shroud", sin(PI + a) * 20.0, cos(PI + a) * 20.0, a, 1.0, false)
	for i in 4: var a := i * TAU / 4 + PI / 4; var p := at(sin(a) * 13.5, 0, cos(a) * 13.5); var c := {"p": p, "lit": false, "n": _put("tc_censer", p.x - Deep.X0, p.z), "m": null, "l": main.deep.glow(p + Vector3.UP * 2.4, Color(1, .7, .3), 0.0, 14)}; censers.append(c); main.deep.thing(p, 2.8, "Tip it over", func(): spill(c), func(): return c.lit, Color(1, .8, .35))
	if done(): return
	var lv: int = maxi(LV + 4, Game.level); boss = Field.spawn("sorrel", at(0, 0, -12), Data.HUMAN, lv); var worn := mini(int(Game.flags.get("tries_sorrel", 0)), 5) if Game.difficulty < 2 else 0; boss.mhp *= 1.0 - .08 * worn; boss.hp = boss.mhp; boss.dmg *= 1.0 - .06 * worn; boss.phase_changed.connect(act_)
func _meet() -> void:
	if not Game.has("met_sorrel"): Game.put("met_sorrel"); await get_tree().create_timer(.6, false).timeout; await main.director.sorrel(at(0, 0, -12))
	else: main.director.voice("so_r")
	if not on or boss == null or not is_instance_valid(boss): return
	boss.active = true; boss.awake = true; main.hud.boss = boss; main.hud.boss_n.text = boss.def.n; Sfx.play_music("boss", .8)
func act_(n: int) -> void:
	if n == 1:
		main.director.voice("so_1"); for c in censers: c.lit = true; c.l.light_energy = 5.0; c.m = Miasma.at(c.p, Data.HUMAN, 7.5, 9999.0, {"hurt": Data.dmg("guard", boss.lv) * .8}); Fx.pillar(c.p, Fx.HOLY, 8, .8, 1.0)
		boss.shell = .5; if main.wants_tips("tip_smoke"): main.hud.hint("The smoke mends the living and burns the dead. Tip the censers over.", 10)
	elif n == 2:
		for c in censers: if c.lit: spill(c, true)
		boss.shell = 1.0; main.director.voice("so_2"); Fx.pillar(boss.global_position, Fx.HOLY, 12, 1.6, 1.4); if main.wants_tips("tip_cured"): main.hud.hint("She has taken it herself, and it works: she is mending. She cannot mend while she is sick, or while she is on the ground.", 11)
func spill(c: Dictionary, quiet := false) -> void:
	c.lit = false; c.l.light_energy = 0.0; if is_instance_valid(c.m): c.m.life = 0.0
	var n: Node3D = c.n; n.create_tween().tween_property(n, "rotation:x", 1.4, .4); Sfx.at("crate", c.p, 2); Fx.burst(c.p + Vector3.UP, {"n": 30, "col": Color(1, .5, .15), "speed": 5.0, "size": .16, "grav": -7.0, "life": .9}); if quiet: return
	var k := censers.filter(func(z): return z.lit).size(); Game.toast.emit("%d still lit" % k if k > 0 else "The air is clear", "quest"); if k == 0 and is_instance_valid(boss) and not boss.dead: boss.shell = 1.0; main.hall.answered(); boss.fell(true)
func vials(u: Boss) -> void:
	## out of the bag, one after another, and she does not look to see where they go
	u.act("cast", .8); var L: Array = Field.allies(); L.shuffle(); var P := [main.player.global_position + main.player.vel_now * .5]; for a in L.slice(0, 3 + u.phase): P.append(a.global_position)
	for p in P: Fx.telegraph(p, 2.9, 1.1, Color(1, .8, .4))
	await u.wait(.5); if not u.alive(): return
	for p in P: var from := u.eye(); var s := 15.0; var k: float = from.distance_to(p) / s; Proj.fire("vial", Data.HUMAN, from, p + Vector3.UP * (4.5 * k * k + .2), s, u.dmg * .8, u, {"splash": 2.9, "on_end": Trades.burst.bind("vial", Data.HUMAN, u.dmg * .7, Data.HUMAN)}); Sfx.at("swing", from, -6); await u.wait(.12); if not u.alive(): return
	await u.wait(.6)
func cure(u: Boss) -> void:
	## it works on anybody. That is what is so terrible about it
	var L := Field.allies().filter(func(a): return not a.temp and a.tall < 1.7 and a.flat(u.global_position) < 26.0); if L.is_empty(): await vials(u); return
	L.sort_custom(func(a, b): return a.mhp > b.mhp); var who: Unit = L[0]; u.act("cast", .45); u.turn(who.global_position, 1.0); var m := u.ray(u.eye(), who.eye(), Fx.HOLY, .07); Sfx.at("holy_small", who.global_position, 0); Fx.mark(who, 2.4 * who.tall, Fx.HOLY, 1.9)
	for i in 19:
		if is_instance_valid(who) and is_instance_valid(m): Fx.aim_beam(m, u.eye(), who.eye())
		await u.wait(.1); if not u.alive() or u.brk <= 0: if is_instance_valid(m): m.queue_free(); return
	if is_instance_valid(m): m.queue_free()
	if not is_instance_valid(who) or who.dead: return
	Fx.pillar(who.global_position, Fx.HOLY, 7, .8, 1.0); Sfx.at("holy", who.global_position, -2); who.puppet.fade("undeath", 1.0, 0.0, .6); who.charm_away(6.0); Game.hud.shout(who, ["Where am I?", "What did you do to me?", "I was dead! I was dead, and it was quiet!", "Oh. Oh, my hands."].pick_random()); var w := [who]; get_tree().create_timer(6.2, false).timeout.connect(func(): if is_instance_valid(w[0]) and not w[0].dead: w[0].puppet.param("undeath", 1.0 if w[0].def.get("keepbody", false) else 0.0)); u.brk = 0.0; await u.wait(.4)
func _bell_tick(dt: float) -> void:
	if boss == null or not is_instance_valid(boss) or boss.dead or not boss.active: return
	main.fight_hold = 3.0; if main.player.dead and not ended: ended = true; Game.flags["tries_sorrel"] = int(Game.flags.get("tries_sorrel", 0)) + 1
	var lit := censers.filter(func(z): return z.lit).size(); var k := .0012 * lit; if boss.phase == 2 and boss.sick == 0 and boss.reel <= 0: k += .0036
	if k > 0 and boss.hp < boss.mhp * [1.0, .66, .33][boss.phase]: boss.hp = minf(boss.mhp * [1.0, .66, .33][boss.phase], boss.hp + boss.mhp * k * dt)
	bell_t -= dt; if bell_t <= 0: bell_t = 9.0; Sfx.at("bell", at(0, 15, -28), 6, .5)
func _end(p: Vector3) -> void:
	cleared = true; Engine.time_scale = .3; await get_tree().create_timer(.6, true, false, true).timeout; Engine.time_scale = 1.0; main.hud.boss = null; main.fight_hold = 0.0; for c in censers: if c.lit: spill(c, true)
	var c: int = await main.director.sorrel_end(p); Game.put("tc_done", c + 1); Game.flags["tc_q"] = 5; Game.gain(int(Data.need(Game.level) * .5)); Game.points += 2; Game.toast.emit("+2 skill points", "soul"); Game.give("st17")
	if c == 0: Game.give("re25")
	else: Game.give("re26"); main.shore.serve("b_sorrel", "Doctor Sorrel", "stayed", "holy", p)
	main.world.under = 5; air(); main.atmos.update(p, 1, true); main.deep.gone_down = true; Sfx.play_music("tallow", 2.0); Game.changed.emit(); Game.save_game()

# ------------------------------------------------------------------ each frame
func update(dt: float) -> void:
	t += dt; beat -= dt; var p: Player = main.player; var pp := p.global_position
	for f in fires: if f is OmniLight3D and f.light_energy > .1: f.light_energy = f.light_energy + (sin(t * 9.0 + f.position.x) * .12)
	if not fires.is_empty() and fires[-1] is GPUParticles3D: fires[-1].global_position = pp + Vector3.UP * 7.0
	var n := 0; for u in Field.units: if u.team == Data.HUMAN and not u.dead and u.awake and not u.def.has("vermin") and u.global_position.distance_squared_to(pp) < 900: n += 1
	if n > 0: main.fight_hold = 3.0
	if q != 5 or done(): Sfx.play_music("battle" if main.fight_hold > 0 and n > 1 or main.fight_hold > 0 and Sfx.cur == "battle" else "tallow", 1.4)
	if beat <= 0: beat = randf_range(5, 11); if not done() and q in [2, 4]: Sfx.at("cough", pp + Vector3(randf_range(-9, 9), 2, randf_range(-9, 9)), -14, randf_range(.85, 1.2))
	match q:
		1:
			if not cleared and chief != null and (not is_instance_valid(chief) or chief.dead): _open(); main.director.voice("ts5"); Game.toast.emit("The key was on his belt", "quest"); Game.save_game()
			if not Game.has("tc_ferrow") and is_instance_valid(chief) and not chief.dead and chief.flat(pp) < 24: Game.put("tc_ferrow"); main.director.voice("ts4")
		2: _pull(dt)
		3:
			_pit_tick(dt); if chief != null and not Game.has("tc_walk") and (not is_instance_valid(chief) or chief.dead): Game.put("tc_walk"); Game.give("ma3"); main.director.voice("tp4")
		4: if not valves.is_empty() and valves.any(func(v): return not v.end): for u in Field.units: if u.team == Data.HUMAN and not u.dead and u.hp < u.mhp: u.heal(u.mhp * .008 * dt)
		5: _bell_tick(dt)
func _pull(dt: float) -> void:
	if cart == null: return
	var p: Player = main.player
	if pulling:
		if p.dead or not on: pulling = false; return
		p.lock_t = maxf(p.lock_t, .12); var best := s_; var bd := 1e9; var g := Vector2(p.global_position.x - Deep.X0, p.global_position.z)
		for i in 12: var s := clampf(s_ - .1 + i * .12, 3.0, len_ - 2.0); var d: float = (path(s + 2.0)[0] as Vector2).distance_squared_to(g); if d < bd: bd = d; best = s
		var was := s_; s_ = maxf(s_, minf(best, s_ + 3.0 * dt)); var c: Vector2 = path(s_ + 2.0)[0]; p.global_position = p.global_position.lerp(at(c.x, 0, c.y), 1.0 if p.global_position.distance_to(at(c.x, 0, c.y)) > 1.2 else 1.0 - exp(-dt * 8.0)); wheel_t -= (s_ - was); bell_t -= dt
		if wheel_t <= 0: wheel_t = 5.5; Sfx.at("wheels", cart.global_position, -4)
		if bell_t <= 0: bell_t = 7.0; _ring()
	_seat()
func on_died(u: Unit) -> void: if u == boss and not done(): _end(u.global_position)
func clear() -> void:
	if on: main.world.remove("shutdoor"); main.world.open.erase("shutdoor")
	on = false; q = 0; foes = []; fires = []; doors = []; pits = []; valves = []; censers = []; loads = []; cart = null; boss = null; still = null; leaves = null; chief = null; pulling = false
func title() -> String: return "%s, Tallowcross" % NAMES[maxi(q, 1)]
func objective() -> String:
	match q:
		1: return "Go in" if cleared else "Get past the fence. Captain Ferrow has the key"
		2: return "" if ended or done() and not pulling and load_ == 0 else ("Take the handles" if not pulling and load_ == 0 and s_ < 5.0 else ("Tip out the cart" if s_ > len_ - 5.0 else "Knock on the doors with a cross on them   %d of %d" % [doors.filter(func(d): return d.done).size(), doors.size()]))
		3: var L := pits.filter(func(w): return not w.end); return "Find the gate, in the corner" if L.is_empty() else "Stop the lime-burners   %s" % ("   ".join(L.map(func(w): return "%d%%" % int(w.k))))
		4: return "Find Doctor Sorrel" if cleared else "Turn off the still   %d of 3" % valves.filter(func(v): return v.end).size()
	return "" if done() else "Doctor Amity Sorrel"
func markers() -> Array:
	var o := []; var gold := Color(1, .8, .4); var green := Color(.7, .95, .3)
	match q:
		1: o = [{"pos": at(0, 0, -33), "col": green, "s": 8.0}] if cleared else ([{"pos": chief.global_position, "col": Color(1, .4, .3), "s": 7.0}] if is_instance_valid(chief) else [])
		2:
			if cart and not ended: o.append({"pos": cart.global_position, "col": gold, "s": 6.0}); for d in doors: if not d.done: o.append({"pos": d.p, "col": gold, "s": 5.0})
			if ended or Game.has("tc_round") and s_ < 5.0: o.append({"pos": at(14, 0, -40), "col": green, "s": 7.0})
		3: for w in pits: if not w.end: o.append({"pos": w.p, "col": Color(1, 1, .9), "s": 7.0})
		4: for v in valves: if not v.end: o.append({"pos": v.p, "col": Color(1, .6, .3), "s": 6.0})
		5: for c in censers: if c.lit: o.append({"pos": c.p, "col": Color(1, .8, .4), "s": 6.0})
	if q == 3 and pits.all(func(w): return w.end): o.append({"pos": at(-26, 0, -37), "col": green, "s": 8.0})
	if q == 4 and cleared: o.append({"pos": at(0, 0, -29), "col": green, "s": 8.0})
	return o
