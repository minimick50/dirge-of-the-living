extends Node3D
## Runs the game: title, loading, world state, encounters.

var world: World; var atmos: Atmos; var hum: Hum; var player: Player; var hud: Hud; var director: Director; var menu: Menu; var quest: Quest
var fight_from := 0.0; var things: Array = []; var camps := {}; var wards := {}; var bosses := {}; var boss_live := ""; var region := -1; var state := "boot"; var think := 0.0; var patrol := 25.0; var save_t := 60.0; var tobias: Puppet; var door: MeshInstance3D; var fight_hold := 0.0; var auto := {}; var lt_check := 5.0; var said := {}; var beacon: MeshInstance3D; var wild: Wild; var life: Life; var necro: Necro; var deep: Deep; var shore: Shore; var raid: Raid; var notice: Notice; var stay: Stay; var nave: Nave; var stacks: Stacks; var quiet: Quiet; var village: Village; var borrow: Borrow; var crypt: Crypt; var wyrm: Wyrm; var sky: Aloft; var brew: Brew; var battle: Battle; var streets: Streets; var toil: Toil; var realm: Realm; var hunt: Hunt; var growth: Growth; var fair: Fair; var lake: Lake; var below: Below; var court: Court; var hall: Hall; var town: Town; var trophies: Trophies; var tallow: Shut; var gunner: Gunner; var cellar: Cellar; var legend: Legend; var photo: Photo; var keep := []; var dying := false; var slow := 0.0
const KS := [["oldchapel", "a wedding ring", "r1"], ["harrow", "a wooden sword", "r2"], ["trapper", "a letter, much folded", "r3"], ["college", "a soldier's medal", "r4"], ["barracks", "a painted portrait", "r5"]]

func _ready() -> void:
	Game.main = self; process_mode = Node.PROCESS_MODE_ALWAYS; randomize(); inputs(); Settings.apply_window()
	for a in OS.get_cmdline_user_args(): var p := a.split("="); auto[p[0]] = p[1] if p.size() > 1 else "1"
	if auto.get("test", "") == "shots": get_viewport().disable_3d = true; Settings.quality = int(auto.get("q", "1")); Settings.grass = int(auto.get("g", "1"))
	menu = Menu.new(); add_child(menu); menu.loading(true)
	await get_tree().process_frame; await get_tree().process_frame; await get_tree().process_frame; if auto.has("test"): print("building ", Time.get_ticks_msec())
	world = World.new(); world.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(world); world.build(); Game.world = world
	atmos = Atmos.new(); add_child(atmos); hum = Hum.new(); hum.main = self; hum.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(hum); wild = Wild.new(); wild.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(wild); make_beacon(); life = Life.new(); life.main = self; add_child(life); necro = Necro.new(); necro.main = self; add_child(necro); deep = Deep.new(); deep.main = self; add_child(deep); shore = Shore.new(); shore.main = self; shore.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(shore); raid = Raid.new(); raid.main = self; raid.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(raid); notice = Notice.new(); notice.main = self; notice.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(notice); stay = Stay.new(); stay.main = self; stay.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(stay); nave = Nave.new(); nave.main = self; nave.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(nave); stacks = Stacks.new(); stacks.main = self; stacks.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(stacks); cellar = Cellar.new(); cellar.main = self; add_child(cellar); tallow = Shut.new(); tallow.main = self; tallow.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(tallow); trophies = Trophies.new(); trophies.main = self; trophies.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(trophies); town = Town.new(); town.main = self; town.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(town); hall = Hall.new(); hall.main = self; hall.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(hall); court = Court.new(); court.main = self; court.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(court); gunner = Gunner.new(); gunner.main = self; gunner.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(gunner); below = Below.new(); below.main = self; below.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(below); lake = Lake.new(); lake.main = self; lake.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(lake); fair = Fair.new(); fair.main = self; fair.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(fair); growth = Growth.new(); growth.main = self; growth.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(growth); hunt = Hunt.new(); hunt.main = self; hunt.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(hunt); realm = Realm.new(); realm.main = self; realm.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(realm); toil = Toil.new(); toil.main = self; toil.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(toil); streets = Streets.new(); streets.main = self; streets.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(streets); battle = Battle.new(); battle.main = self; battle.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(battle); village = Village.new(); village.main = self; village.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(village); borrow = Borrow.new(); borrow.main = self; borrow.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(borrow); crypt = Crypt.new(); crypt.main = self; crypt.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(crypt); wyrm = Wyrm.new(); wyrm.main = self; wyrm.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(wyrm); sky = Aloft.new(); sky.main = self; sky.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(sky); brew = Brew.new(); brew.main = self; brew.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(brew); quiet = Quiet.new(); quiet.main = self; quiet.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(quiet); legend = Legend.new(); legend.main = self; add_child(legend); photo = Photo.new(); photo.main = self; add_child(photo); Field.raised.connect(func(u): necro.on_raised(u); legend.on_raised(u)); get_viewport().scaling_3d_scale = Settings.scale; director = Director.new(); director.main = self; add_child(director); Game.director = director; quest = Quest.new(self); index()
	hud = Hud.new(); add_child(hud); hud.play.visible = false
	Field.died.connect(on_died); atmos.update(where("start"), 1, true); await get_tree().process_frame
	if not auto.has("test"): await warm()
	Ahead.settle()
	menu.loading(false); if auto.has("test"): var t: Node = load("res://tests/%s.gd" % ("bot" if auto.test == "play" else auto.test)).new(); t.main = self; add_child(t)
	elif auto.has("smoke"): smoke()
	else: title()

func smoke() -> void:
	## packaged-build check: title picture, then a new game that loads every kind of file
	if auto.has("pic"): title(); for i in 3: await get_tree().process_frame
	if auto.has("pic"): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(auto.pic); print("SMOKE title saved"); get_tree().quit(); return
	director.fast = true; menu.diff = 1; await begin(true); await get_tree().create_timer(4.0).timeout
	print("SMOKE OK  props ", world.info.inst.size(), "  lines ", Sfx.lines.size(), "  voice ", Sfx.stream("vo/g3") != null, "  music ", Sfx.stream("mus_title") != null, "  clips ", Puppet.anims().get_animation_list().size(), "  enemies ", Field.units.size(), "  step ", Game.step); get_tree().quit()

func _exit_tree() -> void:
	## leaving for the title screen: drop every reference the autoloads hold
	Game.player = null; Game.hud = null; Game.director = null; Game.world = null; Field.units = []; Field.corpses = []; Field.root = null; Field.rally()
	if is_instance_valid(Fx.root): Fx.root.queue_free()
	Fx.root = null; Engine.time_scale = 1.0; Sfx.hush()
	for a in Sfx.loops.keys(): Sfx.ambience(a, false)

func warm() -> void:
	## show every model and effect once behind the loading screen, so nothing hitches mid-fight
	var hold := Node3D.new(); add_child(hold); var c := Camera3D.new(); hold.add_child(c); var o := where("start") + Vector3(0, 30, 0); c.look_at_from_position(o + Vector3(0, 2, 16), o); c.current = true; var i := 0; var seen := {}
	for k in Data.UNITS:
		var d: Dictionary = Data.UNITS[k]
		if d.m == "" or seen.has(d.m): continue
		seen[d.m] = 1; var p := Puppet.new(); hold.add_child(p); p.setup(d.m, d.get("w", ""), d.get("off", "")); p.global_position = o + Vector3((i % 9 - 4) * 2.0, (i / 9) * 2.4 - 3, 0); i += 1
		if i % 3 == 0: await get_tree().process_frame
	for w in ["staff_bone", "scythe", "staff_dread", "shovel", "lantern", "torch", "dawnblade"]: var m: Node3D = Puppet.scene("res://assets/weapons/%s.glb" % w).instantiate(); Mats.dress(m); hold.add_child(m); m.global_position = o + Vector3(randf_range(-4, 4), 0, 2)
	Fx.rise(o); Fx.explode(o, 3); Fx.blood(o); Fx.holy(o); Fx.beam(o, o + Vector3(2, 2, 0)); Fx.pillar(o); Fx.telegraph(o, 3, .5); for q in ["soul", "arrow", "lance", "bonearrow"]: var pj := Proj.new(); pj.kind = q; pj.process_mode = Node.PROCESS_MODE_DISABLED; hold.add_child(pj); pj.build(); pj.global_position = o
	for k in 5: await get_tree().process_frame
	hold.queue_free(); Fx.shake_amt = 0; Fx.root.queue_free(); Fx.root = null

func inputs() -> void:
	if InputMap.has_action("use"): return
	var K := {"up": KEY_W, "down": KEY_S, "left": KEY_A, "right": KEY_D, "sprint": KEY_SHIFT, "dodge": KEY_SPACE, "use": KEY_E, "devour": KEY_X, "order_attack": KEY_Q, "order_follow": KEY_R, "order_hold": KEY_F, "recall": KEY_T, "form": KEY_G, "rank": KEY_C, "photo": KEY_P, "brew": KEY_V, "brew_next": KEY_B, "ride": KEY_H, "borrow": KEY_Z, "slot1": KEY_1, "slot2": KEY_2, "slot3": KEY_3, "slot4": KEY_4, "slot5": KEY_5, "book": KEY_TAB, "map": KEY_M, "journal": KEY_J, "menu": KEY_ESCAPE}
	var J := {"dodge": JOY_BUTTON_B, "use": JOY_BUTTON_A, "devour": JOY_BUTTON_Y, "order_attack": JOY_BUTTON_DPAD_UP, "order_follow": JOY_BUTTON_DPAD_DOWN, "order_hold": JOY_BUTTON_DPAD_LEFT, "map": JOY_BUTTON_DPAD_RIGHT, "slot2": JOY_BUTTON_X, "slot3": JOY_BUTTON_LEFT_SHOULDER, "slot4": JOY_BUTTON_RIGHT_SHOULDER, "slot5": JOY_BUTTON_RIGHT_STICK, "sprint": JOY_BUTTON_LEFT_STICK, "book": JOY_BUTTON_BACK, "menu": JOY_BUTTON_START}
	for a in K: InputMap.add_action(a, .35); var e := InputEventKey.new(); e.physical_keycode = K[a]; InputMap.action_add_event(a, e); if J.has(a): var j := InputEventJoypadButton.new(); j.button_index = J[a]; InputMap.action_add_event(a, j)
	for a in [["attack", MOUSE_BUTTON_LEFT], ["alt", MOUSE_BUTTON_RIGHT]]: InputMap.add_action(a[0]); var e := InputEventMouseButton.new(); e.button_index = a[1]; InputMap.action_add_event(a[0], e)
	for a in [["left", JOY_AXIS_LEFT_X, -1.], ["right", JOY_AXIS_LEFT_X, 1.], ["up", JOY_AXIS_LEFT_Y, -1.], ["down", JOY_AXIS_LEFT_Y, 1.], ["look_l", JOY_AXIS_RIGHT_X, -1.], ["look_r", JOY_AXIS_RIGHT_X, 1.], ["look_u", JOY_AXIS_RIGHT_Y, -1.], ["look_d", JOY_AXIS_RIGHT_Y, 1.], ["attack", JOY_AXIS_TRIGGER_RIGHT, 1.], ["alt", JOY_AXIS_TRIGGER_LEFT, 1.]]:
		if not InputMap.has_action(a[0]): InputMap.add_action(a[0], .18)
		var e := InputEventJoypadMotion.new(); e.axis = a[1]; e.axis_value = a[2]; InputMap.action_add_event(a[0], e)

# ------------------------------------------------------------------ places
var places := {}; var shut := -9
func index() -> void:
	for p in world.info.pois: places[p.id] = world.at(p.x, p.z)
	for c in world.info.camps: if not places.has(c.id): places[c.id] = world.at(c.x, c.z)
	for w in world.info.wards: places[w.id] = world.at(w.x, w.z)
	for b in world.info.bosses: places[b] = world.at(world.info.bosses[b][0], world.info.bosses[b][1])
	places["grave"] = world.at(world.info.grave[0], world.info.grave[1]); var c5: Array = world.info.c5; var wd: Array = world.info.wdir; places["flame"] = world.at(c5[0] - wd[0] * 25.0, c5[1] - wd[1] * 25.0)
func where(k: String) -> Vector3: return places.get(k, Vector3.ZERO)
func ward(k: String) -> Dictionary:
	for w in world.info.wards: if w.id == k: return w
	return {}
func wdir() -> Vector3: return Vector3(world.info.wdir[0], 0, world.info.wdir[1])
func thing(pos: Vector3, r: float, text: Variant, f: Callable, on := func(): return true, col := Color(0, 0, 0, 0)) -> Dictionary: var t := {"pos": pos, "r": r, "text": text, "call": f, "on": on, "col": col}; things.append(t); return t
func nearest_thing(p: Vector3) -> Dictionary:
	## while one of the great ones is standing, only what belongs to the fight. The baker, the notices and the last question of all can wait
	var b := {}; var bd := 1e9
	for t in things: var d := Vector2(t.pos.x - p.x, t.pos.z - p.z).length(); if d < t.r and d < bd and (boss_live == "" or t.has("first")) and t.on.call(): bd = d; b = t
	return b
func markers() -> Array:
	if deep.on: return deep.markers()
	if village.on >= 0: return village.markers()
	var o := []; for p in quest.spots(): o.append({"pos": p, "col": Color(1, .78, .35), "s": 8.0})
	for k in quest.step().get("camps", []) + quest.step().get("acts", []):  # the last few of them, wherever they have got to
		if not camps.has(k) or not camps[k].out: continue
		var few: Array = camps[k].live.filter(func(u): return is_instance_valid(u) and not u.dead and u.team == Data.HUMAN); if few.size() <= 3: for u in few: o.append({"pos": u.global_position, "col": Color(.95, .36, .26), "s": 5.0})
	for t in things: if t.col.a > 0 and Vector2(t.pos.x - player.global_position.x, t.pos.z - player.global_position.z).length() < 120 and t.on.call(): o.append({"pos": t.pos, "col": t.col, "s": 5.0})
	if quest.step().id != "done" and Game.has("titan_quest") and not Game.has("titan_done"): for q in ["bone0", "bone1", "bone2"]: if not Game.has(q): o.append({"pos": where(q), "col": Color(.75, .5, 1), "s": 6.0})
	o.append_array(town.markers()); o.append_array(life.markers()); o.append_array(legend.markers()); o.append_array(shore.markers()); o.append_array(raid.markers()); o.append_array(notice.markers()); o.append_array(stay.markers()); o.append_array(quiet.markers()); o.append_array(village.markers()); o.append_array(brew.markers()); o.append_array(crypt.markers()); o.append_array(wyrm.markers()); o.append_array(sky.markers()); o.append_array(battle.markers()); o.append_array(streets.markers()); o.append_array(toil.markers()); o.append_array(realm.markers()); o.append_array(hunt.markers()); o.append_array(growth.markers()); o.append_array(lake.markers()); if tallow.gate_p != Vector3.ZERO and Game.level >= Shut.LV and Game.has("w6") and not tallow.done(): o.append({"pos": tallow.gate_p, "col": Color(.7, .85, .3), "s": 7.0})
	return o

# ------------------------------------------------------------------ starting
func title() -> void:
	state = "title"; Sfx.play_music("title", 1.0); menu.title(); director.title_shot()
func begin(fresh: bool) -> void:
	if state == "title": state = "start"; await get_tree().process_frame; await get_tree().process_frame  # the picture behind the title packs up before anybody else comes on
	menu.close(); hud.black.color.a = 1.0; if fresh: Game.reset(); Game.difficulty = menu.diff
	elif not Game.load_game(): Game.reset()
	await start(fresh)
	if fresh: await director.prologue()
	else: hud.fade(0, 1.5); player.control = true; Field.muster(player.global_position); capture(true)
	state = "play"; Game.save_game()
func start(fresh: bool) -> void:
	for n in ["Field0"]: if has_node(n): get_node(n).free()
	var f := Node3D.new(); f.name = "Field0"; f.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(f); Field.setup(f); Field.process_mode = Node.PROCESS_MODE_PAUSABLE; if is_instance_valid(Fx.root): Fx.root.queue_free(); Fx.root = null
	Fx.where().process_mode = Node.PROCESS_MODE_PAUSABLE; if player: player.queue_free()
	Fx.tune(); player = Player.new(); player.process_mode = Node.PROCESS_MODE_PAUSABLE; Game.player = player; add_child(player); var p := where("grave") if fresh or Game.pos == Vector3.ZERO else Game.pos; player.global_position = world.ground(p); player.yaw = PI; player.facing = 0; player.control = false; things.clear(); camps.clear(); life.reset(); necro.reset(); legend.reset(); shore.reset(); raid.reset(); notice.reset(); stay.reset(); quiet.reset(); village.reset(); brew.reset(); Field.form = Game.flags.get("form", "wings"); said.clear(); boss_live = ""; region = -1; keep.clear(); dying = false
	world.blights.clear(); world.bbytes.fill(0); world._upload(); build_state(); atmos.update(player.global_position, 1, true); hud.play.visible = true; Game.changed.emit()

func titan_bones(on: bool) -> void:
	for n in ["titan_ribs", "titan_skull"]:
		for m in world.nodes.get(n, []): m.visible = on
		if not on: world.remove(n)
func build_state() -> void:
	titan_bones(not Game.has("titan_done"))
	## everything that depends on what you have already done
	for n in get_tree().get_nodes_in_group("state"): n.queue_free()
	for w in world.info.wards:
		world.remove(w.id)
		if not Game.has(w.id): world.open.erase(w.id); _ward(w)
	for f in Game.flags.keys(): if (f as String).begins_with("bl_"): var b: Array = Game.flags[f]; world.blight(b[0], b[1], b[2], 1.0, b[2])
	for c in world.info.camps: var men := garrison(c); camps[c.id] = {"info": c, "live": [], "out": false, "left": men if not Game.has("merc_" + c.id) else men.slice(0, int(ceil(men.size() * .5)))}
	world.remove("gate"); if door: door.queue_free(); door = null
	var gt: Transform3D = world.spots["gate_door"][0]; if not Game.has("gate"): door = Mats.prop("gate_door"); door.transform = gt; add_child(door); world.add_box(gt.origin.x, gt.origin.z, 5.0, .8, gt.basis.get_euler().y, 99, "gate")
	thing(where("gate") + wdir() * 3.5, 6.0, "Break the Dawn Gate", func(): director.gate(), func(): return quest.step().id == "gate" and Game.has("camp_gate1") and not Game.has("gate"))
	for c in world.info.chests: if not Game.has(c.id): _chest(c)
	for s in world.info.shrines: var p := world.at(s.x, s.z); thing(p, 3.6, "Desecrate the sun shrine", func(): shrine(s, p), func(): return not Game.has(s.id), Color(1, .85, .5))
	for i in 3: _act("mill%d" % i, 7.0, "Burn the mill", Color(1, .5, .2)); _act("lens%d" % i, 5.0, "Shatter the lens", Color(.6, .8, 1)); _act("bone%d" % i, 6.0, ["Take the Titan's skull", "Take the Titan's spine", "Take the Titan's heart"][i], Color(.75, .5, 1))
	for i in 3: if Game.has("mill%d" % i): fire(where("mill%d" % i), 3.0)
	for i in 6: var p := where("ws%d" % i) + _wsoff(i); thing(p, 4.2, "Commune with the waystone   (travel, rest)", func(): rest(i), func(): return Game.has("ws%d" % i), Color(.4, 1, .75))
	for i in 5: if not Game.has("ks%d" % i): _keepsake(i)
	var al: Transform3D = world.spots["altar"][0]; thing(al.origin, 4.0, "Kneel at the altar   (spend souls)", func(): menu.altar(), func(): return Game.step > 0, Color(.4, 1, .75))
	thing(where("titan") + Vector3(-4, 0, -2), 7.0, "Wake the Titan", func(): director.titan(), func(): return Game.has("bone0") and Game.has("bone1") and Game.has("bone2") and not Game.has("titan_done"), Color(.75, .5, 1))
	thing(where("flame"), 9.0, "Approach the First Light", func(): director.choice(), func(): return quest.step().id == "choice")
	if Game.step > 0 and not "d_tobias" in Game.lts: _tobias()
	life.place_letters(); life.place_ghosts(); life.place_sights(); necro.place(); _barrows(); shore.place(); raid.banners(); notice.place(); stay.place(); nave.place(); stacks.place(); quiet.place(); village.place(); brew.place(); battle.place(); streets.place(); toil.place(); realm.place(); hunt.place(); growth.place(); fair.place(); lake.place(); below.place(); court.place(); gunner.place(); town.place(); trophies.place(); tallow.place(); crypt.place(); wyrm.place(); sky.place(); faces()
const SWELL := [1.0, 1.4, 1.65, 1.85, 2.1, 1.7]
func faces() -> void:
	## somebody has nailed them up, one to a land. Nobody has said why
	for id in Data.FACES:
		if id in Game.bag: continue
		var q: Array = Data.FACES[id]; var o: Vector3 = where(q[0]) + q[1]; var s: Vector2 = world.settle(Vector2(o.x, o.z), .8); var p := world.at(s.x, s.y); var n := Mats.prop("tc_post"); n.add_to_group("state"); add_child(n); n.global_position = p; n.rotation.y = q[2]; var m: Node3D = Puppet.scene("res://assets/weapons/%s.glb" % Data.ITEMS[id].m).instantiate(); n.add_child(m); Mats.dress(m); m.position = Vector3(0, 1.62, .06); m.rotation.x = .06; var l := OmniLight3D.new(); l.light_color = Color(.5, 1, .7); l.light_energy = 1.1; l.omni_range = 5; l.distance_fade_enabled = true; l.distance_fade_begin = 50; n.add_child(l); l.position = Vector3(0, 1.0, .9)
		thing(p, 3.0, "Take the face down", func(): m.queue_free(); l.queue_free(); Game.give(id); Fx.soul(p + Vector3.UP * 1.6, 24); Sfx.ui("raise", -6); director.voice("mk1" if Data.FACES.keys().filter(func(z): return z in Game.bag).size() < 2 else "mk2"); _all_faces(), func(): return not id in Game.bag, Color(.7, .95, .3))
func _all_faces() -> void:
	if "ma7" in Game.bag or not ["ma0", "ma1", "ma2", "ma3", "ma4", "ma5", "ma6", "ma8"].all(func(k): return k in Game.bag): return
	get_tree().create_timer(5.0, false).timeout.connect(func(): Game.give("ma7"); director.voice("mk3"))
func garrison(c: Dictionary) -> Array:
	## later lands defend themselves with more people
	var a := Array((c.units as String).split("")); var n := int(round(a.size() * SWELL[int(c.region)])); var o := []
	for i in n: o.append(a[(i * (1 if i < a.size() else 3)) % a.size()])
	var r := int(c.region); var h := absi((c.id as String).hash())  # the same camp always has the same people in it
	if r >= 1 and n >= 5 and h % 2 == 0 and o[2] != "h": o[2] = "b"
	if r >= 2 and n >= 6 and h % 3 < 2 and o[4] != "h": o[4] = "f"
	if r >= 3 and h % 3 > 0: o[1] = "t"
	if r >= 1 and n >= 5 and h % 3 == 1 and o[3] != "h": o[3] = "s"
	if r >= 4 and n >= 6: o[5] = "r"
	if r == 4: o[0] = "H"; o[n - 1] = ["v", "H", "v"][h % 3]; if n > 7: o[6] = "H" if h % 2 == 0 else "x"
	if r == 0 and n >= 4 and h % 3 == 0: o[n - 1] = "e"
	if r == 1 and h % 2 == 1: o[n - 1] = "y" if n >= 5 else "e"
	if r == 2: o[0] = "B" if h % 3 == 0 else "y"
	if r == 5: o[n - 1] = "x" if h % 2 == 0 else "S"; if n >= 6: o[3] = "S" if h % 2 == 0 else "x"
	if r == 3 and h % 2 == 0: o.append("z")  # and one more, who has not been there long
	if r == 4: o.append("n")
	if r == 5: o.append(["d", "i", "o"][h % 3]); if n >= 6: o.append(["u", "l", "z"][h % 3])
	return o
func _wsoff(i: int) -> Vector3:
	var b := where("ws%d" % i)
	var best := b
	var bd := 99.0
	for t: Transform3D in world.spots["waystone"]: var d := t.origin.distance_to(b); if d < bd: bd = d; best = t.origin
	return best - b
func _tobias() -> void:
	tobias = Puppet.new(); tobias.add_to_group("state"); add_child(tobias); tobias.setup("tobias", "shovel", "lantern"); tobias.param("undeath", 1.0); var p: Vector3 = (world.spots["altar"][0] as Transform3D).origin + Vector3(3.4, 0, -1.6); tobias.global_position = world.ground(p); tobias.rotation.y = PI; tobias.play("dig", .55); thing(p, 3.4, func(): return "Speak to Old Tobias   (%d of 5 keepsakes)" % ks(), func(): director.talk_tobias())
func ks() -> int:
	var n := 0
	for i in 5: n += int(Game.has("ks%d" % i))
	return n
func _act(k: String, r: float, t: String, col: Color) -> void: var p := where(k); p = world.ground(p + (Vector3(0, 0, 1) if not k.begins_with("mill") else Vector3(sin(.6), 0, cos(.6)) * 5.5)); thing(p, r, t, func(): act(k, p), func(): return Game.has("camp_" + k) and not Game.has(k) and (not k.begins_with("lens") or Game.has("w3")), col)
func _ward(w: Dictionary) -> void:
	var p := where(w.id); var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(44, 24); m.mesh = q; var mt := ShaderMaterial.new(); mt.shader = load("res://shaders/ward.gdshader"); mt.set_shader_parameter("noise_t", Mats.tex("noise")); m.material_override = mt; m.add_to_group("state"); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); m.global_position = p + Vector3(0, 9.5, 0); m.rotation.y = w.yaw; wards[w.id] = m; world.add_box(p.x, p.z, 26, 1.1, w.yaw, 99, w.id)
	var l := OmniLight3D.new(); l.light_color = Color(1, .7, .3); l.light_energy = 3; l.omni_range = 26; l.position = Vector3(0, -4, 0); m.add_child(l)
	thing(p, 7.5, func(): return ("Break the Ward of Dawn" if can_break(w) else "Ward of Dawn   -   %s" % ("needs a level %d necromancer  (you are %d)" % [w.level, Game.level] if Game.level < w.level else "held by a living heart: %s" % {"w1": "Captain Hale", "w2": "Saint Elowen", "w3": "Bram Thorne", "w4": "Archmagister Ysolde"}.get(w.id, ""))), func(): break_ward(w), func(): return not Game.has(w.id), Color(1, .8, .4))
func can_break(w: Dictionary) -> bool: var b: String = {"w1": "hale", "w2": "elowen", "w3": "bram", "w4": "ysolde"}.get(w.id, ""); return Game.level >= int(w.level) and (b == "" or Game.has("boss_" + b))
func break_ward(w: Dictionary) -> void:
	if not can_break(w):
		Sfx.ui("deny")
		if not said.has("w3"): said["w3"] = 1; director.voice("w3")
		return
	await director.ward(w)
func _chest(c: Dictionary) -> void:
	var m := Mats.prop("chest"); m.add_to_group("state"); add_child(m); m.global_position = world.at(c.x, c.z); m.rotation.y = c.yaw; var l := OmniLight3D.new(); l.light_color = Color(.5, 1, .75); l.light_energy = .5; l.omni_range = 4; l.position.y = 1.2; m.add_child(l)
	thing(m.global_position, 2.8, "Open the chest", func():
		Game.put(c.id); Sfx.at("chest", m.global_position); Fx.soul(m.global_position + Vector3(0, .6, 0), 24); var i := int((c.id as String).right(1)); var pool: Array = Data.LOOT[int(c.region)].filter(func(x): return not x in Game.bag)
		if i < 3 and not pool.is_empty(): Game.give(pool[0])
		else: var n := 40 + 35 * int(Data.UNITS.size() * 0 + world.info.regions[int(c.region)].lv[0]); Game.souls += n; Game.toast.emit("+%d souls" % n, "soul"); Game.changed.emit()
		Game.gain(20 + 14 * int(world.info.regions[int(c.region)].lv[0])); l.queue_free(), func(): return not Game.has(c.id), Color(.75, .72, .6))
func _keepsake(i: int) -> void:
	var p := world.ground(where(KS[i][0]) + Vector3(5.5, 0, 5.0)); var q := world.settle(Vector2(p.x, p.z), .8); p = world.at(q.x, q.y); var e := Fx.emitter({"n": 14, "loop": true, "col": Color(1, .85, .5, .9), "speed": .6, "size": .12, "grav": .8, "life": 1.5, "r": .3}); e.add_to_group("state"); add_child(e); e.global_position = p + Vector3(0, .5, 0); e.emitting = true
	thing(p, 3.0, "Take %s" % KS[i][1], func(): Game.put("ks%d" % i); e.queue_free(); Sfx.ui("chest", -6); Game.toast.emit("Keepsake: %s   (%d of 5)" % [KS[i][1], ks()], "quest"); Game.gain(60 * (1 + i * 3)); director.voice(KS[i][2]), func(): return not Game.has("ks%d" % i), Color(1, .85, .5))
func shrine(s: Dictionary, p: Vector3) -> void:
	player.act("summon", 1.2); Game.put(s.id); Sfx.at("shrine", p, 3); Fx.sigil(p, 5, .5, 1.2); Fx.holy(p + Vector3(0, 3, 0), 40); Fx.pillar(p, Fx.SOUL, 12, 1.0, 1.2); Fx.shake(.4); taint(p, 30.0, 10.0); var n := 0; for i in 3: n += int(Game.has("shrine%d_%d" % [int(s.region), i]))
	Game.gain(30 + 22 * int(world.info.regions[int(s.region)].lv[0])); Game.souls += 60; if n == 3: Game.points += 1; Game.toast.emit("Every shrine in %s defiled: +1 skill point" % Data.REGIONS[int(s.region)], "soul")
	else: Game.toast.emit("Shrine defiled   (%d of 3 in %s)" % [n, Data.REGIONS[int(s.region)]], "soul")
	Game.changed.emit()
func taint(p: Vector3, r: float, sp := 14.0) -> void: world.blight(p.x, p.z, r, sp); Game.flags["bl_%d_%d" % [int(p.x), int(p.z)]] = [p.x, p.z, r]
func act(k: String, p: Vector3) -> void:
	player.act("summon", 1.0); Game.put(k); Fx.shake(.4)
	if k.begins_with("mill"):
		Sfx.at("fire", p, 4); fire(where(k), 3.0); taint(where(k), 42)
		if not said.has("m1"): said["m1"] = 1; director.voice("m1")
	elif k.begins_with("lens"): Sfx.at("ice", p, 5); Sfx.at("explode", p); Fx.burst(where(k) + Vector3(0, 4.5, 0), {"n": 60, "col": Fx.ARC, "speed": 11.0, "size": .3, "grav": -9.0, "life": 1.2}); Fx.light(p + Vector3(0, 4, 0), Fx.ARC, 12, .9, 24); taint(where(k), 48)
	else: Sfx.at("bone_up", p, 4); Fx.soul(p, 40); Game.toast.emit(["The Titan's skull is yours", "The Titan's spine is yours", "The Titan's heart is yours"][int(k.right(1))], "quest"); Game.put("titan_quest")
	Game.gain(40 + 12 * Game.level); check()
func fire(p: Vector3, r: float) -> void:
	for i in 5: Fx.flame(p + Vector3(sin(i * 1.3) * r, .4 + i * 2.3, cos(i * 1.3) * r), 1.7, self, "state")
	var l := OmniLight3D.new(); l.light_color = Color(1, .5, .2); l.light_energy = 6; l.omni_range = 26; l.add_to_group("state"); add_child(l); l.global_position = p + Vector3(0, 6, 5)

func rest(i: int) -> void:
	player.hp = Game.max_hp(); player.ess = Game.max_ess(); Sfx.ui("heal"); Fx.sigil(player.global_position, 3, .5, .8); var fresh := necro.fill(); Field.muster(player.global_position); if fresh > 0: Game.toast.emit("%d nameless dead fall in behind you" % fresh, "soul")
	Game.save_game(); menu.book("map", true)
func travel(i: int) -> void:
	menu.close(); player.dismount(); wyrm.off(true); borrow.back(true); if dying or player.dead or director.on: return
	if not necro.siege.is_empty(): necro.over("You left them to it.")
	raid.over(raid.burnt() >= Raid.NEED)
	fight_hold = 0.0; player.control = false; await hud.fade(1, .6).finished; var p := where("ws%d" % i); player.global_position = world.ground(p); Field.muster(p); boss_reset(); region = -1; atmos.update(p, 1, true); Sfx.ui("blink"); await get_tree().create_timer(.5).timeout; hud.fade(0, 1.0); player.control = true; capture(true); Game.save_game()
func unstick() -> void:
	## pause menu escape hatch: back to the nearest waystone you know
	menu.close(); if deep.on: deep.leave(); return
	var b := 0; var bd := 1e9
	for i in 6: if Game.has("ws%d" % i): var d := where("ws%d" % i).distance_to(player.global_position); if d < bd: bd = d; b = i
	travel(b)
func capture(on: bool) -> void: if DisplayServer.get_name() != "headless": Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE

var pad := [0.0, 0.0]
func pads(dt: float) -> bool:
	## on a gamepad these two do one thing tapped, and another held
	for i in 2:
		var was: float = pad[i]; if Input.is_joy_button_pressed(0, [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_BACK][i]): pad[i] = was + dt
		else:
			pad[i] = 0.0; if was > 0.0 and was <= .45: menu.book(["map", "skills"][i]); return true
		if was <= .45 and pad[i] > .45 and player.control:
			if i == 0: borrow.press()
			elif wyrm.on: wyrm.down()
			elif wyrm.raised(): player.dismount(); wyrm.call_()
			else: player.ride()
	return false
# ------------------------------------------------------------------ the running world
func _process(dt: float) -> void:
	if player == null or state != "play" or get_tree().paused:
		pad = [9.0, 9.0]  # whatever is being held now was for something else
		if atmos and state == "title": atmos.update(get_viewport().get_camera_3d().global_position, dt)
		return
	var eye := player.global_position if not director.on else director.cam.global_position; atmos.update(eye, dt); wild.update(eye, dt); beacon.visible = not director.on; if director.on: return
	show_beacon()
	if dying or Engine.get_process_frames() <= shut + 1: pass  # the press that closed a page is not also a press that opens one
	elif pads(dt): pass
	elif Input.is_action_just_pressed("book") and pad[1] == 0.0: menu.book("skills")
	elif Input.is_action_just_pressed("map") and pad[0] == 0.0: menu.book("map")
	elif Input.is_action_just_pressed("journal"): menu.book("journal")
	elif Input.is_action_just_pressed("photo"): photo.toggle()
	elif Input.is_action_just_pressed("menu"): menu.pause()
	think -= dt; patrol -= dt; save_t -= dt; lt_check -= dt; fight_hold -= dt
	if Settings.adapt and DisplayServer.get_name() != "headless" and not auto.has("test"):
		slow = slow + dt if Engine.get_frames_per_second() < 40 else maxf(0.0, slow - dt * .5)
		if slow > 7.0: slow = -4.0; adapt()
	if village.on >= 0:
		if save_t <= 0 and not village.busy: save_t = 60; Game.save_game()
		village.update(dt); return
	wyrm.update(dt)
	if think <= 0 and not deep.on: think = .4; encounters(); mood()
	legend.update(dt); necro.update(dt); brew.update(dt)
	if lt_check <= 0:
		lt_check = 4
		for l in Game.lt_on: if Game.time > float(Game.flags.get("lt_" + l, 0)) and Field.allies().filter(func(u): return u.kind == l).is_empty(): Field.conscript({"kind": l, "src": l.trim_prefix("d_"), "name": Data.UNITS[l].n, "epi": "", "lv": 0, "kills": 0, "id": l}, player.global_position + Field.spot(2, player.facing))
	if lt_check == 4: for e in Game.roster: if e.has("down") and Game.time > float(e.down): e.erase("down"); if Field.allies().filter(func(u): return u.entry == e).is_empty(): Field.conscript(e, player.global_position + Field.spot(3, player.facing))
	hall.update(dt)
	if deep.on: deep.update(dt); return
	raid.update(dt); notice.update(dt); stay.update(dt); quiet.update(dt); village.idle(dt); battle.update(dt); streets.update(dt); toil.update(dt); realm.update(dt); hunt.update(dt); growth.update(dt); fair.update(dt); lake.update(dt); gunner.update(dt); town.update(dt); crypt.update(dt); sky.update(dt); shore.update(dt); if not shore.isle(player.global_position): life.update(dt)
	if patrol <= 0 and not deep.on and not wyrm.on: patrol = randf_range(35, 60); roam()
	if save_t <= 0 and fight_hold <= 0: save_t = 60; Game.save_game()

func adapt() -> void:
	var g: int = Settings.grass; if not Settings.lower(): Settings.adapt = false; return
	atmos.quality(); if Settings.grass != g: world._grass()
	if not said.has("fps"): said["fps"] = 1; hud.hint("Detail lowered to keep things smooth. Press Esc and open Settings to choose for yourself.", 9)
func make_beacon() -> void:
	## a tall thread of light over the current objective, so you can always find your way by eye
	beacon = MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = .55; c.bottom_radius = .55; c.height = 90; c.radial_segments = 12; c.rings = 1; c.cap_top = false; c.cap_bottom = false; beacon.mesh = c; var m := ShaderMaterial.new(); m.shader = load("res://shaders/beam.gdshader"); m.set_shader_parameter("noise_t", Mats.tex("noise")); m.set_shader_parameter("col", Color(1, .72, .3)); m.set_shader_parameter("len", 60.0); m.set_shader_parameter("up", 1.0); beacon.material_override = m; beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; beacon.visible = false; add_child(beacon)
func show_beacon() -> void:
	var b := Vector3.INF; var bd := 1e9
	for p in quest.spots(): var d: float = Vector2(p.x - player.global_position.x, p.z - player.global_position.z).length(); if d < bd: bd = d; b = p
	beacon.visible = not deep.on and b != Vector3.INF and bd > 18 and boss_live == "" and battle.st == Battle.NONE and not streets.on and quest.step().id != "done"
	if beacon.visible: beacon.global_position = b + Vector3(0, 44, 0); beacon.scale = Vector3(1, 1, 1) * Vector3(clampf(bd / 90.0, .7, 4.0), 1, clampf(bd / 90.0, .7, 4.0)); beacon.set_instance_shader_parameter("a", clampf((bd - 18) / 30.0, 0, 1) * .5)

func wants_tips(k: String) -> bool:
	## once each, and never while somebody is talking
	if Game.has(k) or director.fast: return false
	Game.put(k); return true
func stand_down() -> void:
	## everybody up here goes back to what they were doing
	for k in camps:
		var c: Dictionary = camps[k]; if not c.out: continue
		c.live = c.live.filter(func(u): return is_instance_valid(u) and not u.dead and u.born == Data.HUMAN); for u in c.live: u.remove()
		c.left = c.live.map(func(u): return Data.LETTER.find_key(u.kind)); c.live = []; c.out = false
		if c.left.is_empty(): Game.put("camp_" + k); cleared(k, c.info)
	for u in legend.out.values() + necro.elites.values(): if is_instance_valid(u) and u is Unit and not u.dead and not u.gone: u.remove()
	stay.cancel()
	for u in notice.here(): u.remove()
	if not notice.party.is_empty(): notice.party.clear(); Game.flags["cw_n"] = maxi(0, notice.met() - 1)
	notice.ringer.clear(); life.stand_down(); legend.out.clear(); necro.elites.clear()
func encounters() -> void:
	var pp := player.global_position
	for k in camps:
		var c: Dictionary = camps[k]; if Game.has("camp_" + k) or k == "gate1" or k == "dh0" and (battle.st > 0 or battle.due()): continue  # these have a hill of their own
		var d := Vector2(c.info.x - pp.x, c.info.z - pp.z).length()
		if not c.out and d < 92:
			if k.begins_with("street") and int(Game.flags.get("field_done", 0)) == 1 and not c.has("hour"): c["hour"] = 1; c.left = c.left.slice(0, -2)  # an hour is an hour
			c.out = true; _deploy(c)
		elif c.out:
			c.live = c.live.filter(func(u): return is_instance_valid(u) and not u.dead and u.born == Data.HUMAN)
			if d > 150:
				for u in c.live: u.remove()
				c.left = c.live.map(func(u): return Data.LETTER.find_key(u.kind)); c.live = []; c.out = false
			elif c.live.is_empty(): Game.put("camp_" + k); cleared(k, c.info)
	for i in 6: if not Game.has("ws%d" % i) and pp.distance_to(where("ws%d" % i)) < 16: Game.put("ws%d" % i); Game.toast.emit("Waystone awakened: %s" % world.info.pois.filter(func(q): return q.id == "ws%d" % i)[0].name, "soul"); Sfx.ui("quest", -4); Fx.pillar(where("ws%d" % i) + _wsoff(i), Fx.SOUL, 14, .8, 1.4)
	var s := quest.step()
	if boss_live != "" and bosses.has(boss_live) and is_instance_valid(bosses[boss_live]) and pp.distance_to(where(boss_live)) > 78 and not dying and not bosses[boss_live].dead: Game.toast.emit("%s returns to their post" % Data.UNITS[boss_live].n, "warn"); boss_reset()
	if s.has("boss") and boss_live == "" and pp.distance_to(where(s.boss)) < 24 and not dying and not wyrm.on: start_boss(s.boss)
	if not wyrm.on: director.arrivals(pp)
	check()
	for w in wards: if is_instance_valid(wards[w]): (wards[w].material_override as ShaderMaterial).set_shader_parameter("near", clampf(1.0 - pp.distance_to(where(w)) / 25.0, 0, 1))
func _deploy(c: Dictionary) -> void:
	var i := 0; var n: int = c.left.size()
	for l in c.left: if Data.LETTER.has(l): var a := i * TAU / n + .5; var p: Vector3 = world.at(c.info.x, c.info.z) + Vector3(sin(a), 0, cos(a)) * c.info.r * randf_range(.35, .9); var q := world.settle(Vector2(p.x, p.z), .6); var u := Field.spawn(Data.LETTER[l], world.at(q.x, q.y), Data.HUMAN, maxi(1, int(c.info.lv) + randi_range(-1, 1)) if int(c.info.lv) > 1 else 1); u.rotation.y = randf() * TAU; c.live.append(u); i += 1
func cleared(k: String, info: Dictionary) -> void:
	growth.over(1); Game.gain(12 * int(info.lv) + 15); if places.has(k) and not k in ["yard", "road0"]: Game.toast.emit("%s has fallen silent" % _pname(k), "quest"); Sfx.ui("bell", -9)
	taint(world.at(info.x, info.z), 20.0 + info.r * 1.4, 9.0); check()
func _pname(k: String) -> String:
	for p in world.info.pois: if p.id == k: return p.name
	return "The road"
func check() -> void:
	if state != "play" or director.on: return
	if quest.complete():
		var s := quest.step(); Game.step += 1; Game.gain(int(s.xp)); if s.xp > 0: Game.toast.emit("Completed:  " + s.t, "quest"); Sfx.ui("quest")
		Game.quest_changed.emit(); if s.id == "yard": _tobias()
		director.finished(s.id); Game.save_game()
func roam() -> void:
	if fight_hold > 0 or boss_live != "" or not life.ev.is_empty() or not necro.siege.is_empty() or Field.foes_of(0).filter(func(u): return not u.def.get("civ", false) and u.global_position.distance_to(player.global_position) < 90).size() > 5: return
	var r := world.region_at(player.global_position.x, player.global_position.z); if r == 0 and Game.step < 2: return
	var lv: Array = world.info.regions[r].lv; var L := clampi(Game.level, int(lv[0]), int(lv[1]) + (3 if Game.has("fallen%d" % r) else 0)); var set: String = ["pqgg", "pggh", "aghh", "mkgg", "HrgvkH", "rgxS"][r]
	for t in 14:
		var a := randf() * TAU
		var p := player.global_position + Vector3(sin(a), 0, cos(a)) * randf_range(48, 62)
		if world.region_at(p.x, p.z) != r or world.grad(p.x, p.z).length() > .4 or p.length() < 190 or p.length() > 545: continue
		for i in randi_range(2, 4): var u := Field.spawn(Data.LETTER[set[randi() % set.length()]], p + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)), Data.HUMAN, L); u.home = player.global_position.lerp(p, .25); u.temp = false
		return

func mood() -> void:
	var p := player.global_position; var away: bool = shore.isle(p); var r := world.region_at(p.x, p.z) if not away else 9; var foes := Field.foes_of(0).filter(func(u): return u.awake and u.global_position.distance_to(p) < 34).size(); if foes > 0: fight_hold = 5.0
	if away: region = 9; Sfx.play_music("lamp" if not shore.done("dark") else "dead", 3.0); for a in ["night", "field", "forest", "wind", "city", "dead"]: Sfx.ambience(a, a == "wind"); return
	if r != region:
		if region != -1 or Game.step > 0: if not said.has("r%d" % r): said["r%d" % r] = 1; hud.banner(Data.REGIONS[r], Data.RSUB[r], Data.RLV[r])
		region = r; if not Game.flags.has("sky%d" % r): Game.flags["sky%d" % r] = Game.time
	var c := world.corrupt(p.x, p.z); var m: String = ["moor", "harrow", "pine", "frost", "dawn", "ash"][r]; if c > .6: m = "dead"
	if shore.here == "fair" and (not Game.has("camp_fair") or shore.done("fair") and fight_hold <= 0): m = "fair"
	if r == 0 and town.tune() != "": m = town.tune()
	if boss_live != "": m = "final" if boss_live == "cassian" else "boss"
	elif wyrm.on: m = "gale" if not sky.bar().is_empty() else ("softly" if sky.busy else "wyrm")
	elif fight_hold > 0 and foes > 1 or fight_hold > 0 and Sfx.cur == "battle": m = "battle"
	Sfx.play_music(m, 1.2 if m in ["battle", "boss", "final"] else 3.5)
	var am: String = ["night", "field", "forest", "wind", "city", "wind"][r] if c < .6 else "dead"
	for a in ["night", "field", "forest", "wind", "city", "dead"]: Sfx.ambience(a, a == am)

# ------------------------------------------------------------------ bosses and death
func start_boss(k: String) -> void:
	fight_from = Game.time; boss_live = k; if not Game.has("met_" + k): await director.boss_intro(k); Game.put("met_" + k)
	var lv: int = {"hale": 5, "elowen": 10, "bram": 15, "ysolde": 20, "cassian": 25, "mother": 26, "nan": 9, "captain": 18}[k]; var u: Boss = Field.spawn(k, where(k), Data.HUMAN, lv); u.active = true; u.awake = true; var worn := mini(int(Game.flags.get("tries_" + k, 0)), 5) if Game.difficulty < 2 else 0; u.mhp *= 1.0 - .09 * worn; u.hp = u.mhp; u.dmg *= 1.0 - .07 * worn; hud.boss = u; hud.boss_n.text = u.def.n; hud.boss_t.text = u.def.t; bosses[k] = u; u.phase_changed.connect(func(n): director.voice("%s_%d" % [k, n]))
	if k == "mother" and int(Game.flags.get("heard", 0)) >= 3 and Game.has("seventh"): u.mhp *= .75; u.hp = u.mhp; Game.toast.emit("She has no name. You have met everyone who looked for it", "soul")
	if k == "mother" and Game.has("isle_kept"): u.mhp *= .85; u.hp = u.mhp; Game.toast.emit("There is a light she cannot see past", "soul")
	if k == "mother": u.puppet.param("undeath", 0.0); u.puppet.param("soul", Color(.72, .45, 1))
	Sfx.play_music("final" if k == "cassian" else "boss", .6)
	if int(Game.flags.get("tries_" + k, 0)) > 0: director.voice(k + "_r")
	if worn > 0: Game.toast.emit("%s has not slept. %s" % [(u.def.n as String), ["", "You have.", "It shows.", "The blade is lower now.", "They are so very tired.", "They are so very tired."][worn]], "soul")
func boss_reset() -> void:
	if boss_live != "" and bosses.has(boss_live) and is_instance_valid(bosses[boss_live]):
		var b: Boss = bosses[boss_live]
		if b.dead: return  # not a fight any more: somebody is waiting to tell the end of it
		b.gone = true; Field.drop(b)
		for a in b.adds: if is_instance_valid(a): a.remove()
		b.queue_free()
	boss_live = ""; hud.boss = null
func on_died(u: Node, _by: Node) -> void:
	if u is Unit: necro.on_died(u); legend.on_died(u); shore.on_died(u); village.on_died(u)
	if deep.on and u is Unit: deep.on_died(u)
	if u is Unit and u.champ != "": life.champion_fell(u.champ)
	if u is Boss and u.kind == boss_live:
		var k: String = u.kind; for a in u.adds: if is_instance_valid(a) and not a.dead: a.flee = 99.0
		player.invuln = 12.0; Engine.time_scale = .3; await get_tree().create_timer(.5, true, false, true).timeout; Engine.time_scale = 1.0; await get_tree().create_timer(1.6, false).timeout
		while dying: await get_tree().process_frame  # you fell together. It still counts, once you are up again
		await director.boss_outro(k, u); boss_live = ""; Game.put("boss_" + k); growth.over(3)
		var land := ["hale", "elowen", "bram", "ysolde", "cassian"].find(k); if land >= 0: fell(land); if Data.BOSSLOOT.has(k): Game.give(Data.BOSSLOOT[k])
		check()
func dawn_again() -> void:
	## the world forgets you. You do not forget how
	menu.close(); player.control = false; await hud.fade(1, 1.6).finished; var keep_ := {}; var was := growth.earned()
	for r in 6: var m := realm.minder(r); if not m.is_empty(): Game.roster.append(m.e)
	for k in Game.flags: if ["wy", "borrow", "bw_", "bk_", "parried", "flown", "dropped", "wf", "nb_", "rite_", "tm_", "tip_", "lore", "ks", "siege_", "jobs_", "jb_", "sg_", "dd_", "rz_", "echo_", "stair_", "ls_", "sails", "raid", "roofs", "grown", "nt_", "fame", "cw_", "spared", "deep", "gr_", "bond_", "ct_", "fg_", "vw_", "night_", "tw_", "vp_", "vl_", "vf_", "vm_", "vb_", "vq_", "vh_", "vg_", "vday_", "vrang_", "vil_", "br_"].any(func(q): return (k as String).begins_with(q)) or k in ["cmd_bonus", "path", "form", "tobias_whole", "steed", "drunk", "settled", "mount", "tl_met", "tl_done", "tl_seen", "hh_met", "wd_met", "wd_told", "gf_met", "kn_met", "ca_met", "ca_told", "st_told", "st_whole", "yr_met", "lt_met", "lit_best", "hd_met", "up_met", "lh_met", "best_heads", "gun_best", "ft_met", "lt_up", "gn_met", "co_met", "ca_said", "races", "stopped", "seized", "near", "answers", "vows"]: keep_[k] = Game.flags[k]
	keep_["ng"] = Game.ng() + 1; Game.flags = keep_; Game.flags["stars_was"] = was - growth.earned(); Game.step = 0; Game.pos = where("grave"); await start(false); Field.muster(player.global_position); state = "play"; player.control = true; capture(true); hud.fade(0, 2.5); hud.banner("The dawn came back", "They have rebuilt everything. They were so proud of it.", "The living are stronger now", 5.0); director.voice("ng_1"); Game.save_game()
func _barrows() -> void:
	## six doors, the stair behind the crypt, the horse, and whoever remembers you
	for i in 6:
		var b: Dictionary = world.info.barrows[i]; var p := world.at(b.x, b.z); var m := Mats.prop("barrow_door"); m.add_to_group("state"); add_child(m); m.global_transform = Transform3D(Basis(Vector3.UP, b.yaw), p); var f := Vector3(sin(b.yaw), 0, cos(b.yaw)); places["barrow%d" % i] = world.ground(p + f * 3.6); var need := int(Data.SIX[i][3])
		world.add_box(p.x - f.x * 2.8, p.z - f.z * 2.8, 4.6, 2.6, b.yaw, p.y + 4.5, "nb"); for s in [-1, 1]: world.add_circle(p.x + cos(b.yaw) * 3.4 * s - f.x * .6, p.z - sin(b.yaw) * 3.4 * s - f.z * .6, 1.9, p.y + 4, "nb")
		thing(where("barrow%d" % i), 4.0, func(): return "The Barrow of %s   (it is empty now)" % Data.SIX[i][0] if Game.has("six%d" % i) else ("Go down into the Barrow of %s   (level %d)" % [Data.SIX[i][0], need] if Game.level >= need else "The Barrow of %s   -   needs a level %d necromancer  (you are %d)" % [Data.SIX[i][0], need, Game.level]), func(): if Game.level >= need and not Game.has("six%d" % i): deep.enter("barrow", i) else: Sfx.ui("deny", -6), func(): return Game.step > 1, Color(.45, .95, .8))
	var c: Vector3 = where("crypt"); var a: Vector3 = (world.spots["altar"][0] as Transform3D).origin; var fr := (where("start") - c).normalized(); var q := c + fr * 5.6
	thing(q, 3.4, func(): return "The Long Stair   (go down)" if int(Game.flags.get("stair_from", 1)) < 6 else "The Long Stair   (go down, from level %d if you like)" % int(Game.flags.get("stair_from", 1)), func(): menu.stair(), func(): return Game.has("boss_hale") and necro.siege.is_empty(), Color(.45, .95, .8))
	thing(q + Vector3(-fr.z, 0, fr.x) * 4.0, 2.6, "Look behind the crypt   (there is a seventh grave)", func(): deep.enter("seventh"), func(): return legend.tally("six") == 6 and not Game.has("seventh"), Color(.75, .5, 1))
	thing(world.ground(a + Vector3(-5.5, 0, 6)), 3.0, "Dig up the cart-horse", func(): _clover(a + Vector3(-5.5, 0, 6)), func(): return Game.has("boss_hale") and not Game.has("steed"), Color(.4, 1, .75))
func _clover(p: Vector3) -> void:
	Game.put("steed"); p = world.ground(p); player.act("raise", .9); Fx.sigil(p, 4, .7, 1.4); Fx.pillar(p, Fx.SOUL, 10, 1.2, 1.4); Fx.rise(p); Sfx.at("raise", p); director.voice("cl1"); Game.give("ch8"); hud.hint("Press H to ride. Attacking, casting or a hard blow puts you back on your own feet. She will not go underground.", 11); await get_tree().create_timer(1.2, false).timeout; player.ride()
func fell(r: int) -> void:
	## a region is lost: night rolls out from its heart
	if Game.has("fallen%d" % r): return
	Game.put("fallen%d" % r); var a := deg_to_rad(world.info.regions[r].ang); taint(world.at(cos(a) * 400, sin(a) * 400), 262, 22); hud.banner("%s has fallen" % Data.REGIONS[r], "The night spreads", "", 3.6)
func lieutenant(k: String) -> void:
	if not k in Game.lts: Game.lts.append(k)
	if Game.lt_on.size() >= Game.lt_max(): Game.lt_on.pop_front()
	if not k in Game.lt_on: Game.lt_on.append(k)
	Game.changed.emit()
func fallen() -> void:
	if boss_live == "": fight_from = Game.time
	dying = true; if boss_live != "" and bosses.has(boss_live) and is_instance_valid(bosses[boss_live]): bosses[boss_live].invuln = 99.0; Game.flags["tries_" + boss_live] = int(Game.flags.get("tries_" + boss_live, 0)) + 1
	await get_tree().create_timer(1.6).timeout; director.voice("dm%d" % (Game.deaths % 3) if boss_live == "" or not Sfx.lines.has(boss_live + "_k") or randf() < .3 else boss_live + "_k"); await hud.fade(1, 1.6).finished; boss_reset(); hall.over(); var how := player.how; player.how = ""; raid.over(false); battle.over(); hunt.over(); if not necro.siege.is_empty(): necro.over("The siege ends where you fell.")
	var spot := player.global_position if not deep.on else deep.door; legend.killed_by(player.killer, spot); player.killer = null
	if deep.on: deep.busy = false; deep.leave(true); player.global_position = spot; region = -1
	var b := "ws0"; var bd := 1e9
	for i in 6: if Game.has("ws%d" % i): var d := where("ws%d" % i).distance_to(player.global_position); if d < bd: bd = d; b = "ws%d" % i
	for k in camps: var c: Dictionary = camps[k]; if c.out: for u in c.live: if is_instance_valid(u) and not u.dead: u.hp = u.mhp; u.awake = false; u.target = null; u.global_position = u.home
	await get_tree().create_timer(1.2).timeout; Game.souls = int(Game.souls * .85); var back := Field.reclaim(minf(fight_from, Game.time - 60.0)); player.revive(where(b)); Field.muster(player.global_position); atmos.update(player.global_position, 1, true); region = -1; Sfx.at("raise", player.global_position); Fx.rise(player.global_position); hud.fade(0, 1.4); dying = false; Game.changed.emit(); if back > 0: Game.toast.emit("%d of your dead claw back up beside you" % back, "soul")
	if Data.HOW.has(how): hud.hint("What killed you: %s.\n%s" % Data.HOW[how], 13)
