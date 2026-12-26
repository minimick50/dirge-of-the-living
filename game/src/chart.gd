class_name Chart extends Control
## The map, and everything marked on it. Point at a mark and it says what it is.
signal told(t: String, at: Vector2)
signal chosen(i: int)
const S := 806.0
const KEY := [["you", "You"], ["ws", "A waystone"], ["task", "Your task"], ["ward", "A Ward of Dawn"], ["champ", "A champion of the living"], ["grudge", "Someone who killed you"], ["village", "A lamp still lit"], ["waiting", "Someone who never left"], ["stayed", "Someone who did not run"], ["barrow", "A barrow"], ["crypt", "A dragon over the door"], ["wyrm", "Old Marigold"], ["post", "A sky post"], ["bag", "A balloon"], ["shore", "A shore of the lake"], ["work", "Work for the dead"], ["face", "A face, on a post"], ["shut", "Tallowcross"], ["still", "The still-room"]]
var main: Node; var marks := []; var on := -1; var hand := Vector2(S, S) * .5; var felt := false

static func spot(p: Vector3) -> Vector2: return (Vector2(p.x, p.z) / 1280.0 + Vector2(.5, .5)) * S
func put(k: String, p: Vector3, t: String, a := 1.0, c := Color.WHITE, i := -1) -> void: marks.append({"k": k, "at": spot(p), "t": t, "a": a, "c": c, "i": i})
func has(k: String) -> bool: return marks.any(func(m): return m.k == k)
func open_(r: int) -> bool: return r == 0 or Game.has(["", "w1", "w2", "w3", "w4", "w6"][r])
func _init(m: Node) -> void: main = m; size = Vector2(S, S); mouse_filter = Control.MOUSE_FILTER_STOP; mouse_exited.connect(func(): _say(-1))
func _ready() -> void: _read()

func _read() -> void:
	var W: World = main.world; var land := func(r: int) -> String: return (Data.REGIONS[r] as String).replace("The A", "the A")
	for w in W.info.wards: if not Game.has(w.id): put("ward", main.where(w.id), "A Ward of Dawn. It keeps you out of %s. Level %d." % [land.call(int(w.to)), int(w.level)])
	for i in 4: if main.village.open_(i): put("village", main.village.gate(i), "%s. %s" % [main.village.P(i).n, "Nobody lives there now." if main.village.ended(i) else "There is a lamp still lit, and somebody who might come back to it."], 1.0, Color(.98, .85, .55) if not main.village.ended(i) else Color(.4, .85, .65))
	if main.brew.open_(): put("still", main.brew.site(), "The still-room.")
	if open_(5) and main.tallow.gate_p != Vector3.ZERO: put("shut", main.tallow.gate_p, "Tallowcross.")
	for id in Data.FACES:
		var f: Vector3 = main.where(Data.FACES[id][0]) + Data.FACES[id][1]; if not id in Game.bag and open_(W.region_at(f.x, f.z)): put("face", f, "A face, on a post. It could be yours.")
	for k in Data.CHAMPIONS:
		var q: Array = Data.CHAMPIONS[k]; if Game.step >= 2 and not Game.has(k) and open_(int(q[3])): put("champ", main.where(q[5]) + q[6], "%s, %s. Level %d. %s." % [q[0], q[1], int(q[4]), Data.TRAITS[q[7]][0]], 1.0, Data.TRAITS[q[7]][2])
	for i in 6:
		var q: Array = Data.RESTLESS[i]; if Game.step >= 1 and not Game.has("rest%d" % i) and open_(int(q[6])): put("waiting", main.where(q[4]) + q[5], "Somebody is still waiting here.")
		if main.stay.done(i) == 0 and main.stay.ready_(i): put("stayed", main.stay.home(i), "%s. Somebody who is not running away." % Data.STAYED[i].t)
		if Game.step > 1 and open_(i): var was := Game.has("six%d" % i); put("barrow", main.where("barrow%d" % i), "The Barrow of %s.%s" % [Data.SIX[i][0], " It is empty now." if was else " Level %d." % int(Data.SIX[i][3])], .35 if was else 1.0)
		if Game.has("wy_met") and open_(i): var was := Crypt.has_(i); put("crypt", main.crypt.doors[i], "%s. %s" % [Crypt.NAME[i], "You have what was in it." if was else "There is a dragon over the door. Level %d." % Crypt.LV[i]], .35 if was else 1.0)
	for i in 7:
		var k: String = Shore.ALL[i]; if Game.step > 1 and (main.shore.open(i) or i == 6): put("shore", main.where(k), "%s. %s" % [main._pname(k), "Yours." if main.shore.done(k) else ("Level %d." % int(Data.SHORES[k][2]) if i < 6 or main.shore.done("harbour") else "You would need a ship.")], .4 if main.shore.done(k) else 1.0)
	if Game.has("wy_met"):
		put("wyrm", main.wyrm.bed_at(), "Old Marigold. %s" % ("She is up." if main.wyrm.raised() else "%d of 6 pieces of her." % Crypt.count()), 1.0 if Crypt.count() > 0 else .4)
		for z in main.sky.posts: if z.hp > 0: put("post", z.p, "A sky post. They are looking up.")
		for z in main.sky.bags: if z.hp > 0: put("bag", z.o, "A balloon, with somebody in it.")
	for q in main.toil.sites: if Game.has("s" + q.id): var was: bool = main.toil.done(q); put("work", q.at, "%s. %s" % [Toil.JOB[q.k][0], "Done." if was else "It wants %s." % Toil.JOB[q.k][4]], .35 if was else 1.0)
	for g in main.legend.grudges(): put("grudge", Vector3(g.at[0], 0, g.at[1]), "%s, who killed you%s. Level %d." % [g.name, "" if int(g.n) == 1 else " %d times" % int(g.n), int(g.get("lv", Game.level))])
	for p in main.quest.spots(): put("task", p, "%s. %s." % [main.quest.step().t, (main.quest.current().text as String).trim_suffix(".")])
	for i in 6: if Game.has("ws%d" % i): put("ws", main.where("ws%d" % i), main._pname("ws%d" % i) + ".", 1.0, Color.WHITE, i)
	put("you", Game.player.global_position, "You.", 1.0, Color.WHITE)

func _draw() -> void:
	for b in main.world.blights: draw_circle(spot(Vector3(b.x, 0, b.z)), b.r / 1280.0 * S, Color(.02, .12, .09, .34))
	for m in marks: mark(self, m.k, m.at, m.a, m.c)
	if on >= 0: draw_arc(marks[on].at, 17, 0, TAU, 32, Color(1, .97, .85), 2.5, true)
	if felt: draw_arc(hand, 9, 0, TAU, 24, Color(1, 1, 1, .8), 2, true); draw_circle(hand, 2, Color.WHITE)
static func mark(o: Control, k: String, c: Vector2, a := 1.0, col := Color.WHITE) -> void:
	match k:
		"ward": o.draw_circle(c, 11, Color(1, .75, .3, .9)); o.draw_arc(c, 15, 0, TAU, 24, Color(1, .8, .4), 2, true)
		"village": o.draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -1), c + Vector2(0, -9), c + Vector2(8, -1)]), Color(.35, .12, .06)); o.draw_rect(Rect2(c - Vector2(6, 1), Vector2(12, 9)), Color(.98, .85, .55) if col == Color.WHITE else col); o.draw_rect(Rect2(c + Vector2(-1.5, 3), Vector2(3, 5)), Color(.2, .1, .05))
		"still": o.draw_circle(c, 7, Color(.07, .08, .08)); o.draw_circle(c + Vector2(0, -2), 5, Color(.35, .95, .6)); o.draw_line(c + Vector2(-8, -4), c + Vector2(8, -4), Color(.3, .32, .34), 2.5)
		"shut": o.draw_rect(Rect2(c - Vector2(8, 8), Vector2(16, 16)), Color(.9, .85, .7)); o.draw_rect(Rect2(c - Vector2(2, 6.5), Vector2(4, 13)), Color(.85, .12, .08)); o.draw_rect(Rect2(c - Vector2(5.5, 3), Vector2(11, 4)), Color(.85, .12, .08))
		"face": o.draw_circle(c, 6, Color(.05, .06, .04, .85)); o.draw_circle(c, 3.6, Color(.7, .95, .4))
		"champ": o.draw_circle(c, 7, Color(.08, .05, .03, .8)); o.draw_arc(c, 7, 0, TAU, 20, Color(1, .8, .4) if col == Color.WHITE else col, 2.5, true)
		"waiting": o.draw_circle(c, 9, Color(.6, .9, 1, .35)); o.draw_circle(c, 4.5, Color(.9, .98, 1))
		"stayed": o.draw_circle(c, 7, Color(.2, .12, .05, .85)); o.draw_circle(c, 4.5, Color(1, .82, .5))
		"barrow": o.draw_arc(c, 8, PI, TAU, 12, Color(.45, .95, .8, a), 3, true); o.draw_line(c + Vector2(-10, 0), c + Vector2(10, 0), Color(.45, .95, .8, a), 3)
		"shore": var s := Color(.55, .82, 1, a); o.draw_circle(c, 9, Color(.05, .08, .12, .8)); o.draw_line(c + Vector2(0, -6), c + Vector2(0, 7), s, 2.5); o.draw_arc(c, 7, .25, PI - .25, 10, s, 2.5, true); o.draw_line(c + Vector2(-4, -3), c + Vector2(4, -3), s, 2.5)
		"crypt": var w := Color(1, .6, .15, a); o.draw_arc(c, 8, PI, TAU, 12, w, 3, true); o.draw_line(c + Vector2(-8, 0), c + Vector2(-8, 7), w, 3); o.draw_line(c + Vector2(8, 0), c + Vector2(8, 7), w, 3)
		"wyrm": o.draw_colored_polygon(PackedVector2Array([c + Vector2(-13, -5), c + Vector2(-4, -3), c + Vector2(0, -8), c + Vector2(4, -3), c + Vector2(13, -5), c + Vector2(5, 3), c + Vector2(0, 9), c + Vector2(-5, 3)]), Color(1, .6, .15, a))
		"post", "bag": o.draw_circle(c, 6, Color(.1, .04, .02, .8)); o.draw_circle(c, 4, Color(1, .35, .2) if k == "post" else Color(1, .85, .5))
		"work": o.draw_rect(Rect2(c - Vector2(5, 5), Vector2(10, 10)), Color(.08, .1, .04, .8)); o.draw_rect(Rect2(c - Vector2(5, 5), Vector2(10, 10)), Color(.8, .95, .5, a), false, 2.5)
		"grudge": for v in [Vector2(7, 7), Vector2(7, -7)]: o.draw_line(c - v, c + v, Color(1, .15, .1), 3)
		"task": o.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -11), c + Vector2(9, 0), c + Vector2(0, 11), c + Vector2(-9, 0)]), Color(.85, .1, .06))
		"ws": o.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(8, 0), c + Vector2(0, 8), c + Vector2(-8, 0)]), Color(.1, .9, .6))
		"you": var y: float = -Game.player.yaw; o.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -15).rotated(y), c + Vector2(9, 10).rotated(y), c + Vector2(0, 5).rotated(y), c + Vector2(-9, 10).rotated(y)]), Color(.1, .75, .5))

func _near(p: Vector2) -> int:
	var b := -1; var d := 17.0
	for i in marks.size(): var e: float = p.distance_to(marks[i].at); if e <= d: d = e; b = i
	return b
func _say(i: int) -> void:
	if i == on: return
	on = i; queue_redraw(); told.emit("" if i < 0 else marks[i].t, global_position + (Vector2.ZERO if i < 0 else marks[i].at))
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion: felt = false; _say(_near(e.position))
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: var i := _near(e.position); if i >= 0 and marks[i].i >= 0: chosen.emit(marks[i].i)
func _process(dt: float) -> void:
	## on a gamepad the right stick is the finger
	var v := Input.get_vector("look_l", "look_r", "look_u", "look_d") if not Input.get_connected_joypads().is_empty() else Vector2.ZERO; if v.length() < .2: return
	hand = (hand + v * dt * 380.0).clamp(Vector2.ZERO, size); felt = true; queue_redraw(); _say(_near(hand))
