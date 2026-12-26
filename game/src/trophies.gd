class_name Trophies extends Node
## The Hall of the Defeated, from inside. There was nothing in it when you started

const STAND := [["hale", -6.9, 12.0], ["elowen", 6.9, 12.0], ["bram", -6.9, 4.0], ["ysolde", 6.9, 4.0], ["cassian", -6.9, -4.0], ["hart", 6.9, -4.0]]
const POSE := {"hale": ["kneel_idle", .8, "greatsword"], "elowen": ["knees_idle", .5, "staff_priest"], "bram": ["kneel_idle", 1.4, "axe"], "ysolde": ["knees_idle", 1.2, "staff_mage"], "cassian": ["kneel_idle", .3, "dawnblade"]}
const SAID := {"hale": "He held the keep at Dunmere, with nine men and a gate that did not shut. He asked you to stop. You remember that.", "elowen": "She mended everybody who was brought to her, for eleven years. She tried to mend you.", "bram": "He knew every tree in Blackpine. He had names for most of them. He had one for you, as well.", "ysolde": "She taught four hundred people to read. She was half way through a sentence.", "cassian": "The last of them. He was not the strongest, or the cleverest. He was only the one who was still there."}
const MODEL := {"weir": ["chapel", -1.15, .62, .034], "fair": ["big_tent", .1, .86, .05], "sawyer": ["gallows", 1.35, .5, .075], "harbour": ["halcyon_dead", .62, -.1, .022], "kings": ["mausoleum", 1.45, -.45, .055], "engine": ["trebuchet", -.1, -.85, .034], "isle": ["lighthouse", .0, .02, .016]}
var main: Node; var on := false; var sat := false; var cam: Camera3D; var me: Puppet; var t := 0.0; var fire: OmniLight3D; var table: Array = []; var free_ := false; var talk := 3.0; var ang := 0.0

func at(x: float, y: float, z: float) -> Vector3: return Vector3(Deep.X0 + x, Deep.Y + y, z)
func place() -> void:
	var q: Dictionary = main.necro.plot("hall"); var b := Basis(Vector3.UP, q.yaw); var p: Vector3 = main.world.ground(Vector3(q.x, 0, q.z) + b * Vector3(0, 0, -8.6)); if Game.nb("hall") == 0: return
	var m := Mats.prop("barrow_door"); m.add_to_group("state"); main.add_child(m); m.global_transform = Transform3D(b, p); var f := b * Vector3(0, 0, 1); main.world.add_box(p.x - f.x * 2.8, p.z - f.z * 2.8, 4.6, 2.6, q.yaw, p.y + 4.5, "nb"); for s in [-1, 1]: main.world.add_circle(p.x + f.z * 3.4 * s - f.x * .6, p.z - f.x * 3.4 * s - f.z * .6, 1.9, p.y + 4, "nb")
	main.thing(main.world.ground(p + f * 3.4), 3.4, "Go into the Hall of the Defeated", func(): main.deep.enter("hall"), func(): return Game.nb("hall") > 0 and main.necro.siege.is_empty(), Color(.6, .9, .8))
func air() -> void: main.atmos.override = Atmos.profile(-1, {"v": .8, "top": Color(.01, .01, .014), "hor": Color(.02, .02, .025), "cloud": Color(.01, .01, .012), "sunc": Color(0, 0, 0), "e": 0.0, "amb": Color(.62, .58, .56), "ae": 2.7, "fog": Color(.09, .075, .06), "fd": .005, "cov": 0.0, "st": 0.0, "au": 0.0, "di": 0.0})
func _put(k: String, p: Vector3, yaw := 0.0, s := 1.0) -> MeshInstance3D: var n := Mats.prop(k); main.deep.add_child(n); n.global_transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), p); return n
func _plate(p: Vector3, t_: String, yaw := 0.0, sz := 30) -> void: var l := Label3D.new(); l.text = t_; l.font = UI.font("Cinzel", 600); l.font_size = sz; l.outline_size = 6; l.pixel_size = .004; l.modulate = Color(.95, .82, .5); l.outline_modulate = Color(0, 0, 0, .8); l.visibility_range_end = 15.0; main.deep.add_child(l); l.global_position = p; l.rotation.y = yaw
func _spot(p: Vector3, to: Vector3, e: float, a := 26.0) -> void: var l := SpotLight3D.new(); l.light_color = Color(1, .86, .66); l.light_energy = e; l.spot_range = 9.0; l.spot_angle = a; l.spot_attenuation = .7; main.deep.add_child(l); l.look_at_from_position(p, to, Vector3.RIGHT if absf((to - p).normalized().y) > .98 else Vector3.UP)
func look(p: Vector3, r: float, h: String, f: Callable) -> void: main.deep.thing(p, r, "Look at %s" % h, func(): main.menu.leaf(h.capitalize() if h.length() < 24 else h, f.call()), func(): return not sat, Color(0, 0, 0, 0))

# ------------------------------------------------------------------ what is in it
func build() -> void:
	var D: Deep = main.deep; var W: World = main.world; on = true; sat = false; table = []; t = 0.0; D.goal = "hall"; D.rooms[0]["mid"] = at(0, 0, 0); D.start_at = at(0, 0, 16.5); _put("hall_room", at(0, 0, 0))
	for s in [-1, 1]: W.add_box(Deep.X0 + s * 8.9, 0, .9, 21, 0, Deep.Y + 10, "deep"); for z in range(-20, 24, 8): W.add_box(Deep.X0 + s * 8.5, z, .65, 1.25, 0, Deep.Y + 9, "deep")
	W.add_box(Deep.X0, 20.5, 9, .8, 0, Deep.Y + 10, "deep"); W.add_box(Deep.X0, -19.6, 9, 1.2, 0, Deep.Y + 10, "deep"); fire = D.glow(at(0, 1.6, -17.6), Color(1, .56, .24), 4.2, 17); D.glow(at(0, 3.6, -11.0), Color(1, .8, .56), 2.2, 9); D.glow(at(0, 3.0, 18), Color(.6, .72, .95), .9, 9)
	for z in [-8, 0, 8]: D.glow(at(0, 5.6, z), Color(1, .78, .5), 4.0, 17)
	D.thing(at(0, 0, 18.2), 3.0, "Go out", func(): D.leave(), func(): return not sat, Color(.6, .72, .95)); _great(); _shields(); _lake(); _fish(); _walls(); _guests()
	var th := _put("bone_throne", at(0, .55, -15.0), 0.0, .95); th.name = "seat"; W.add_box(Deep.X0, -15.6, 1.2, .7, 0, Deep.Y + 2.4, "deep"); D.thing(at(0, 0, -11.6), 3.0, "Sit down", func(): sit(), func(): return not sat, Color(.4, 1, .75))
func _great() -> void:
	for q in STAND:
		var p := at(q[1], 0, q[2]); var yaw: float = PI / 2 if q[1] < 0 else -PI / 2; main.world.add_box(p.x, p.z, .75, .75, 0, Deep.Y + 2, "deep"); _put("hall_plinth", p, yaw); _spot(p + Vector3(2.6 if q[1] < 0 else -2.6, 5.2, 0), p + Vector3.UP * 1.5, 8.0); var front := p + Vector3(1.7 if q[1] < 0 else -1.7, 0, 0); var k: String = q[0]
		if k == "hart":
			if not Game.has("hart_done"): _plate(p + Vector3(-.65, .42, 0), "Reserved", yaw); continue
			Town.carve(main.deep, "hart", "", "idle", .4, p + Vector3(0, .75, 0), yaw, .62, Color(.86, .87, .9)); _plate(p + Vector3(-.65, .42, 0), "Nobody's", yaw); look(front, 2.2, "the White Hart", func(): return "Seventeen hands, and white. %s" % ("You let it go. This is only stone." if int(Game.flags.get("hart_done", 0)) == 1 else "It follows you now, when it feels like it. This is only stone.")); continue
		if not Game.has("boss_" + k): _plate(p + Vector3(.65 if q[1] < 0 else -.65, .42, 0), "Not yet", yaw); continue
		var P: Array = POSE[k]; Town.carve(main.deep, k, P[2], P[0], P[1], p + Vector3(0, .75, 0), yaw, 1.12); _plate(p + Vector3(.65 if q[1] < 0 else -.65, .42, 0), Data.UNITS[k].n, yaw, 24); var n := int(Game.flags.get("tries_" + k, 0)); look(front, 2.2, Data.UNITS[k].n, func(): return "%s\n\n%s\n%s" % [SAID[k], "You did it the first time." if n == 0 else "He killed you %s first." % ("once" if n == 1 else "%d times" % n) if k in ["hale", "bram", "cassian"] else ("You did it the first time." if n == 0 else "She killed you %s first." % ("once" if n == 1 else "%d times" % n)), "Fought again since then: %d." % int(Game.flags.get("echo_" + k, 0)) if int(Game.flags.get("echo_" + k, 0)) > 0 else ""])
func _shields() -> void:
	## twelve hooks, six to a side
	var i := 0
	for k in Data.CHAMPIONS:
		var s := -1.0 if i % 2 == 0 else 1.0; var z := 14.0 - (i / 2) * 5.6; var p := at(s * 7.8, 3.5, z); var yaw := PI / 2 if s < 0 else -PI / 2; i += 1; var C: Array = Data.CHAMPIONS[k]; if not Game.has(k): continue
		var m := _put("hall_shield", p, yaw, .95); var col: Color = Data.TRAITS[C[7]][2]; var l := OmniLight3D.new(); l.light_color = col; l.light_energy = .7; l.omni_range = 2.6; main.deep.add_child(l); l.global_position = p + Vector3(-s * .7, 0, 0); _plate(p + Vector3(-s * .28, -.72, 0), C[0], yaw, 24); m.set_meta("k", k)
	var n: int = Data.CHAMPIONS.keys().filter(func(k): return Game.has(k)).size(); if n > 0: look(at(-4.6, 0, 15.4), 2.0, "the shields", func(): return "%s\n\n%s" % ["\n".join(Data.CHAMPIONS.keys().filter(func(k): return Game.has(k)).map(func(k): return "%s, %s" % [Data.CHAMPIONS[k][0], Data.CHAMPIONS[k][1]])), "There are %d empty hooks." % (12 - n) if n < 12 else "There are no empty hooks."])
func _lake() -> void:
	var p := at(0, 0, 9.0); _put("hall_lake", p); main.world.add_box(p.x, p.z, 2.3, 1.3, 0, Deep.Y + 1, "deep"); var n := 0
	for k in Shore.ALL:
		if not main.shore.done(k): continue
		var q: Array = MODEL[k]; n += 1; _put(q[0], p + Vector3(q[1], .97, q[2]), n * 1.3, q[3])
	main.deep.glow(p + Vector3(0, 2.4, 0), Color(.8, .92, 1), .9, 4.5); look(p + Vector3(0, 0, -2.0), 2.3, "the lake", func(): return "Somebody has made the whole of it, out of whatever there was. The water is a tray.\n\n%s" % ("There is nothing round the edge of it yet." if n == 0 else "\n".join(Shore.ALL.filter(func(k): return main.shore.done(k)).map(func(k): return "%s%s" % [main._pname(k), "" if Game.has("sx_" + k) else "   (there is more to do there)"]))))
func _fish() -> void:
	var n: int = main.lake.caught(); var p := at(-7.75, 1.7, 8.0); _put("hall_case", p, PI / 2); var i := 0; _spot(p + Vector3(3.0, 3.6, 0), p, 7.0, 40.0); _plate(p + Vector3(.1, -.8, 0), "OUT OF THE LAKE", PI / 2, 22)
	for c in Data.CATCH:
		if Game.has("ct_" + c[0]): var f := _put("bonefish" if int(c[5]) == 1 else "crate", p + Vector3(.16, .62 - (i / 7) * .52, 1.9 - (i % 7) * .63), 0.0, clampf(float(c[6]) * .2, .12, .5) if int(c[5]) == 1 else .22); f.rotation.y = 0.0 if int(c[5]) == 1 else .4
		i += 1
	look(p + Vector3(1.8, -1.7, 0), 2.0, "what came out of the lake", func(): return "%d of %d.\n\n%s" % [n, Data.CATCH.size(), "\n".join(Data.CATCH.filter(func(c): return Game.has("ct_" + c[0])).map(func(c): return c[3])) if n > 0 else "There is a hook here for each of them. There is a big one at the end."])
func _walls() -> void:
	## whatever anybody has painted, and whatever was nailed up about you
	if Game.has("tw_portrait") or Game.has("tw_group"):
		var g := Game.has("tw_group"); var p := at(0, 5.6, -18.7); _put("hall_frame", p, 0.0, 1.35); var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(1.55, 1.98); m.mesh = q; var s := StandardMaterial3D.new(); s.albedo_texture = load("res://assets/icons/poster%d.png" % (0 if g else main.notice.likeness())); s.roughness = .6; s.emission_enabled = true; s.emission_texture = s.albedo_texture; s.emission_energy_multiplier = .25; m.material_override = s; main.deep.add_child(m); m.global_position = p + Vector3(0, 0, .02)
		look(at(3.4, 0, -14.6), 2.0, "the painting", func(): return "Everybody. In a row. She has put you in at the end, and you are the only one who is not smiling." if g else "It is a good likeness. She has made you a little taller. She has not left anything out.")
	var i := 0
	for r in 6: if Game.has("six%d" % r): var c := _put("dg_candles", at(5.4 + (i % 3) * .75, .0, -16.4 + (i / 3) * .9), i * 1.0, .8); i += 1; c.visible = true
	if i > 0: look(at(5.6, 0, -14.2), 1.9, "the candles", func(): return "One for each of the six who came before you:\n\n%s" % "\n".join(range(6).filter(func(r): return Game.has("six%d" % r)).map(func(r): return Data.SIX[r][0])))
	for r in 6: if Game.has("raid%d" % r): _put("grave_banner", at(-7.4 if r % 2 else 7.4, 0, -11.5 + (r / 2) * 1.0), 0.0, .9)
	var K: int = main.town.done(); if K > 0:
		for j in mini(K, 9): _put(["crate", "barrel", "crate", "dg_urns", "crate"][j % 5], at(-6.4 + (j % 3) * .8, .62 * (j / 6), -16.8 + (j % 6) / 3 * .8), j * .7, .5)
		look(at(-5.2, 0, -14.4), 2.0, "what they have brought home", func(): return "They always bring you something.\n\n%s" % "\n".join(Parish.ERRANDS.keys().filter(func(e): return Game.has("tw_e_" + e)).map(func(e): return Parish.ERRANDS[e].h)))
func _guests() -> void:
	## the long table, and whoever has been asked to sit at it
	var p := at(0, 0, 1.0); _put("hall_table", p, PI / 2); main.world.add_box(p.x, p.z, .8, 3.1, 0, Deep.Y + 1, "deep"); var i := 0
	for s in [-1, 1]: for k in 4: _put("hall_chair", p + Vector3(s * 1.35, 0, -2.2 + k * 1.45), PI / 2 if s < 0 else -PI / 2)
	for l in Game.lts:
		if i >= 6 or l in Game.lt_on: continue
		var s := -1.0 if i % 2 == 0 else 1.0; var a := Puppet.new(); main.deep.add_child(a); a.setup(Data.UNITS[l].m); a.global_position = p + Vector3(s * 1.3, -.02, -2.2 + (i / 2) * 1.45); a.rotation.y = PI / 2 if s < 0 else -PI / 2; a.param("undeath", 1.0); a.param("rim", Fx.rim(.25)); a.play("throne", .6, 0); a.anim.advance(randf() * 2.0); table.append({"p": a, "k": l, "n": 0}); i += 1

# ------------------------------------------------------------------ sitting
const QUIPS := {"d_hale": ["The table is not level.", "I used to have a hall. It was smaller. There were more people in it."], "d_elowen": ["Nobody has touched the bread.", "I keep laying a place for somebody. I cannot think who."], "d_bram": ["That is not how you hang a fish.", "The dogs would have liked it in here."], "d_ysolde": ["Somebody has shelved the candles by height.", "You have spelt my name correctly. Thank you."], "d_tobias": ["I dug the drains for this place.", "You sit up straight, lad. There's company."], "d_cassian": ["Is that what I looked like?", "I do not mind. It is a good likeness. I do not mind."]}
func sit() -> void:
	if sat: return
	sat = true; var p: Player = main.player; p.control = false; await main.hud.fade(1, .5).finished; me = Puppet.new(); main.deep.add_child(me); me.setup("necromancer", "staff_bone"); me.global_position = at(0, 1.06, -14.55); me.rotation.y = 0.0; me.play("throne", .7, 0); p.visible = false; p.at_game = self; p.control = true; p.global_position = at(0, 0, -11.0); p.invuln = 1e9; main.hud.play.visible = false
	var A := Field.allies(); var i := 0
	for u in A: var s := -1.0 if i % 2 == 0 else 1.0; u.global_position = main.deep.near(at(s * (2.6 + (i % 4) / 2 * 1.3), 0, -9.0 + (i / 4) * 1.5)); u.turn(at(0, 0, -15), 9.0); u.busy = 1e6; u.hit_t = -1; u.puppet.play("kneel" if not u.def.get("fly", false) and not u.puppet.is_hound else "idle", 1.0, .1); i += 1
	cam = Camera3D.new(); cam.fov = 50; cam.far = 200; main.deep.add_child(cam); cam.current = true; ang = -.5; _view(0.0); Sfx.play_music("softly", 1.5); main.hud.fade(0, .9); if not Game.has("tw_sat"): Game.put("tw_sat"); Game.points += 1; Game.toast.emit("+1 skill point", "soul")
	main.director.voice("tw_seat"); Game.flags["tw_rest"] = Game.time + 420.0; main.hud.hint("You feel rested: 10% more experience for a while.   Space, or E, to get up.", 8)
func _view(dt: float) -> void: ang += dt * .07; var o := at(0, 1.5, -13.0); cam.look_at_from_position(o + Vector3(sin(ang) * 5.6, 1.1 + sin(ang * .5) * .5, cos(ang) * 6.4), at(0, 1.9, -14.4))
func hands(_dt: float) -> void: if t > .8 and (Input.is_action_just_pressed("dodge") or Input.is_action_just_pressed("use") or main.player.bot.get("up", false)): rise()
func rise() -> void:
	if not sat or cam == null: return
	var c := cam; cam = null; await main.hud.fade(1, .4).finished; var p: Player = main.player; if is_instance_valid(c): c.queue_free()
	if is_instance_valid(me): me.queue_free()
	p.at_game = null; p.visible = true; p.invuln = 1.0; p.cam.current = true; p.global_position = at(0, 0, -11.0); p.yaw = PI; main.hud.play.visible = true; for u in Field.allies(): u.busy = 0.0; u.idle()
	sat = false; Sfx.play_music("under", 2.0); main.hud.fade(0, .6)
func update(dt: float) -> void:
	t += dt; talk -= dt; if is_instance_valid(fire): fire.light_energy = 5.0 + sin(t * 9.0) * .35 + sin(t * 23.0) * .25
	if sat and cam: _view(dt)
	if talk <= 0 and not sat and not table.is_empty() and not Sfx.speaking():
		talk = randf_range(7.0, 12.0); var a: Dictionary = table.pick_random(); if is_instance_valid(a.p) and a.p.global_position.distance_to(main.player.global_position) < 9.0 and QUIPS.has(a.k): main.hud.shout(a.p, QUIPS[a.k][a.n % 2]); a.n += 1
func clear() -> void:
	if sat and main.player: main.player.at_game = null; main.player.visible = true; main.player.invuln = 1.0; main.player.cam.current = true; main.hud.play.visible = true
	on = false; sat = false; cam = null; me = null; table = []; fire = null
