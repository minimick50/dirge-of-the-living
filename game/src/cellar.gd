class_name Cellar extends Node
## Eighteen cellars, three under each land. No two of them want the same thing from you

var main: Node; var D: Deep; var i := 0; var c := Vector3.ZERO; var K: Array = []; var st := {}; var over := false; var t := 0.0; var on := false; var foes: Array = []
const EMPTY := ["Empty. The blanket is folded back.", "Empty. Still a little warm, or you would like it to be.", "Empty. Somebody has taken the pillow as well.", "Empty. There is a sock.", "Empty. They had carved a sheep on this one.", "Empty.", "Empty. You were sure about this one.", "Empty. There is only one more."]

# ------------------------------------------------------------------ odds and ends
func at(x: float, z: float) -> Vector3: return c + Vector3(x, 0, z)
func prop(n: String, x: float, z: float, y := 0.0, s := 1.0, solid := 0.0) -> MeshInstance3D:
	var m := Mats.prop(n); D.add_child(m); m.global_transform = Transform3D(Basis(Vector3.UP, y).scaled(Vector3.ONE * s), at(x, z))
	if solid > 0: main.world.add_circle(at(x, z).x, at(x, z).z, solid, Deep.Y + 3.0, "deep")
	return m
func who(k: String, x: float, z: float, y: float, an: String, w := "") -> Puppet: var a := Puppet.new(); D.add_child(a); a.setup(k, w); a.be(randf_range(.01, 1.0)); a.global_position = at(x, z); a.rotation.y = y; a.play(an, randf_range(.9, 1.1), 0); a.anim.advance(randf()); return a
func lying(k: String, x: float, z: float, y: float, up_ := .52) -> Puppet: var a := who(k, x, z, y, "death_back"); a.anim.advance(4.0); a.global_position.y += up_; return a
func foe(k: String, x: float, z: float, wake := true) -> Unit: var u := Field.spawn(k, at(x, z), Data.HUMAN, D.level); u.awake = wake; u.rotation.y = atan2(-x, -z); foes.append(u); return u
func ask(x: float, z: float, r: float, text: Variant, f: Callable, on_ := func(): return true, col := Color(1, .85, .5)) -> void: D.thing(at(x, z), r, text, f, func(): return not over and on_.call(), col)
func left() -> int: return foes.filter(func(u): return is_instance_valid(u) and not u.dead and u.team == Data.HUMAN).size()
func say(a: String) -> void: Game.toast.emit(a, "quest")
func souls(n: float) -> void: var k := int(n * (1.0 + D.level * .09)); Game.souls += k; Fx.soul(Game.player.global_position + Vector3.UP, 24); Game.toast.emit("+%d souls" % k, "soul"); Game.changed.emit()
func join(kind: String, src: String, nm: String, epi: String, tag: String, p: Vector3, kills := 12) -> void:
	if Game.roster.any(func(q): return str(q.get("bound", "")) == tag): souls(240); return
	var e := {"kind": kind, "src": src, "name": nm, "epi": epi, "lv": 0, "kills": kills, "id": Game.next_id, "bound": tag}; Game.next_id += 1; Game.roster.append(e); Field.conscript(e, p); Game.raised += 1; Sfx.at("raise", p, -2); Fx.rise(p); Game.toast.emit("%s is yours, and costs no command" % nm, "soul"); Game.changed.emit()
func pick(q: String, a: Array) -> int: get_tree().paused = true; var n: int = await main.menu.choose(q, a); get_tree().paused = false; return n
func points(n: int) -> void: Game.points += n; Game.toast.emit("+%d skill point" % n, "soul")
func win(text := "") -> void:
	if over: return
	over = true; Game.put("cellar%d" % i); Game.gain(50 + 24 * D.level); Sfx.ui("quest"); if text != "": say(text)
	Game.flags["cellars"] = range(18).filter(func(q): return Game.has("cellar%d" % q)).size(); Game.changed.emit(); Game.quest_changed.emit()
func clear() -> void: on = false; st = {}; foes = []; over = true

# ------------------------------------------------------------------ what is down there
func furnish(d: Deep, n: int, mid: Vector3, corners: Array) -> void:
	D = d; i = n; c = mid; K = corners; st = {"n": 0}; foes = []; t = 0.0; over = Game.has("cellar%d" % i); on = true; D.goal = "cellar"
	for q in 4: D.put("dg_candles", K[q], q)
	D.glow(c + Vector3(0, 3.4, 0), (Data.UNDER[D.theme][1] as Color).lerp(Color(1, .88, .72), .6), 6.0 if i != 8 else .12, 18)
	D.put("cellar_vault" if D.theme in [3, 4] else "cellar_roof", at(0, 0))
	if i != 8: _dress()
	match i:
		0: _oven()
		1: _savings()
		2: _wake()
		3: _cider()
		4: _cradles()
		5: _straw()
		6: _kennels()
		7: _pit()
		8: _dark()
		9: _lesson()
		10: _saints()
		11: _other()
		12: _counting()
		13: _stores()
		14: _hole()
		15: _powder()
		16: _beds()
		17: _vein()
const LUMBER := [["barrel", "crate", "dg_urns", "log_pile", "crate", "barrel", "bone_pile", "book_cart"], ["haybale", "barrel", "crate", "haybale", "barrel", "cart", "crate", "sunflowers"], ["log_pile", "crate", "bone_pile", "barrel", "net_rack", "log_pile", "crate", "toadstools"], ["crate", "dg_urns", "crystals", "book_cart", "ice_shard", "barrel", "crate", "dg_urns"], ["crate", "barrel", "banner_pole", "dg_urns", "book_cart", "crate", "barrel", "banner_pole"], ["crate", "leavings", "barrel", "obsidian", "shot_pile", "crate", "leavings", "barrel"]]
func _dress() -> void:
	## whatever people put down here so as not to have to look at it. The same things every time you come
	var rn := RandomNumberGenerator.new(); rn.seed = 71 + i * 13; var L: Array = LUMBER[D.theme]; var busy_ := i in [3, 13, 15]
	for q in 4:
		var x: float = [-6.2, 6.2, -6.4, 6.4][q]; var z: float = [6.0, 6.0, -6.8, -6.8][q]; if q > 1 and i in [1, 6, 9, 11, 12, 17]: x = signf(x) * 8.0; z = -8.0
		D.glow(at(x, z) + Vector3(0, 2.2, 0), (Data.UNDER[D.theme][1] as Color).lerp(Color(1, .8, .56), .5), 2.6, 11); D.put("brazier" if q < 2 else "dg_candles", at(x, z), q, 1.0 if q < 2 else 1.5, .5 if q < 2 else 0.0)
	for s in [-1, 1]:
		var q: Vector2 = [Vector2(3.4, -2.4), Vector2(3.6, -1.0), Vector2(3.2, -3.0)][i % 3] * s; var l := Mats.prop("cl_lamp"); D.add_child(l); l.global_position = at(q.x, q.y) + Vector3(0, 2.86, 0); l.rotation.y = rn.randf() * 6.0; D.glow(at(q.x, q.y) + Vector3(0, 2.5, 0), Color(1, .74, .42), 1.5, 7.5)
	for q in 4: if rn.randf() < .8: var w := Mats.prop("cl_web"); D.add_child(w); w.global_position = at([-8.75, 8.75, 8.75, -8.75][q], [-8.75, -8.75, 8.75, 8.75][q]) + Vector3(0, 3.95, 0); w.rotation.y = [0.0, -PI / 2, PI, PI / 2][q]; w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var soft: String = ["cl_rug", "cl_straw", "cl_straw", "cl_rug2", "cl_rug", "cl_straw"][D.theme]  # underfoot
	for q in 2 if soft != "cl_straw" else 5:
		var x := rn.randf_range(-5.4, 5.4); var z := rn.randf_range(-5.6, 4.4); if soft != "cl_straw": x = [-3.6, 3.4][q]; z = [1.8, -3.8][q]
		if i in [1, 7, 9, 14] and Vector2(x, z).length() < 4.6: continue
		var m := Mats.prop(soft); D.add_child(m); m.global_position = at(x, z) + Vector3(0, (.01 if soft != "cl_straw" else .03) + q * .004, 0); m.rotation.y = rn.randf_range(-.5, .5) if soft != "cl_straw" else rn.randf() * 6.0; m.scale = Vector3.ONE * (1.0 if soft != "cl_straw" else rn.randf_range(.7, 1.25)); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if busy_: return
	for s in [-1, 1]:
		var z := -5.6
		while z < 5.0:
			var n: String = L[rn.randi() % L.size()]; var k := rn.randf_range(.85, 1.1); var x: float = s * rn.randf_range(7.9, 8.4); D.put(n, at(x, z), (PI / 2) * s + rn.randf_range(-.4, .4), k * (.7 if n in ["cart", "log_pile", "net_rack"] else 1.0), .6); if n in ["crate", "barrel"] and rn.randf() < .55: D.put("crate", at(x - s * .1, z + .1) + Vector3(0, .82 * k if n == "crate" else 1.0 * k, 0), rn.randf() * 6.0, .7)
			z += rn.randf_range(1.7, 2.9)
	for q in 5: D.put(["dg_rubble", "bone_pile", "votives", "dg_urns", "dg_rubble"][q], at(rn.randf_range(-7, 7), 8.3 if q < 3 else -8.4), rn.randf() * 6.0, rn.randf_range(.4, .7))
func begin() -> void:
	if over: return
	match i:
		0: main.director.voice("cl0")
		2: main.director.voice("cl2")
		8: Field.tell("hold", Game.player.global_position); main.hud.hint("Your dead had better wait by the stairs. They rattle.\nWalk, and do not run. Do not wave anything about.", 9)
		9: main.director.voice("cl9")
		11: main.director.voice("cl11")
		14: main.director.voice("cl14")
		16: main.director.voice("cl16")
		17: Field.tell("hold", Game.player.global_position); main.hud.hint("The floor is not all the same temperature. Watch where it lights up, and be somewhere else.", 8)

func _oven() -> void:
	prop("stack_table", -4.6, 0, PI / 2, 1.0, 1.0); prop("stack_table", 4.6, 1, PI / 2, 1.0, 1.0); prop("ruin_pillar", -1.7, -7.4, 0, .9, .7); prop("ruin_pillar", 1.7, -7.4, 1, .9, .7); st["hearth"] = D.glow(at(0, -6.6) + Vector3(0, 1.2, 0), Color(1, .5, .2), .2, 9)
	var a := who("peasant3", 2.4, -4.6, .3, "idle"); a.param("undeath", .4); a.param("rim", Color(.6, .9, 1, .9)); a.param("dye", Color(.7, .95, 1.1)); st["man"] = a; if over: a.visible = false; Fx.flame(at(0, -7.0), 1.0, D); return
	for q in [[-7, 5], [7, 6], [-7, -4]]: var m := prop("barrel", q[0], q[1], q[0], 1.0, .45); ask(q[0], q[1], 2.6, "Carry the flour", func(): m.visible = false; st.n += 1; Sfx.at("step", m.global_position, 2, .7); say("%d of three" % st.n if st.n < 3 else "That is all of it. He is looking at the oven"), func(): return m.visible)
	ask(0, -5.6, 3.0, func(): return "Light the oven" if st.n >= 3 else "The oven is cold, and there is no flour", func(): if st.n >= 3: _baked())
func _baked() -> void:
	Fx.flame(at(0, -7.0), 1.3, D); st.hearth.light_energy = 6.0; Sfx.at("fire", at(0, -7), 2); main.director.voice("cl0b"); var p: Player = Game.player; p.hp = Game.max_hp(); p.ess = Game.max_ess(); win("It smells like morning. You had forgotten what that was like."); points(1); var a: Puppet = st.man; a.play("talk1", .7, .4); await get_tree().create_timer(5.0, false).timeout; if is_instance_valid(a): a.fade("dissolve", 0.0, 1.0, 2.0)

func _savings() -> void:
	for q in 9: D.put("dg_plate", at((q % 3 - 1) * 3.6, (q / 3 - 1) * 3.6 - 1.0), 0, .9)
	prop("chest", 0, -1.0, 0, 1.6, .8); for q in 5: prop("crate", -7 + q * .9, -7, q, .8, .5)
	st["bank"] = 0.0; ask(0, -1.0, 3.4, func(): return "Take some more   (%d so far)" % int(st.bank * (1.0 + D.level * .09)) if st.n > 0 else "Take some", func(): _greedy()); ask(-3.2, 4.4, 2.4, "That is enough   (take it and go)", func(): souls(st.bank); win("You shut the lid. It is harder than you thought it would be."), func(): return st.n > 0, Color(.5, .95, .8))
func _greedy() -> void:
	st.n += 1; st.bank += 60.0 * st.n; Sfx.at("chest", at(0, -1), -4, 1.0 + st.n * .06); Fx.shake(.05 * st.n); Fx.dust(at(randf_range(-6, 6), randf_range(-6, 6)) + Vector3(0, 4, 0), 1.0, 8 + st.n * 4)
	if randf() < [0.0, 0.0, .06, .12, .2, .3, .4, .5, .6][mini(st.n, 8)]:
		st.bank = 0.0; Sfx.at("quake", c, 2); Fx.shake(.8); say("Something under the floor lets go, and all of it goes down with it."); for q in 5: foe(["guard", "guard", "archer", "knight", "guard"][q] if D.level > 8 else ["guard", "guard", "archer", "peasant", "guard"][q], (q - 2) * 2.6, 6.0)
		over = true; Game.put("cellar1"); Game.gain(40 + 10 * D.level); Game.toast.emit("And somebody has heard you", "warn")
	else: Game.toast.emit(["", "Nobody will miss that", "There is a good deal more", "The candles are leaning a little", "Was that the ceiling?", "Something has started ticking", "There is dust coming down", "You could stop", "You could stop now"][mini(st.n, 8)], "")

func _wake() -> void:
	prop("cot", 0, -2.0, 0, 1.15, .9); D.glow(at(0, -2) + Vector3(0, 1.6, 0), Color(1, .66, .34), 6.5, 8)
	for q in 6: D.put("votives", at(sin(q * 1.05) * 2.3, -2.0 + cos(q * 1.05) * 2.6), q)
	if over: return
	st["dead"] = lying("guard_b", 0, -1.0, 0); st["folk"] = [who("woman2", -2.6, -2.6, PI / 2, "pray"), who("woman", -2.4, -.4, PI / 2 + .4, "kneel_idle"), who("peasant", 2.6, -2.2, -PI / 2, "kneel_idle"), who("guard_d", 2.5, .2, -PI / 2 - .5, "pray")]
	ask(-1.6, 2.6, 2.6, "Leave them to it", func(): win("You go back up quietly. One of them has moved over, to make room."); points(1), func(): return true, Color(1, .85, .5)); ask(1.6, 2.6, 2.6, "Raise him", func(): _woken(), func(): return true, Color(.4, 1, .7))
func _woken() -> void:
	(st.dead as Puppet).visible = false; join("revenant" if D.level >= 12 else "skeleton", "guard", "Harl Weir", "only sat down for a minute", "wake", at(0, .4)); for a: Puppet in st.folk: a.visible = false
	for q in 3: var u := Field.spawn("civ", at(-2.4 + q * 2.4, .2), Data.HUMAN, D.level); u.flee = 40.0
	foe("guard", 2.5, .2); win("Nobody says anything at all, and then everybody does.")

func _cider() -> void:
	prop("stack_table", 0, -1, 0, 1.0, 1.2); if over: return
	for q in 7: foe(Data.LETTER["ggpgaqg"[q]], sin(q * .9) * 2.6, -1.0 + cos(q * .9) * 2.4, false)
	for q in 8: var x := -7.2 if q % 2 else 7.2; var z := -6.4 + (q / 2) * 3.9; var m := prop("barrel", x, z, q, 1.35, .6); ask(x * .8, z, 2.5, "Kick it over", func(): _roll(m), func(): return not m.has_meta("gone"))
func _roll(m: MeshInstance3D) -> void:
	var a := m.global_position; var b := at(0, -1) + (a - at(0, -1)).normalized() * 1.2; b.y = a.y + .5; Game.player.act("slash1", 1.2); Sfx.at("hit_metal", a, -4, .6); m.set_meta("gone", 1); var tw := m.create_tween(); tw.tween_method(func(k: float): m.global_position = a.lerp(b, k) + Vector3(0, .4, 0); m.rotation = Vector3(PI / 2, atan2(b.x - a.x, b.z - a.z), k * 14.0), 0.0, 1.0, .85); await tw.finished
	if not is_instance_valid(m) or not on: return
	m.visible = false; Fx.explode(b, 3.6); Fx.light(b, Color(1, .6, .2), 9, .5, 14); Sfx.at("explode", b, 2); Fx.shake(.5); Field.harm(b, Data.UNDEAD, 4.4, Data.hp("guard", D.level) * .75, Game.player, {"knock": 8.0, "nb": true})

func _cradles() -> void:
	for q in 9:
		var x := (q % 3 - 1) * 4.4; var z := (q / 3 - 1) * 3.8 - 1.2; prop("cot", x, z, 0, .62, .45); if over: continue
		var S := {"open": false}; ask(x, z, 2.1, "Look", func(): _look(S), func(): return not S.open)
func _look(S: Dictionary) -> void:
	S.open = true; st.n += 1; Sfx.ui("paper", -8)
	if st.n < 9: say(EMPTY[st.n - 1])
	else: Game.give("ch22"); win("Empty. All nine. Somebody got them out.")

func _straw() -> void:
	for q in 5: prop("haystack" if q % 2 else "haybale", -7 + q * 3.5, -6.6, q, .9, .9)
	if over: return
	st["m"] = prop("scarecrow", 0, -2.0, 0, 1.25); ask(0, -2.0, 3.6, "Cut him down", func(): _scarecrow(), func(): return st.n == 0)
func _scarecrow() -> void:
	st.n = 1; var m: MeshInstance3D = st.m; Sfx.at("crumble", m.global_position); Fx.burst(m.global_position + Vector3.UP, {"n": 40, "col": Color(.8, .65, .3), "speed": 4.0, "size": .3, "grav": -4.0, "life": 1.0, "add": false}); m.visible = false; var u := foe("sentinel", 0, -2.0); u.make_elite("The Man in the Straw", "fire"); u.puppet.param("dye", Color(1.5, 1.1, .5)); say("He gets down by himself")

func _kennels() -> void:
	if over: return
	for q in 5:
		var x := (q - 2) * 3.4; var z := -5.2 - absf(q - 2.0) * -.7; var m := prop("cage", x, z, q, 1.0); m.global_position.y += 3.06; main.world.add_circle(at(x, z).x, at(x, z).z, .65, Deep.Y + 2.0, "deep"); var a := who("hound", x, z, 0, "idle"); a.scale = Vector3.ONE * .8
		ask(x, z + 1.0, 2.2, "Open it", func(): _let_out(m, a, x, z), func(): return m.visible)
func _let_out(m: MeshInstance3D, a: Puppet, x: float, z: float) -> void:
	m.visible = false; a.visible = false; st.n += 1; Sfx.at("hit_metal", a.global_position, -4, .8); Sfx.at("whine", a.global_position, 0)
	if st.n in [2, 4]: join("bone_hound", "hound", Data.DOGS.pick_random(), "had been waiting very patiently", "kennel%d" % st.n, at(x, z + 1.4), 8)
	else: Game.toast.emit("It goes past you, and up the stairs, and does not stop", "quest")
	if st.n == 3: say("There is somebody at the door with a bucket"); for q in 3: foe(["archer", "guard", "archer"][q], (q - 1) * 2.0, 7.0)
	if st.n == 5: win("That is all of them.")

func _pit() -> void:
	for q in 14: var a := q * TAU / 14; if q != 0: prop("fence", sin(a) * 6.2, -1 + cos(a) * 6.2, a, .85)
	for q in 5: prop("crate", -7.4 + q * 3.7, -8.0, q, 1.0, .5)
	if not over: ask(0, -1, 3.0, "Stand in the middle", func(): _wave(), func(): return st.n == 0)
func _wave() -> void:
	st.n += 1; if st.n > 3: D.loot(at(0, -5), true); souls(260); win("They would have made a great deal of money."); return
	say(["", "Something is let in", "More of them", "All of them"][st.n]); Sfx.ui("howl", -6)
	for q in ("hhh" if st.n == 1 else ("hhhha" if st.n == 2 else "hhhhhaa")): var a := randf() * TAU; foe(Data.LETTER[q], sin(a) * 7.0, -1 + cos(a) * 7.0)
	st["wait"] = 2.0

func _dark() -> void:
	st["men"] = []
	for q in 7:
		var x: float = [-6.4, -3.2, 0.4, 3.6, 6.6, -5.0, 5.2][q]; var z: float = [-1.0, 2.0, -.6, 1.6, -1.4, -5.6, -5.4][q]; prop("cot", x, z, q * .4, 1.0, .75)
		if not over: st.men.append(lying(["guard", "archer", "guard_d", "archer_b", "guard_b", "guard", "archer"][q], x, z + .2, q * .4 + 0.0, .5))
	prop("chest", 0, -7.4, 0, 1.2, .7); if not over: ask(0, -7.0, 2.6, "Take what they were guarding", func(): D.loot(at(0, -6), true); souls(320); win("Nobody so much as turns over."))
func _rouse() -> void:
	st["up"] = true; Game.toast.emit("They are awake", "warn"); Sfx.ui("horn", -6); Field.rally()
	for a: Puppet in st.men: if is_instance_valid(a): foe("archer" if a.kind.begins_with("archer") else "guard", a.global_position.x - c.x, a.global_position.z - c.z); a.visible = false

func _lesson() -> void:
	prop("stack_desk", 0, -6.6, 0, 1.0, 1.2); if over: return
	for q in 6:
		var x := (q % 3 - 1) * 4.2; var z := -1.6 + (q / 3) * 4.0; var a := who("mage", x, z, PI, "kneel_idle"); a.param("dye", Color(.6, .95, 1.5)); a.anim.active = false; var m := prop("ice_shard", x, z, q * 1.3, .85, .8)
		ask(x, z, 2.4, "Break the ice", func(): _thaw(q, m, a), func(): return m.visible)
	var b := who("peasant3", 0, -7.7, 0, "talk1"); b.param("dye", Color(.6, .95, 1.5)); b.anim.active = false; st["sir"] = b; ask(0, -5.2, 2.6, "Read what is on the desk", func(): _taught(), func(): return st.n >= 4)
func _thaw(q: int, m: MeshInstance3D, a: Puppet) -> void:
	m.visible = false; st.n += 1; Sfx.at("ice", m.global_position, 2); Fx.burst(m.global_position + Vector3.UP, {"n": 40, "col": Color(.7, .9, 1), "speed": 5.0, "size": .2, "grav": -9.0, "life": .8}); a.visible = false; var x := a.global_position.x - c.x; var z := a.global_position.z - c.z
	match q:
		1, 4: foe("mage", x, z); say("This one was only cold")
		3: var u := Field.spawn("civ", a.global_position, Data.HUMAN, D.level); u.flee = 40.0; say("She looks at you, and at the clock, and runs")
		_:
			var u := Field.spawn("mage", a.global_position, Data.HUMAN, D.level); u.worth = 0.0; u.take(1e9, null, {"nb": true}); say("Too long ago. She will still do")
	if st.n == 4: say("The lecture notes have thawed")
func _taught() -> void: points(2); win("It was a lecture about you. It was not finished, but he had most of it right.")

func _saints() -> void:
	for q in 3: var m := prop("statue", [-4.6, 4.6, 0.0][q], [-1.0, -1.0, -5.4][q], 0, .8, 1.1); st["s%d" % q] = m; st["a%d" % q] = [0, 1, 2][q]; m.rotation.y = st["a%d" % q] * PI / 2
	if over: return
	for q in 3: ask([-4.6, 4.6, 0.0][q], [-1.0, -1.0, -5.4][q], 3.0, "Turn her round", func(): _turn(q))
	prop("note", 0, 3.4, 0, 1.4); ask(0, 3.4, 2.2, "Read it", func(): main.hud.hint("THE FIRST, on the left, has turned her back on the door.\nTHE SECOND, on the right, cannot stop looking at the first.\nTHE THIRD, at the back, only ever wanted to go home.", 14); Sfx.ui("paper"))
func _turn(q: int) -> void:
	st["a%d" % q] = (int(st["a%d" % q]) + 1) % 4; var m: MeshInstance3D = st["s%d" % q]; Sfx.at("quake", m.global_position, -10, 1.6); m.create_tween().tween_property(m, "rotation:y", m.rotation.y + PI / 2, .6).set_ease(Tween.EASE_IN_OUT); Fx.dust(m.global_position, 1.4, 12); await get_tree().create_timer(.8, false).timeout
	if on and not over and st.a0 == 2 and st.a1 == 3 and st.a2 == 0: Fx.pillar(c, Fx.HOLY, 7, 1.4, 1.6); Sfx.ui("bell", -4); D.loot(at(0, -2), true); points(1); win("Something behind the wall sighs, and lets go.")

func _other() -> void:
	prop("stack_table", -4.0, -4.0, .3, 1.0, 1.3); prop("stack_desk", 3.6, -6.8, 0, .9, 1.0); prop("dg_sarc", 6.2, 1.0, PI / 2, 1.0, 1.0); prop("bone_pile", -6.6, 3.0, 0, 1.2, .9); if over: return
	st["man"] = who("skeleton", 0, .4, .4, "dig", "shovel"); ask(3.6, -5.6, 2.8, "Read his notes", func(): st.n = 1; points(1); say("Pages of it. In the margin, much later, in a different hand: SHE SMILED AT ME."), func(): return st.n == 0)
	ask(0, .4, 2.6, "Ask him if he would like to come", func(): _swept(), func(): return true, Color(.4, 1, .7))
func _swept() -> void:
	(st.man as Puppet).visible = false; join("skeleton", "guard", "The Sweeper", "minded the floor for two hundred years", "sweeper", at(0, .4), 24); main.director.voice("cl11b")
	if st.n == 0: points(1)
	win()

func _counting() -> void:
	for q in 2: prop("stack_desk", -3.0 + q * 6.0, -.6, PI, .95, 1.0); D.glow(at(-3.0 + q * 6.0, -.6) + Vector3(0, 1.7, 0), Color(1, .76, .4), 1.0, 5)
	for q in 3:
		var x := (q - 1) * 5.0; prop("chest", x, -6.2, 0, 1.5, .9); var what: String = ["strong", "ghost", "aim"][q]; var n: int = [4, 1, 2][q]; if over or Game.has("vault%d" % q): continue
		ask(x, -5.0, 2.6, func(): return "%s   (it wants %s)" % [["A lid that weighs as much as a horse", "A lock on the inside", "A latch, a long way up"][q], ["somebody strong", "somebody who does not need the lid", "a good shot, or two fair ones"][q]], func(): _vault(q, what, n), func(): return not Game.has("vault%d" % q))
func _vault(q: int, what: String, n: int) -> void:
	var A: Array = Field.allies().filter(func(u): return main.toil.worth(u, what) > 0); if main.toil.power(A, what) < n: Sfx.ui("deny"); say("Nobody here can do that. You could come back"); return
	Game.put("vault%d" % q); var u: Unit = A[0]; Sfx.at("order", u.global_position, -4); u.puppet.play(["claw1", "float_idle", "bow"][q], .8, .1, true); u.busy = .9; Sfx.at("chest", at((q - 1) * 5.0, -6), 0); souls(420); if range(3).all(func(k): return Game.has("vault%d" % k)): Game.flags["cmd_bonus"] = int(Game.flags.get("cmd_bonus", 0)) + 1; Game.toast.emit("+1 command", "soul"); win("It is very quiet in a bank with nothing in it.")

func _stores() -> void:
	var P: Array = Data.ITEMS.keys().filter(func(q): return not q in Game.bag and not q in Data.TOLD and Data.ITEMS[q].q >= 2); P.shuffle(); st["pool"] = P.slice(0, 3)
	for q in 3: prop("stack_table", (q - 1) * 5.0, -3.4, 0, .62, .9); if not over and q < st.pool.size(): var id: String = st.pool[q]; D.glow(at((q - 1) * 5.0, -3.4) + Vector3(0, 1.6, 0), Data.QCOL[Data.ITEMS[id].q], 1.2, 5); ask((q - 1) * 5.0, -2.4, 2.3, "Take %s" % Data.ITEMS[id].n, func(): _took(id), func(): return st.n == 0)
	for q in 6: var x := -7.6 if q % 2 else 7.6; var a := who("knight", x, -5.0 + (q / 2) * 4.4, PI / 2 if x < 0 else -PI / 2, "idle_guard"); a.anim.active = false; a.param("dye", Color(.45, .45, .5)); st["k%d" % q] = a; if over: a.visible = q > 1
func _took(id: String) -> void:
	st.n = 1; Game.give(id); say("Six suits of armour. Two of them breathe out."); for q in 2: var a: Puppet = st["k%d" % q]; a.visible = false; foe("knight", a.global_position.x - c.x, a.global_position.z - c.z).make_elite(Data.person("knight").name, "stone")

func _hole() -> void:
	prop("stack_desk", -4.4, -6.0, 0, .9, 1.0); for q in 4: prop("crate", 3.4 + (q % 2) * 1.0, -6.6 + (q / 2) * 1.0, q, 1.0, .6)
	if not over: ask(0, -7.0, 3.0, "Knock on the panel", func(): _found())
func _found() -> void:
	main.director.voice("cl14b"); var n: int = await pick("A voice in the wall", ["Tell me where everything is.   (every chest, and everything that wants a pair of hands, on your map)", "Then come out. You will be useful.   (Father Linus Peck serves you, and costs no command)"])
	if over or not on: return
	if n == 0:
		Game.put("told"); for S in main.toil.sites: Game.put("s" + S.id)
		points(1); win("A great many pieces of paper come out through the crack, one at a time.")
	else: join("wraith", "priest", "Father Linus Peck", "wrote it all down", "peck", at(0, -5.4)); win("It takes him some time to come out. He is very sorry about the dust.")

func _powder() -> void:
	for q in 18:
		var x: float = -7.4 + q * 2.95 if q < 6 else ((-7.7 if q < 9 else 7.7) if q < 12 else (-3.2 if q < 15 else 3.2)); var z: float = -7.7 if q < 6 else ((q % 3) * 3.6 - 3.4 if q < 12 else (q % 3) * 1.15 - 1.6); var m := prop("barrel", x, z, q, 1.1, .55); st["b%d" % q] = m
		if over: m.visible = q % 3 == 0
	if over: return
	for q in 5: var x: float = [-5.6, -2.6, 0.0, 2.8, 5.8][q]; var z: float = [-4.6, -5.4, -6.0, -5.2, -4.4][q]; var m := prop("crate", x, z, q, .62); ask(x, z, 1.9, "Grab it", func(): _grab(m), func(): return m.visible)
func _grab(m: MeshInstance3D) -> void:
	m.visible = false; st.n += 1; souls(110)
	if not st.has("fuse"): st["fuse"] = 15.0; say("Something has started to hiss"); Sfx.ui("whine", -6)
func _boom() -> void:
	var p: Player = Game.player; var inside: bool = absf(p.global_position.x - c.x) < 9.2 and absf(p.global_position.z - c.z) < 9.2; Sfx.ui("explode", 6); Fx.shake(1.2); main.hud.flash(.8); for q in 6: Fx.explode(at(randf_range(-7, 7), randf_range(-7, 7)), 3.6)
	for q in 18: (st["b%d" % q] as Node3D).visible = false
	for u in Field.allies(): if absf(u.global_position.x - c.x) < 9.2 and absf(u.global_position.z - c.z) < 9.2: u.take(u.mhp * .5, null, {"knock": 9.0, "nb": true})
	if inside: p.take(Game.max_hp() * .6, null)
	win("%s" % ("You were nearly out" if inside else "That is that")); if st.n >= 5: points(1); say("You got all of it")

func _beds() -> void:
	for q in 8: var x := (q % 4 - 1.5) * 4.0; var z := -5.6 if q < 4 else .6; prop("cot", x, z, 0, 1.05, .8); if not over: st["m%d" % q] = lying(["guard", "archer", "knight_b", "guard_c", "guard_b", "stoker", "guard_d", "archer_b"][q], x, z + .9, 0, .5)
	if over: return
	st["dr"] = who("woman2", 0, -2.6, 0, "idle"); ask(0, -2.6, 3.0, "Talk to her", func(): _surgeon())
func _surgeon() -> void:
	var n: int = await pick("The surgeon", ["Let them sleep.", "They can sleep later.   (all eight of them get up for you)"]); if over or not on: return
	if n == 0: main.director.voice("cl16b"); points(2); win("She has pulled a chair up to the first one."); return
	main.director.voice("cl16c"); (st.dr as Puppet).visible = false; var u := Field.spawn("civ", at(0, -2.4), Data.HUMAN, D.level); u.flee = 40.0; var full := 0
	for q in 8:
		var a: Puppet = st["m%d" % q]; var k: String = ["skeleton", "skeleton_archer", "revenant", "skeleton", "zombie", "zombie", "skeleton", "skeleton_archer"][q]; a.visible = false
		if Game.used() + int(Data.UNITS[k].cost) <= Game.command(): var e := {"kind": k, "src": "guard", "body": a.kind, "name": Data.person("guard", a.kind).name, "epi": "was going to be all right", "lv": 0, "kills": 6, "id": Game.next_id}; Game.next_id += 1; Game.roster.append(e); Field.conscript(e, a.global_position - Vector3(0, .5, 0)); Fx.rise(a.global_position)
		else: full += 1
	Sfx.ui("raise", 0); if full > 0: souls(90.0 * full)
	win("They get up very neatly, one after another, and one of them straightens his blanket.")

func _vein() -> void:
	for q in 7: prop("obsidian", [-7.4, 7.2, -7.0, 7.4, -3.4, 3.6, -7.2][q], [-7.0, -6.6, -1.0, 0.4, -7.6, -7.4, 4.4][q], q, 1.2, .5)
	var h := prop("boulder", 0, -6.8, 0, 2.3, 1.1); st["heart"] = D.glow(at(0, -6.0) + Vector3(0, 1.8, 0), Color(1, .35, .08), 3.0, 14); h.global_position.y += .9
	if not over: ask(0, -5.2, 2.2, "Take a piece of it", func(): Game.give("re21"); Sfx.at("hit_metal", at(0, -6), 2, .5); Fx.shake(.6); souls(300); Field.rally(); win("It beats, once, in your hand."))

# ------------------------------------------------------------------ while you are in there
func update(dt: float) -> void:
	if not on: return
	t += dt; var p: Player = Game.player
	if i == 17 and st.has("heart"): (st.heart as OmniLight3D).light_energy = 5.0 + 3.5 * pow(maxf(sin(t * 2.4), 0.0), 6.0)
	if over: return
	match i:
		3: if t > 1.0 and left() == 0: win("There is not a drop left."); D.loot(at(0, 2), false); souls(180)
		5: if st.n == 1 and left() == 0: D.loot(at(0, -1), true); souls(240); win("It was only straw. It was mostly only straw.")
		7: if st.n > 0 and left() == 0: st["wait"] = float(st.get("wait", 0.0)) - dt; if st.wait <= 0: _wave()
		8:
			if not st.has("up"):
				if p.global_position.z < c.z + 8.0 and (p.speed_now > 4.4 or p.combat > 5.5): _rouse()
			elif left() == 0: D.loot(at(0, -6), false); souls(200); win("Nobody is asleep in here now.")
		13: if st.n == 1 and left() == 0: win("The other four really are empty. You check.")
		15:
			if st.has("fuse"):
				var was: float = st.fuse; st.fuse = was - dt; if int(was) != int(st.fuse) and st.fuse < 11.0: Sfx.ui("ui_click", -2 - int(st.fuse)); if int(st.fuse) in [10, 5]: Game.toast.emit("%d seconds" % int(st.fuse), "warn")
				if st.fuse <= 0: _boom()
		17: if p.global_position.z < c.z + 8.6: st["beat"] = float(st.get("beat", 1.2)) - dt; if st.beat <= 0: st["beat"] = 1.75; _beat()
func _beat() -> void:
	## most of the floor, but never all of it, and never the same bit twice
	st.n += 1; var L := []
	for x in 5: for z in 5: if (x * 2 + z + int(st.n) * 3) % 5 < 3: L.append(at((x - 2) * 3.5, (z - 2) * 3.5))
	for q in L: Fx.telegraph(q, 1.6, 1.05, Color(1, .35, .1))
	await get_tree().create_timer(1.05, false).timeout; if not on or over: return
	Sfx.at("fire", c, -2, .7); for q in L: Fx.burst(q + Vector3(0, .1, 0), {"n": 9, "col": Color(1, .45, .12), "speed": 3.4, "size": .7, "grav": 1.5, "life": .5}); var p: Player = Game.player; if Vector2(p.global_position.x - q.x, p.global_position.z - q.z).length() < 1.6: p.take(Game.max_hp() * .11, null)
