extends Node
# test=shots what=prologue|hale|... out=prefix [skip=n] [max=n]   or what=play at=place army=n lv=n foes=letters yaw= pitch= secs= book=page
var main: Node; var n := 0
func grab():
	print("grab at ", Time.get_ticks_msec())
	var o: String = main.auto.get("out", "/tmp/s"); n += 1
	if n <= int(main.auto.get("skip", "0")): return
	if main.auto.has("clean"): for q in ["title_box", "sub_box", "toasts", "tip"]: if main.hud.get(q) is CanvasItem: main.hud.get(q).visible = false
	if main.auto.has("nohud"): main.hud.root.visible = false
	get_viewport().disable_3d = false; main.world._t = 0; main.world._process(.01); var t0 := Time.get_ticks_msec(); print("waiting for draw"); await RenderingServer.frame_post_draw; print("drawn")
	get_viewport().get_texture().get_image().save_png("%s%02d.png" % [o, n]); print("shot ", n, " in ", (Time.get_ticks_msec() - t0) / 1000.0, "s  prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)); get_viewport().disable_3d = true
	if n >= int(main.auto.get("max", "99")): get_tree().quit()
func _ready():
	print("shots ready ", Time.get_ticks_msec()); process_mode = Node.PROCESS_MODE_ALWAYS; main.atmos.env.sky.process_mode = Sky.PROCESS_MODE_QUALITY; get_viewport().disable_3d = true;  var a: Dictionary = main.auto; Settings.quality = int(a.get("q", "1")); Settings.grass = int(a.get("g", "1")); main.atmos.quality(); main.world._grass(); var w: String = a.get("what", "play"); main.director.snap = grab; Game.reset(); Game.level = int(a.get("lv", "12"))
	if w == "title":
		main.title()
		for i in 20: await get_tree().process_frame
		await grab(); get_tree().quit(); return
	for f in (a.get("flags", "") as String).split(",", false): Game.flags[f] = true
	if a.has("text"): Settings.text = int(a.text); UI.retext(get_tree().root)
	Game.step = int(a.get("step", "4")); await main.start(w == "prologue"); main.state = "play"; var p: Player = Game.player; main.hud.black.color.a = 0
	if w == "prologue": await main.director.prologue(); get_tree().quit(); return
	if a.has("at"): p.global_position = main.world.ground(main.where(a.at) + Vector3(float(a.get("dx", "0")), 0, float(a.get("dz", "0")))); main.atmos.update(p.global_position, 1, true)
	if a.has("by"):  # stand among the thickest of these
		var T_: Array = main.world.spots.get(a.by, []); var b_: Transform3D = T_[0]; var bn_ := -1
		for t in T_: var n_ := T_.filter(func(q): return q.origin.distance_squared_to(t.origin) < 120.0).size(); if n_ > bn_: bn_ = n_; b_ = t
		p.global_position = main.world.ground(b_.origin + Vector3(float(a.get("dx", "0")), 0, float(a.get("dz", "6")))); main.atmos.update(p.global_position, 1, true)
	for b in (a.get("blight", "") as String).split(";", false): var q: PackedFloat64Array = b.split_floats(","); main.world.blight(q[0], q[1], q[2], 1, q[2])
	if w in ["hale", "elowen", "bram", "ysolde", "cassian", "mother"]:
		p.global_position = main.world.ground(main.where(w) + (main.wdir() if w == "cassian" else Vector3(0, 0, 1)) * 16); if not a.has("outro"): await main.director.boss_intro(w)
		else:
			var u := Field.spawn(w, main.where(w), 1, 5)
			u.die(p)
			for i in 30: await get_tree().process_frame
			await main.director.boss_outro(w, u)
		get_tree().quit(); return
	if w in ["dunmere", "harrow_scene", "frost_scene", "wall_scene", "gate", "titan", "letter", "choice"]:
		Game.lts = ["d_hale"]
		if w == "gate": Game.put("w4")
		await main.director.call(w); get_tree().quit(); return
	if w == "restless":
		var gi := int(a.get("i", "0")); var gq: Array = Data.RESTLESS[gi]; p.global_position = main.world.ground(main.where(gq[4]) + gq[5] + Vector3(2, 0, 2)); await main.director.restless(gi, main.world.ground(main.where(gq[4]) + gq[5])); get_tree().quit(); return
	if w == "shore":
		## scene=weir|nan|captain|reeve|kings|mercy|last_lamp|sail|nan_end|captain_end
		var sc: String = a.scene; var D: Director = main.director; for k in Shore.WARDS: if k != "": Game.put(k); main.world.remove(k)
		main.life.evt = 1e9; main.patrol = 1e9; Game.level = 26; if sc == "last_lamp" or sc == "sail": Game.give("ch0"); Game.put("sh_harbour")
		var at: Vector3 = {"weir": main.shore.spot("weir", 0, 0), "nan": main.shore.spot("fair", 0, -9), "nan_end": main.where("nan") + Vector3(3, 0, 3), "captain": main.shore.spot("harbour", -9, -8), "captain_end": main.shore.spot("harbour", -9, -8), "reeve": main.shore.spot("sawyer", -9, -9), "kings": main.shore.spot("kings", 0, -5), "mercy": main.shore.spot("engine", 5, 6), "last_lamp": main.shore.spot("isle", 0, 12), "sail": main.shore.quay(3)}[sc]; p.global_position = main.world.ground(at)
		if sc.ends_with("_end"):
			var k := sc.trim_suffix("_end"); var u := Field.spawn(k, main.where(k), 1, 5); u.die(p); for i in 30: await get_tree().process_frame
			await D.boss_outro(k, u)
		elif sc in ["nan", "captain"]: await D.boss_intro(sc)
		elif sc == "mercy": await D.mercy(a.get("k", "bone0"))
		elif sc == "sail": main.shore.place_ship(); await D.sail(3, int(a.get("to", "0")))
		else: await D.call(sc)
		get_tree().quit(); return
	if w == "raid":
		## i=town lit=n back=paces
		var ri := int(a.get("i", "1")); Game.level = int(a.get("lv", "14")); Game.put("fallen%d" % ri); for k in Shore.WARDS: if k != "": Game.put(k); main.world.remove(k)
		for k in ["a_dun", "a_har", "a_pine", "a_frost", "a_dawn", "a_titan", "gate"]: Game.put(k)
		main.world.remove("gate"); main.taint(main.where(Data.RAIDS[ri][0]), 60, 1000); for k in ["skeleton", "revenant", "palerider", "skeleton", "zombie", "wraith", "dirge"]: Game.roster.append({"kind": k, "src": "guard", "name": "N", "epi": "", "lv": 0, "kills": 9, "id": 900 + Game.roster.size()})
		p.invuln = 1e9; main.director.fast = true; await main.raid.begin(ri); main.director.fast = false; var c3: Vector3 = main.raid.on.at; var dv := (p.global_position - c3).normalized(); p.global_position = main.world.ground(c3 + dv * float(a.get("back", "30"))); Field.muster(p.global_position); for q in int(a.get("lit", "3")): main.raid.light(main.raid.homes[q])
		for q in int(a.get("secs", "2")) * 20: await get_tree().process_frame
		p.yaw = atan2(dv.x, dv.z) + float(a.get("turn", "0")); p.pitch = float(a.get("tilt", "-.02")); get_viewport().disable_3d = not a.has("warm"); for q in int(a.get("warm", "4")): await get_tree().process_frame
		await grab(); get_tree().quit(); return
	if w == "notice":
		## n=board : the board by the road, then the notice itself.  n=c0..c2 : the company on the road
		main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; for k in main.camps: Game.put("camp_" + k)
		Game.kills = int(a.get("kills", "300")); var n: String = a.get("n", "0")
		if n.begins_with("c"): await main.director.company(int(n.right(1)), p.global_position); get_tree().quit(); return
		var b: Dictionary = main.notice.boards[int(n)]; var z: Vector3 = (b.pic as Node3D).global_transform.basis.z.normalized(); p.global_position = main.world.ground(b.at + z * 3.4 + Vector3(z.z, 0, -z.x) * .9); p.yaw = atan2(z.x, z.z); for i in 40: await get_tree().process_frame
		await grab(); main.notice.read(b); for i in 5: await get_tree().process_frame
		await grab(); get_tree().quit(); return
	if w == "stay":
		## i=who end=0|1 mid=1 : the asking, the errand under way, and the end of it
		var Y: Stay = main.stay; var i := int(a.i); main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9; for k in main.camps: Game.put("camp_" + k)
		for k in ["w1", "w2", "w3", "w4", "w6", "gate"]: Game.put(k)
		Game.step = 18; Game.level = 24; for k in 5: Game.roster.append({"kind": ["skeleton", "zombie", "revenant"][k % 3], "src": "guard", "name": ["Edric Marsh", "Hob Carter", "Agnes Reed", "Will Tanner", "Joan Pike"][k], "epi": "whistled", "lv": 0, "kills": k, "id": 900 + k})
		p.global_position = main.world.ground(Y.home(i) + Vector3(2.4, 0, 3.0)); for k in 30: await get_tree().process_frame
		if i != 1 or not a.has("mid"): await Y.begin(i)
		else: Y.on = 1; Y._hide(); await get_tree().create_timer(2.0).timeout
		if a.has("mid"):
			if i == 1:
				var P: Array = Y.d.paths[1]; for k in 150: await get_tree().process_frame
				p.global_position = main.world.ground(P[8]); p.yaw = atan2(P[8].x - P[30].x, P[8].z - P[30].z)
			elif i == 2: var q: Vector3 = Y.d.P[1]; var v: Vector3 = Y.d.P[2] - q; p.global_position = main.world.ground(q); p.yaw = atan2(-v.x, -v.z)
			elif i == 4: p.global_position = main.world.ground(main.places["ned"] + Vector3(4, 0, 6)); p.yaw = .5; Y.t = 20.0
			for k in 60: await get_tree().process_frame
			await grab()
		elif Y.on == i: Y.on = -1; var L: Array = [["st0h", "st0i", "st0j"], ["st1g", "st1h"], ["st2e", "st2f"], [], ["st4e", "st4f", "st4g", "st4h"], []][i]; await Y._finish(i, Y.folk[i].a, L)
		get_tree().quit(); return
	if w == "tread":
		## at=place dx= dz= yaw= path=bone|grave|soul blight=1 : a horde has just come through
		if a.has("path"): Game.flags["path"] = a.path; Fx.tune(); p.dress()
		main.life.evt = 1e9; main.patrol = 1e9; for k in main.camps: Game.put("camp_" + k)
		if a.has("taint"): main.taint(p.global_position, 60, 1000)
		p.yaw = float(a.get("yaw", "0")); var fw := Vector3(-sin(p.yaw), 0, -cos(p.yaw)); var rt := Vector3(-fw.z, 0, fw.x); for k in ["skeleton", "revenant", "zombie", "skeleton", "palerider", "wraith"]: Game.roster.append({"kind": k, "src": "guard", "name": "N", "epi": "", "lv": 0, "kills": 9, "id": 900 + Game.roster.size()})
		Field.muster(p.global_position); for i in 40: await get_tree().process_frame
		var T: Tracks = main.world.find_children("*", "Tracks", false, false)[0]
		for k in 9: for s in 90: var q := p.global_position + rt * ((k - 4) * 1.15 + sin(s * .13 + k * 2.0) * .5) + fw * (s * .35 - 4.0); T.press(q, .42, 120)
		for i in 6: await get_tree().process_frame
		await grab(); get_tree().quit(); return
	if w == "door":
		p.invuln = 1e9; main.life.evt = 1e9; main.patrol = 1e9; Game.level = 20; var i := int(a.get("i", "0")); var b: Dictionary = main.world.info.barrows[i]; var f := Vector3(sin(b.yaw), 0, cos(b.yaw)); p.global_position = main.world.ground(Vector3(b.x, 0, b.z) + f * 9 + Vector3(f.z, 0, -f.x) * 2); p.yaw = b.yaw + .2; p.pitch = -.06; main.hud.play.visible = false; main.atmos.update(p.global_position, 1, true)
		if a.has("horse"): Game.put("steed"); p.ride()
		for q in 24: await get_tree().process_frame
		await grab(); get_tree().quit(); return
	if w == "book":
		Game.level = 20; Game.souls = 900; Game.points = 6; for k in ["miasma", "swarm", "fever", "carrier"]: Game.skills[k] = 2
		Game.practice = {"miasma": 60}; Game.forms = {"miasma": 1}; Game.put("boss_hale"); Game.put("nb_hall"); Game.put("stair_from", 11); Game.put("stair_best", 12); Game.put("six0", 2); Game.put("six1", 1); for k in ["skeleton", "zombie", "wraith", "gravewarden", "dirge"]: Game.put("rz_" + k, 12)
		Game.raised = 120; for d in ["r1", "r2"]: Game.put("dd_" + d)
		for q in ["st6", "sh6", "ch3", "re5"] + (["ma0", "st18", "sh15", "ch34", "ma1", "ma2", "ma5", "ma7"] if a.has("new") else []): Game.give(q); Game.equip(q)
		if a.has("full"):  # as it is near the end
			for i in 6: Game.put("ws%d" % i)
			Game.step = 18; for k in ["w1", "w2", "w3", "w4", "w6", "gate", "tobias_whole", "wy_met", "br_met", "tc_saw", "boss_elowen", "boss_bram"]: Game.put(k)
			for i in Data.LORE.size(): Game.put("lore%d" % i)
			for i in 6: Game.put("wy_b%d" % i); Game.put("rest%d" % i, 1 + i % 2)
			for k in Data.CHAMPIONS.keys().slice(0, 5): Game.put(k)
			for i in 14: Game.roster.append({"kind": ["skeleton", "zombie", "wraith", "revenant", "gravewarden"][i % 5], "src": ["guard", "peasant", "priest", "knight"][i % 4], "name": ["Edric Marsh", "Hob Carter", "Agnes Reed", "Will Tanner", "Joan Pike", "Osric of the Long Ditch"][i % 6], "epi": "whistled while he worked, and will not say why", "lv": 0, "kills": i * 13, "id": 900 + i})
			Game.lts = ["d_hale", "d_elowen", "d_bram"]; Game.lt_on = ["d_hale"]
		if a.has("all"): for q in Data.ITEMS.keys(): Game.give(q)
		if a.has("sel"): main.menu.sel = a.sel
		if a.page == "gift": main.director.fast = false; main.hud.black.color.a = 1.0; main.menu.gift(["heart", "crowd", "twice"])
		elif a.page == "stair": main.menu.stair()
		else: main.menu.book(a.page)
		if a.has("point"):  # at a mark on the map
			await get_tree().process_frame; var ch: Chart = main.menu.body.find_children("*", "Control", true, false).filter(func(c): return c is Chart)[0]; for i in ch.marks.size(): if ch.marks[i].k == a.point: ch._say(i)
		for q in 12: await get_tree().process_frame
		await grab(); get_tree().quit(); return
	if w == "sleeper":
		Game.level = 20; Game.put("boss_hale"); main.hud.black.color.a = 0; main.director.fast = true; var D: Deep = main.deep; D.enter("seventh" if a.get("i", "") == "7" else "barrow", int(a.get("i", "0")) % 7); while D.busy: await get_tree().process_frame
		if D.kind == "barrow": await D.floor_(3)
		await get_tree().create_timer(.6).timeout; main.director.fast = false; if a.get("i", "") == "7": await main.director.seventh(D.rooms[1].mid)
		else: await main.director.sleeper(int(a.get("i", "0")), D.rooms[1].mid + Vector3(0, 0, -1))
		get_tree().quit(); return
	if w == "deep":
		# under the ground: kind=barrow|stair|echo|seventh i=n floor=n room=n army=n secs=n   or horse=1
		p.invuln = 1e9; main.life.evt = 1e9; main.patrol = 1e9; Game.level = int(a.get("lv", "20")); Game.put("boss_hale"); main.hud.black.color.a = 0; main.director.fast = true
		for i in int(a.get("army", "8")): Game.roster.append({"kind": ["skeleton", "gravewarden", "wraith", "bulwark", "revenant"][i % 5], "src": "guard", "name": "N", "epi": "", "lv": 0, "kills": 9, "id": 900 + i})
		if a.has("horse"):
			Game.put("steed"); Field.muster(p.global_position); p.ride(); p.bot = {"dir": Vector2(.15, -1), "sprint": true}; p.yaw = float(a.get("yaw", "0")); p.pitch = -.1; for i in int(a.get("secs", "3")) * 20: await get_tree().process_frame
			p.yaw += float(a.get("turn", "1.2")); p.dist = 4.2; p.bot = {"dir": Vector2(.15, -1).rotated(float(a.get("turn", "1.2"))), "sprint": true}; for i in 6: await get_tree().process_frame
			main.hud.play.visible = not a.has("nohud"); await grab(); get_tree().quit(); return
		var D: Deep = main.deep; D.enter(a.get("kind", "barrow"), int(a.get("i", "0")), int(a.get("floor", "1"))); while D.busy: await get_tree().process_frame
		if a.has("floor") and a.get("kind", "barrow") == "barrow" and int(a.floor) > 1: await D.floor_(int(a.floor))
		var r := int(a.get("room", "-1")); if r >= 0: r = mini(r, D.rooms.size() - 1); var m: Dictionary = D.rooms[r]; p.global_position = main.world.ground(m.mid + Vector3(float(a.get("dx", "0")), 0, float(a.get("dz", "5")))); Field.muster(p.global_position)
		main.hud.play.visible = not a.has("nohud"); p.yaw = float(a.get("yaw", "0")); p.pitch = float(a.get("pitch", "-.12")); for i in int(a.get("secs", "2")) * 20: await get_tree().process_frame
		print("room ", r, " of ", D.rooms.size(), " goal ", D.goal); await grab(); get_tree().quit(); return
	if w == "spell":
		# somebody casting one of the fourth school at a crowd: s=miasma f=1 t=1.5 mask=ma0 lv=20
		p.invuln = 1e9; main.life.evt = 1e9; main.patrol = 1e9; Game.level = int(a.get("lv", "20")); Game.step = 9; for k in ["w1", "w2", "w3", "w4", "w6"]: Game.put(k)
		var c: Vector3 = main.world.ground(main.where(str(a.get("place", "dunmere"))) + Vector3(float(a.get("dx", 0)), 0, float(a.get("dz", 0)))); p.global_position = c; p.yaw = float(a.get("yaw", 0)); p.pitch = float(a.get("pitch", "-.16")); p.dist = float(a.get("dist", "6")); p.facing = p.yaw + PI; main.atmos.update(c, 1, true); main.hud.root.visible = false
		if a.has("path"): Game.put("path", a.path); Fx.tune()
		if a.has("mask"): Game.bag.append(a.mask); Game.equip(a.mask)
		p.dress(); var fw := Vector3(-sin(p.yaw), 0, -cos(p.yaw)); var sd := Vector3(fw.z, 0, -fw.x)
		for u in Field.units.duplicate(): if u.global_position.distance_to(c) < 90: u.remove()
		if a.has("face"): p.puppet.rotation.y = p.yaw + float(a.face); p.set_process(false); var cm := Camera3D.new(); add_child(cm); cm.fov = 32; var h := p.puppet.bone_pos("Head"); cm.look_at_from_position(h + Vector3(sin(p.yaw), .05, cos(p.yaw)) * 2.0, h + Vector3(0, .02, 0)); cm.current = true; for i in 20: await get_tree().process_frame
		if a.has("face"): await grab(); get_tree().quit(); return
		for i in int(a.get("n", "9")): var u := Field.spawn(["guard", "knight", "peasant", "archer", "priest"][i % 5], main.world.ground(c + fw * (7.0 + (i / 3) * 2.6) + sd * ((i % 3) - 1) * 2.4), Data.HUMAN, 20); u.awake = true; u.dmg = .01; u.def.spd = 0.0; u.mhp *= 6.0; u.hp = u.mhp; if i % 4 == 3: u.die(null)
		await get_tree().process_frame; var s: String = a.s; Game.skills[s] = 3; Game.level = 20; p.ess = 999; if a.has("f"): Game.practice[s] = 999; Game.forms[s] = int(a.f)
		if s == "lancet": for u in Field.units: if u.team == Data.HUMAN: u.ail(5)
		print("cast ", p.cast(s)); for i in int(float(a.get("t", "1.5")) * 20): await get_tree().process_frame
		if a.has("near"):
			for q in Field.root.get_children():
				if q is Plague.Rats or q is Plague.Crows or q is Plague.Hearse or q is Miasma: p.set_process(false); var cm := Camera3D.new(); add_child(cm); cm.fov = 55; var k := float(a.near); cm.look_at_from_position(q.global_position + Vector3(.8, .55, .9) * k, q.global_position + Vector3(0, k * .22, 0)); cm.current = true; print("at ", q.global_position - c)
		Field.paused = true; for g: GPUParticles3D in Field.root.find_children("*", "GPUParticles3D", true, false): if g.emitting and not g.one_shot: g.preprocess = g.lifetime * .9; g.restart()
		await grab(); get_tree().quit(); return
	if w == "still":
		# the still-room: eye=x,y,z:tx,ty,tz;... from the pot along the way it faces, pot=herb,herb*,... stir=secs form=0..2 done=1, wild=herb:i, use=key at=place foes=n
		p.invuln = 1e9; Game.level = 22; Game.step = 12; Game.put("br_met"); var B: Brew = main.brew; main.hud.root.visible = a.has("hud") or a.has("pot")
		for k in Herbal.HERBS.keys().slice(0, int(a.get("herbs", "18"))): B.found().append(k); B.herbs()[k] = 3 + absi(k.hash()) % 9
		for k in (a.get("known", "") as String).split(",", false): B.known()[k] = {"ing": [["heather", 0], ["tallow", 1]], "q": 1 + absi(k.hash()) % 3}
		for i in 6: if a.has("beds"): B._d("br_beds")[str(i)] = {"k": Herbal.HERBS.keys()[(i * 5 + 1) % 18], "t": Game.time - 60.0 * (i + 1)}
		var B_ := Basis(Vector3.UP, B.yaw); var o_: Vector3 = main.places.still
		if a.has("wild"): var q_: PackedStringArray = (a.wild as String).split(":"); o_ = B.lots(q_[0])[int(q_[1])]; B_ = Basis.IDENTITY
		if a.has("on"): o_ = main.world.ground(main.where(a.on) + Vector3(float(a.get("dx", "0")), 0, float(a.get("dz", "0")))); B_ = Basis.IDENTITY
		p.global_position = main.world.ground(o_ + B_ * Vector3(float(a.get("px", "0")), 0, float(a.get("pz", "2.4")))); p.yaw = B.yaw if not (a.has("wild") or a.has("on")) else deg_to_rad(float(a.get("yaw", "0"))); p.facing = p.yaw + PI; main.atmos.update(p.global_position, 1, true)
		for i in int(a.get("foes", "0")): var u := Field.spawn(["guard", "archer", "halberdier", "peasant"][i % 4], main.world.ground(o_ + Vector3(sin(i * 2.4), 0, cos(i * 2.4)) * (1.0 + i * .5)), 1, 10); u.awake = false
		for i in int(a.get("army", "0")): Game.roster.append({"kind": ["skeleton", "zombie", "wraith"][i % 3], "src": "guard", "name": "N%d" % i, "epi": "", "lv": 0, "kills": 0, "id": Game.next_id}); Game.next_id += 1
		if a.has("army"): Field.muster(p.global_position)
		main.hud.black.color.a = 0.0
		if a.has("pot"):
			main.menu.form = int(a.get("form", "0")); main.menu.brewing(); var P: Pot = main.menu.pot; if a.has("all"): P.look(Vector2.ZERO, 1.1)
			for k in (a.pot as String).split(",", false): P.ground = k.ends_with("*"); B.drop(P, k.trim_suffix("*")); if not a.has("keep"): P.stir(9.0)
			if a.has("done"): main.menu.take_off()
			else: main.menu._brew()
		if a.has("belt"):
			for k in (a.belt as String).split(",", false): B.belt()[k] = 2 + absi(k.hash()) % 5
			main.menu.book("relics")
		if a.has("sow"): main.menu.sow(0)
		for i in int(a.get("secs", "3")) * 20: await get_tree().process_frame
		if a.has("use"): B.belt()[a.use] = 3; Game.flags["br_sel"] = a.use; p.aim_point = o_; for u in Field.units: if u.team == 1: u.hp = 9999.0
		if a.has("use"): if B.parts(a.use)[1] == 1: B.burst(B.parts(a.use)[0], 3, o_)
		if a.has("use"): if B.parts(a.use)[1] != 1: B.use()
		for i in int(float(a.get("wait", "0")) * 20): await get_tree().process_frame
		for g: GPUParticles3D in get_tree().root.find_children("*", "GPUParticles3D", true, false): if g.emitting and not g.one_shot: g.preprocess = g.lifetime * .9; g.restart()
		if not a.has("eye"): await grab(); get_tree().quit(); return
		var cam := Camera3D.new(); add_child(cam); cam.fov = float(a.get("fov", "55")); p.visible = a.has("me")
		for e in (a.eye as String).split(";", false):
			var q := e.split(":"); var f_ := q[0].split_floats(","); var t_ := q[1].split_floats(","); cam.global_position = o_ + B_ * Vector3(f_[0], f_[1], f_[2]); cam.look_at(o_ + B_ * Vector3(t_[0], t_[1], t_[2])); cam.current = true
			for i in 6: await get_tree().process_frame
			await grab()
		get_tree().quit(); return
	if w == "village":
		# somebody lives there: v=0..3, slot=0..3, gone=how many are missing, eye=x,y,z:tx,ty,tz;… from the middle of it, open=1 (without the hood), me=1, hud=1, talk=id
		p.invuln = 1e9; Game.level = int(a.get("lv", "20")); Game.step = 12; for k in ["w1", "w2", "w3", "w4", "w6", "vil_met", "vil_home", "vil_dread"]: Game.put(k)
		var V: Village = main.village; var v := int(a.get("v", "0")); Game.put("fallen%d" % V.P(v).land); Game.flags["vl_%d" % v] = 1; Game.flags["vs_%d" % v] = int(a.get("slot", "0")); var L := V.ids(v); for i in int(a.get("gone", "0")): Game.flags["vp_" + L[i]] = 2
		for c in main.camps: if main.where(c).distance_to(V.mid(v)) < 90.0: Game.put("camp_" + c)
		for k in (a.get("promise", "") as String).split(",", false): Game.flags["vp_" + k] = 1
		main.hud.root.visible = a.has("hud"); main.director.fast = true
		if a.has("open"): var g := V.gate(v); p.global_position = g; V.set_.erase(v); V._dress(v); V._nearby()
		else: await V.begin(v)
		main.hud.black.color.a = 0.0; V.t = float(a.get("t", "4"))
		if a.has("at"): var e: PackedFloat64Array = (a.at as String).split_floats(","); p.global_position = V.at(v, e[0], e[1]); p.yaw = deg_to_rad(e[2]); p.facing = p.yaw + PI; main.atmos.update(p.global_position, 1, true)
		if a.has("dance"): V.dance(a.dance)
		if a.has("bones"): main.menu.bones(a.bones)
		for i in int(a.get("secs", "2")) * 20: await get_tree().process_frame
		if a.has("people"):
			for k in L.slice(0, 6): Game.put("vm_" + k); Game.flags["vf_" + k] = 7 if k in L.slice(0, 3) else 3
			main.menu.book("people")
		if a.has("tell"): main.director.fast = false; V._tell(a.tell); for i in 40: await get_tree().process_frame
		if a.has("rise"): var S_ := await V._face(V.folk[a.rise]); main.director.fast = false; main.director.skipping = false; V._rise(S_, V.folk[a.rise], "v%sd" % a.rise); for i in int(a.get("wait", "3")) * 20: await get_tree().process_frame
		if a.has("home"): main.director.fast = false; main.director.skipping = false; Game.flags.erase("vil_home"); main.director.homecoming(v); for i in int(a.get("wait", "3")) * 20: await get_tree().process_frame
		if a.has("talk"): main.director.fast = false; V.busy = false; V.talk(a.talk); for i in int(a.get("wait", "3")) * 20: await get_tree().process_frame
		if not a.has("eye"): await grab(); get_tree().quit(); return
		var cam := Camera3D.new(); add_child(cam); cam.fov = float(a.get("fov", "62")); cam.far = 1500; p.visible = a.has("me")
		for q in (a.eye as String).split(";"):
			var e: PackedFloat64Array = q.split(":")[0].split_floats(","); var t: PackedFloat64Array = q.split(":")[1].split_floats(","); cam.current = true; cam.look_at_from_position(V.at(v, e[0], e[2]) + Vector3.UP * e[1], V.at(v, t[0], t[2]) + Vector3.UP * t[1]); for i in 14: await get_tree().process_frame
			await grab()
		get_tree().quit(); return
	if w == "crypt":  # i=0..5 at=x:z yaw= [secs=] [act=attack|alt] [bare=1] : what whoever is down there sees
		var i := int(a.get("i", "0")); Game.level = int(a.get("lv", "22")); await main.deep.enter("wyrm", i); var K: Crypt = main.crypt; if a.has("bare"): for f in K.foes: if is_instance_valid(f): f.remove()
		if a.has("tile"): var q: PackedFloat64Array = a.tile.split_floats(":"); K.u.global_position = K.C(q[0], q[1])
		main.hud.black.color.a = 0; p.yaw = deg_to_rad(float(a.get("yaw", "0"))); p.pitch = deg_to_rad(float(a.get("pitch", "-10"))); K.u.rotation.y = p.yaw + PI
		for k in int(float(a.get("secs", ".6")) * 20):
			if a.has("act") and k % 14 > 5: p.bot[a.act] = true
			else: p.bot.erase(a.get("act", ""))
			await get_tree().process_frame
		main.hud.black.color.a = 0; await grab(); get_tree().quit(); return
	if w == "borrow":  # kind= : over the shoulder of one of your own
		var k0: String = a.get("kind", "zombie"); var u0 := Field.conscript({"kind": k0, "src": a.get("src", "guard"), "name": a.get("nm", "Edda Marsh"), "epi": "", "lv": 2, "kills": 6, "id": 900}, main.world.ground(p.global_position + Vector3(0, 0, -3))); for k in 8: await get_tree().process_frame
		Game.put("borrow"); Game.put("bw_tip"); p.yaw = deg_to_rad(float(a.get("yaw", "0"))); p.pitch = deg_to_rad(float(a.get("pitch", "-8"))); for c in (a.get("foes", "") as String).length(): Field.spawn(Data.LETTER[a.foes[c]], main.world.ground(p.global_position + Basis(Vector3.UP, p.yaw) * Vector3(c * 1.7 - 2, 0, -9 - c % 2 * 2)), Data.HUMAN, 8)
		if not a.has("seek"): main.borrow.take(u0, false)
		for k in int(float(a.get("secs", ".8")) * 20):
			if a.has("act") and k % 14 > 5: p.bot[a.act] = true
			else: p.bot.erase(a.get("act", ""))
			await get_tree().process_frame
		await grab(); get_tree().quit(); return
	if w == "wyrm":  # wake=1 [n pieces] | up=x:y:z yaw= pitch= [burn=1] [gale=1] [kept=1]
		for i in int(a.get("bones", "6")): Game.put("wy_b%d" % i)
		var W: Wyrm = main.wyrm; if a.has("wake"): main.build_state(); p.global_position = main.world.ground(W.bed_at() + Vector3(0, 0, 12)); main.atmos.update(p.global_position, 1, true); await W.wake(); get_tree().quit(); return
		if not a.has("laid"): Game.put("wyrm", 2 if a.has("kept") else 1)
		for q in ["wf1", "wf2", "ws1", "ws2"]: Game.put(q)
		if a.has("gale"): for i in 5: Game.put("sb%d" % i)
		main.build_state()
		if a.has("laid"):
			p.global_position = main.world.ground(W.bed_at() + Basis(Vector3.UP, W.BED_YAW) * Vector3(float(a.get("dx", "4")), 0, float(a.get("dz", "13")))); p.yaw = W.BED_YAW + deg_to_rad(float(a.get("yaw", "0"))); main.atmos.update(p.global_position, 1, true); p.pitch = deg_to_rad(float(a.get("pitch", "-14"))); p.dist = 6.5; for k in 14: await get_tree().process_frame
			await grab(); get_tree().quit(); return
		p.global_position = main.world.ground(W.bed_at()); W._aboard(W.pos, 20.0); var q: PackedFloat64Array = str(a.get("up", "0:30:300")).split_floats(":"); W.pos = Vector3(q[0], main.world.h(q[0], q[2]) + q[1], q[2]); if a.has("post"): W.pos = main.sky.posts[int(a.post)].p + Vector3(q[0], q[1], q[2])
		if a.has("bag"): W.pos = main.sky.bags[int(a.bag)].o + Vector3(q[0], q[1], q[2])
		if a.has("gale"): W.pos = main.sky.gale.m.global_position + Vector3(q[0], q[1], q[2])
		W.yaw = deg_to_rad(float(a.get("yaw", "0"))); p.yaw = W.yaw + PI; p.pitch = deg_to_rad(float(a.get("pitch", "-6"))); main.atmos.update(W.pos, 1, true); p.control = true
		for k in int(float(a.get("secs", "1.2")) * 20):
			p.bot["dir"] = Vector2(float(a.get("sx", "0")), float(a.get("sy", "-1"))); if a.has("burn"): p.bot["attack"] = true
			if a.has("aim"): var t: Vector3 = main.sky.posts[int(a.post)].p if a.has("post") else (main.sky.bags[int(a.bag)].m.global_position + Vector3(0, 8, 0) if a.has("bag") else main.sky.gale.m.global_position + Vector3(0, 9, 0)); var o := p.cam.global_position; p.yaw = atan2(-(t.x - o.x), -(t.z - o.z)); p.pitch = atan2(t.y - o.y, Vector2(t.x - o.x, t.z - o.z).length())
			get_viewport().disable_3d = k < int(float(a.get("secs", "1.2")) * 20) - int(a.get("live", "0")); await get_tree().process_frame
		await grab(); get_tree().quit(); return
	if w == "tallow":
		# Tallowcross: q=1..5, eye=x,y,z:tx,ty,tz;… in paces from the middle of it, bare=1 (nobody about), done=1|2, out=1 (the gate, from the Ashfields), at=how far the cart has got
		p.invuln = 1e9; main.life.evt = 1e9; main.patrol = 1e9; Game.level = int(a.get("lv", "18")); Game.step = 9; for k in ["w1", "w2", "w3", "w4", "w6"]: Game.put(k)
		for i in 5: Game.put("tc_in%d" % (i + 1))
		Game.put("met_sorrel"); if a.has("done"): Game.put("tc_done", int(a.done)); Game.put("tc_round")
		if a.has("mask"): Game.bag.append(a.mask); Game.equip(a.mask)
		for i in int(a.get("army", "4")): Game.roster.append({"kind": ["skeleton", "leech", "zombie", "sawbones", "catcher"][i % 5], "src": "guard", "name": "N", "epi": "", "lv": 0, "kills": 0, "id": 900 + i})
		main.hud.root.visible = a.has("hud"); var T: Shut = main.tallow; var org := Vector3(Deep.X0, Deep.Y, 0)
		if a.has("gate"): org = T.gate_p; p.global_position = main.world.ground(T.gate_p + T.way_ * 12.0); p.yaw = atan2(T.way_.x, T.way_.z); p.facing = p.yaw + PI; main.atmos.update(p.global_position, 1, true)
		else:
			await main.deep.enter("shut", 0, int(a.get("part", "2"))); main.hud.black.color.a = 0.0
			if a.has("at"): T.s_ = float(a.at); T.handles(); T.take_on(int(a.get("load", "6")))
			if a.has("bare"): for u in Field.units.duplicate(): if u.team == Data.HUMAN: u.remove()
			if T.boss and a.has("smoke"): T.boss.active = true; T.act_(1)
		for i in int(a.get("secs", "2")) * 20: await get_tree().process_frame
		if not a.has("eye"): await grab(); get_tree().quit(); return
		var cam := Camera3D.new(); add_child(cam); cam.fov = float(a.get("fov", "62")); cam.far = 1500; p.visible = a.has("me"); var y := T.way_; var sd := Vector3(y.z, 0, -y.x)
		for q in (a.eye as String).split(";"):
			var e: PackedFloat64Array = q.split(":")[0].split_floats(","); var t: PackedFloat64Array = q.split(":")[1].split_floats(","); var E := org + Vector3(e[0], e[1], e[2]); var Q := org + Vector3(t[0], t[1], t[2])
			if a.has("gate"): E = org + sd * e[0] + Vector3.UP * e[1] + y * e[2]; Q = org + sd * t[0] + Vector3.UP * t[1] + y * t[2]
			cam.current = true; cam.look_at_from_position(E, Q); for i in 14: await get_tree().process_frame
			await grab()
		get_tree().quit(); return
	if w == "necro":
		# the necropolis: plots=well,pit... tier=n, or page=necropolis, or units=1, or siege=n
		p.invuln = 1e9; main.life.evt = 1e9; main.patrol = 1e9; Game.level = int(a.get("lv", "14")); Game.put("boss_hale"); Game.souls = 2400; for k in ["tip_works", "tip_altar"]: Game.put(k)
		for k in Data.WORKS: for t in int(a.get("tier", "3")): Game.put("nb_" + k, t + 1); main.necro._lay(k, t, false)
		if a.has("page"):
			main.menu.call(a.page); for i in 12: await get_tree().process_frame
			await grab(); get_tree().quit(); return
		if a.has("units"):
			var c: Vector3 = main.world.ground(main.where("start") + Vector3(4, 0, 2)); var i := 0; p.global_position = c + Vector3(0, 0, 4.6); p.visible = false; Field.paused = true
			var L: Array = Array((a.units as String).split(",")) if "," in str(a.units) else ["bearer", "firebrand", "templar", "dirge", "plague", "bulwark"]
			for k in L: var u := Field.spawn(k, main.world.ground(c + Vector3((i - (L.size() - 1) * .5) * float(a.get("gap", 1.35)), 0, 0)), Data.UNDEAD if Data.UNITS[k].has("cost") and not Data.UNITS[k].has("raise") else Data.HUMAN, 10); u.rotation.y = float(a.get("turn", 0)); i += 1; if u.team == Data.UNDEAD: u.puppet.visible = true
			p.global_position += Vector3(0, 0, float(a.get("back", 0)))
			p.yaw = 0; p.pitch = -.02; p.dist = .5; p.camera(.1); p.camera(1.0); main.hud.root.visible = false; for q in 24: await get_tree().process_frame
			await grab(); get_tree().quit(); return
		if a.has("view"):
			# a composed picture of the whole place: view=ax,ay,az,tx,ty,tz relative to the altar
			var q: PackedFloat64Array = (a.view as String).split_floats(","); var al: Vector3 = main.necro.altar; Game.roster.clear(); p.global_position = main.world.ground(al + Vector3(q[0] * .5, 0, q[2] * .5)); main.hud.root.visible = false; p.visible = a.has("me")
			if a.has("army"): for i in int(a.army): Game.roster.append({"kind": ["bulwark", "dirge", "skeleton", "wraith", "plague", "skeleton_archer"][i % 6], "src": "guard", "name": "N", "epi": "", "lv": 0, "kills": 0, "id": 900 + i})
			Field.muster(p.global_position); for i in 60: await get_tree().process_frame
			var cam := Camera3D.new(); cam.far = 1500; cam.fov = float(a.get("fov", "50")); add_child(cam); var e := al + Vector3(q[0], 0, q[2]); e.y = main.world.h(e.x, e.z) + q[1]; cam.global_position = e; var t := al + Vector3(q[3], 0, q[5]); t.y = main.world.h(t.x, t.z) + q[4]; cam.look_at(t); cam.make_current(); main.director.set_process(false)
			for i in 20: await get_tree().process_frame
			await grab(); get_tree().quit(); return
		if a.has("siege"):
			for i in 9: Game.roster.append({"kind": ["bulwark", "dirge", "skeleton"][i % 3], "src": "guard", "name": "N", "epi": "", "lv": 0, "kills": 0, "id": 900 + i})
			p.global_position = main.world.ground(main.necro.altar + Vector3(-4, 0, -9)); Field.muster(p.global_position); main.necro.bell(); main.necro.siege.wave = int(a.siege) - 1; main.necro.siege.rest = .1; p.yaw = float(a.get("yaw", "0")); for i in int(a.get("secs", "13")) * 20: await get_tree().process_frame
			print("blights ", main.world.blights, " here ", main.world.corrupt(p.global_position.x, p.global_position.z), " atm ", main.atmos.env.ambient_light_color, " ", main.atmos.env.ambient_light_energy)
			await grab(); get_tree().quit(); return
		main.set_process(false); Field.paused = true; p.visible = false; main.hud.play.visible = false
		for k in (a.plots as String).split(","):
			var q: Dictionary = main.necro.plot(k); var f := Vector3(sin(q.yaw), 0, cos(q.yaw)); p.global_position = main.world.ground(Vector3(q.x, 0, q.z) + f * float(a.get("far", "11")) + Vector3(f.z, 0, -f.x) * 3); p.yaw = q.yaw + .25; p.pitch = -.08; p.dist = 1.0; p.camera(.1); p.camera(1.0); main.atmos.update(p.global_position, 1, true)
			for i in 14: await get_tree().process_frame
			await grab()
		get_tree().quit(); return
	if w == "nave":
		## views=x,y,z:x,y,z;... broken=n scene=intro|end : inside the cathedral, in its own paces
		Game.step = 17; Game.level = 26; Game.put("nave_met"); Game.put("tip_stay"); for k in ["w1", "w2", "w3", "w4", "w6", "gate"]: Game.put(k)
		for k in 9: Game.roster.append({"kind": ["skeleton", "revenant", "wraith"][k % 3], "src": "guard", "name": "N", "epi": "", "lv": 0, "kills": 10, "id": 900 + k})
		var N: Nave = main.nave; get_viewport().disable_3d = true; main.director.fast = false; await main.deep.enter("nave"); p.invuln = 1e9
		for i in int(a.get("broken", "0")): N.smash(N.win[i])
		if a.has("scene"):
			if a.scene == "intro": await main.director.service(N.at(0, 0, -14))
			else: N.od.visible = false; await main.director.service_end(N.at(0, 0, -8))
			get_tree().quit(); return
		if a.has("play"):
			p.global_position = N.at(1.5, 0, 14); Field.muster(p.global_position)
			for k in int(a.play): await get_tree().process_frame
			get_viewport().disable_3d = false; await grab(); get_tree().quit(); return
		Field.paused = true; p.visible = false; main.hud.play.visible = false; var cam := Camera3D.new(); cam.fov = float(a.get("fov", "62")); cam.far = 500; add_child(cam); cam.current = true
		for v in (a.views as String).split(";"):
			var o := []; for t in (v as String).split(":"): var q := (t as String).split(","); o.append(N.at(float(q[0]), float(q[1]), float(q[2])))
			cam.look_at_from_position(o[0], o[1]); for i in 14: await get_tree().process_frame
			await grab()
		get_tree().quit(); return
	if w == "move":
		## who=hale|... after=secs : the late move of one of the great ones, in the place where they stand
		main.life.evt = 1e9; main.patrol = 1e9; Game.level = 24; for k in main.camps: Game.put("camp_" + k)
		for k in ["w1", "w2", "w3", "w4", "w6", "gate", "tip_stay", "a_dawn", "a_col", "a_har", "a_dun"]: Game.put(k)
		var c: Vector3 = main.world.ground(main.where(a.who)); for u in Field.units.duplicate(): u.remove()
		p.global_position = main.world.ground(c + Vector3(0, 0, 9)); p.invuln = 1e9; p.yaw = 0; p.facing = PI; main.atmos.update(c, 1, true); for i in 8: Game.roster.append({"kind": ["skeleton", "revenant", "wraith", "gatereaper"][i % 4], "src": "guard", "name": "N", "epi": "", "lv": 0, "kills": 9, "id": 900 + i})
		Field.muster(p.global_position); var b: Boss = Field.spawn(a.who, c, Data.HUMAN, 24); b.home = c; b.phase = 1; b.target = p; b.active = true; b.move_t = 1e9; for i in 10: await get_tree().process_frame
		b.special(Boss.LATE[a.who]); for i in int(float(a.after) * 20): await get_tree().process_frame
		p.dist = 6.5; p.pitch = -.22; await grab(); get_tree().quit(); return
	if w == "steps":
		main.life.evt = 1e9; Game.step = 12; for k in ["w1", "w2", "w3", "tip_stay", "a_col"]: Game.put(k)
		var s0: Vector3 = main.places["stacks"]; var hd: Node3D = null; for q in get_tree().get_nodes_in_group("state"): if q is Node3D and (q as Node3D).global_position.distance_to(s0) < 2.5: hd = q; break
		var fw := hd.global_basis.z; p.global_position = main.world.ground(s0 + fw * 3.0); p.visible = false; Field.paused = true; main.hud.play.visible = false; var cam := Camera3D.new(); cam.fov = 55; cam.far = 1500; add_child(cam); cam.current = true; main.atmos.update(s0, 1, true)
		for q in [[3.0, 2.2, 7.0], [-5.0, 3.4, 13.0]]:
			var g: Vector3 = main.world.ground(s0 + fw * q[2] + hd.global_basis.x * q[0]); cam.look_at_from_position(g + Vector3.UP * q[1], s0 + Vector3.UP * 1.2); for i in 16: await get_tree().process_frame
			await grab()
		get_tree().quit(); return
	if w == "stacks":
		## views=x,y,z:x,y,z;... or scene=in|out, or play=frames : the library after hours
		Game.step = 12; Game.level = 18; if not a.has("play"): Game.put("stacks_met")
		for k in ["w1", "w2", "w3", "tip_stay"]: Game.put(k)
		var K: Stacks = main.stacks; get_viewport().disable_3d = true; main.director.fast = a.has("play"); await main.deep.enter("stacks"); p.invuln = 1e9
		if a.has("scene"):
			if a.scene == "in": await main.director.after_hours(K.at(0, 0, -17.6))
			else: await main.director.read_out(K.at(0, 0, -17.6))
			get_tree().quit(); return
		if a.has("play"):
			p.global_position = K.at(float(a.get("px", "0")), 0, float(a.get("pz", "9"))); p.yaw = float(a.get("yaw", "0")); if a.has("ring"): K.tick = 99.0
			if a.has("by"):
				K.busy = true; for i in 120: await get_tree().process_frame
				K.busy = false; K.folk[0].a.global_position = K.at(float(a.by), 0, 10); K.folk[0].a.rotation.y = PI / 2; K.folk[0].path = [K.at(10, 0, 10)]; K.folk[0].t = 9.0; main.hud.tip.visible = false
			for i in int(a.play): await get_tree().process_frame
			await grab(); get_tree().quit(); return
		p.visible = false; main.hud.play.visible = false; main.hud.root.visible = false; K.busy = true; var cam := Camera3D.new(); cam.fov = float(a.get("fov", "62")); cam.far = 500; add_child(cam); cam.current = true
		for v in (a.views as String).split(";"):
			var o := []; for t in (v as String).split(":"): var q := (t as String).split(","); o.append(K.at(float(q[0]), float(q[1]), float(q[2])))
			cam.look_at_from_position(o[0], o[1]); for i in 14: await get_tree().process_frame
			await grab()
		get_tree().quit(); return
	if w == "battle":
		## the hill before the gate. scene=in|out, or views=d,k,h:d,k,h;.. joined=secs reserve=secs, or play=frames from where you stand (pd= pk= yaw=)
		var B: Battle = main.battle; get_viewport().disable_3d = true; main.life.evt = 1e9; main.notice.due = 1e9; p.invuln = 1e9; Game.step = 14; Game.level = 22; main.director.fast = true; for k in ["w1", "w2", "w3", "w4", "w6", "a_dawn", "a_frost", "a_pine", "a_har"]: Game.put(k)
		for i in 14: Game.roster.append({"kind": ["revenant", "skeleton", "skeleton_archer", "wraith", "gatereaper", "gloam", "marrowbolt"][i % 7], "src": "guard", "name": "N", "epi": "", "lv": 0, "kills": 12, "id": 900 + i})
		if a.get("scene", "") == "in": main.director.fast = false; get_viewport().disable_3d = false; await B.begin(); get_tree().quit(); return
		Game.put("bt_met"); await B.begin(); main.hud.tip.visible = false
		if a.get("scene", "") == "out": main.auto["end"] = a.get("end", "0"); main.director.fast = false; get_viewport().disable_3d = false; await main.director.field_end(); get_tree().quit(); return
		Game.points = 40
		for r in 3: for q in ["legion", "marrow", "blast", "might", "flesh", "drain", "armor", "frenzy", "curse", "well"]: if Game.can_learn(q): Game.learn(q)
		Game.changed.emit()
		if a.has("joined"):
			B.join(); if a.has("turned"): for e in B.engines: for u in e.crew: u.take(1e9, p)
			await get_tree().create_timer(.2).timeout; if a.has("turned"): for e in B.engines: B.turn(e)
			var tj := 0.0; while tj < float(a.joined): await get_tree().process_frame; tj += get_process_delta_time()
		if a.has("reserve"):
			B._reserve(); var tr := 0.0; while tr < float(a.reserve): await get_tree().process_frame; tr += get_process_delta_time()
		p.global_position = B.at(float(a.get("pd", "58")), float(a.get("pk", "0"))); if a.has("yaw"): p.yaw = float(a.yaw)
		if a.has("play"):
			for i in int(a.play):
				if i == int(a.play) - 10: get_viewport().disable_3d = false
				await get_tree().process_frame
			await grab(); get_tree().quit(); return
		main.hud.root.visible = false; var cam := Camera3D.new(); cam.fov = float(a.get("fov", "50")); cam.far = 900; add_child(cam); cam.current = true
		for v in (a.views as String).split(";"):
			var o := []; for t in (v as String).split(":"): var q := (t as String).split(","); o.append(B.at(float(q[0]), float(q[1])) + Vector3(0, float(q[2]), 0))
			cam.look_at_from_position(o[0], o[1]); get_viewport().disable_3d = false; for i in 14: await get_tree().process_frame
			await grab()
		get_tree().quit(); return
	if w == "crowd":
		## kinds=a,b,.. rows=2 : a street full of them, all different. sky=0..3 forces one face of the weather
		main.life.evt = 1e9; main.patrol = 1e9; p.invuln = 1e9; get_viewport().disable_3d = true; if a.has("sky"): main.atmos.force = int(a.sky)
		var c: Vector3 = main.world.ground(main.where(a.get("place", "start")) + Vector3(float(a.get("dx", "4")), 0, float(a.get("dz", "2")))); var K := (a.kinds as String).split(","); p.global_position = c + Vector3(0, 0, 9); p.visible = false; Field.paused = true; var n_ := int(a.get("n", "8"))
		for j in int(a.get("rows", "1")): for i in n_: var u := Field.spawn(K[(i + j * n_) % K.size()], main.world.ground(c + Vector3((i - (n_ - 1) * .5) * .82 + j * .4, 0, -j * 1.3)), Data.HUMAN, 20); u.rotation.y = randf_range(-.25, .25)
		main.hud.root.visible = false; var cam := Camera3D.new(); cam.fov = float(a.get("fov", "40")); add_child(cam); cam.current = true; cam.look_at_from_position(c + Vector3(0, 1.5, float(a.get("cd", "7"))), c + Vector3(0, .95, 0)); main.atmos.update(c, 1, true); main.atmos.update(c, 1, true); get_viewport().disable_3d = false
		for q in 4: await get_tree().process_frame
		await grab(); get_tree().quit(); return
	if w == "road":
		## kind= : one of the things that happen on roads, close to. at= dz= as ever, cd= how close
		main.life.evt = 1e9; main.patrol = 1e9; p.invuln = 1e9; Game.level = 12; get_viewport().disable_3d = true; main.life._event_new(a.kind); var E_: Dictionary = main.life.ev; print("ROAD ", E_.get("k", "nothing")); var c: Vector3 = E_.get("at", p.global_position); p.global_position = main.world.ground(c + Vector3(float(a.get("px", "0")), 0, float(a.get("cd", "7")))); p.yaw = 0; p.facing = PI
		if a.has("sky"): main.atmos.force = int(a.sky)
		for i in int(a.get("play", "30")):
			if i == int(a.get("play", "30")) - 7: get_viewport().disable_3d = false
			await get_tree().process_frame
		await grab(); get_tree().quit(); return
	if w == "grow":
		## the pages of a necromancer who is half way there. page= sel= and star=raven:2 to point at
		Game.level = 24; Game.points = 3; Game.souls = 4200; Game.step = 12; for q in [["lance", 4], ["marrow", 3], ["blast", 3], ["armor", 2], ["splinter", 2], ["prison", 1], ["legion", 4], ["might", 3], ["flesh", 2], ["frenzy", 2], ["drain", 3], ["well", 2], ["curse", 2], ["reap", 2], ["terror", 1]]: Game.skills[q[0]] = q[1]
		for q in [["lance", 212], ["blast", 41], ["armor", 12], ["drain", 90], ["curse", 7], ["frenzy", 9]]: Game.practice[q[0]] = q[1]
		Game.forms = {"lance": 1, "blast": 1}; Game.bar = ["lance", "blast", "armor", "frenzy", "drain"]; for k in ["boss_hale", "boss_elowen", "boss_bram", "boss_ysolde", "ch0", "ch1", "ch2", "ch3", "ch4", "ch5", "ch6", "six0", "six1", "six2", "six3", "sh_weir", "sh_fair", "sh_sawyer", "rest0", "rest1", "rest2", "hart_done", "stacks_done", "titan_done"]: Game.put(k)
		for r in 4: for k in 3: Game.put("shrine%d_%d" % [r, k])
		for k in 9: Game.put("cellar%d" % k)
		for k in [["raven", 6], ["crown", 5], ["hand", 4], ["lantern", 2]]: for i in k[1]: Game.stars.append("%s:%d" % [k[0], i])
		Game.lts = ["d_hale", "d_elowen", "d_bram", "d_ysolde"]; Game.lt_on = ["d_hale", "d_bram"]; Game.flags.merge({"bond_d_hale": 41, "bond_d_bram": 93, "bond_d_elowen": 4}, true); var nm := ["Hob Tanner", "Wat Pike", "Joan Reed", "Ned Sallow", "Old Peter", "Edda Marsh", "Tilda Crane", "Will Ashby", "Mab Quill", "Tom Weir"]
		for i in 10: Game.roster.append({"kind": ["revenant", "skeleton", "skeleton_archer", "zombie", "wraith"][i % 5], "src": ["knight", "guard", "archer", "peasant", "priest"][i % 5], "name": nm[i], "epi": Data.EPI[i * 3], "lv": 0, "kills": [31, 26, 12, 9, 4][i % 5] - i, "id": 900 + i, "calls": [["butcher", "stubborn"], ["cold"], ["thief"], [], []][i % 5]})
		main.growth.tally(); main.growth.draw_sky(); main.menu.sel = a.get("sel", "lance"); if a.page == "calling": main.menu.calling(main.growth.waiting()[0])
		else: main.menu.book(a.page)
		if a.has("star"): var q: PackedStringArray = a.star.split(":"); main.menu._figure(q[0], int(q[1]))
		for q in 4: await get_tree().process_frame
		n += 1; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s%02d.png" % [a.out, n]); get_tree().quit(); return
	if w == "town":
		## the Paupers' Field with everything in it. eye=x,y,z:x,y,z from the middle, several with ;   beds=n guest=id r=rank page=errands|beds|grounds trip=id
		main.life.evt = 1e9; main.patrol = 1e9; p.invuln = 1e9; main.notice.due = 1e9; get_viewport().disable_3d = true; Game.level = 24; Game.step = 16; Game.souls = 5200; for k in ["w1", "w2", "w3", "w4", "w6"] + Data.LANDBOSS.map(func(q): return "boss_" + q): Game.put(k)
		for c in main.camps: Game.put("camp_" + c)
		for k in Data.WORKS: Game.put("nb_" + k, int(a.get("tier", "2")))
		for k in Parish.GROUNDS: if not a.has("bare"): Game.put("tw_deco_" + k)
		for k in Parish.VISIT: if k != a.get("guest", ""): Game.put("tw_v_" + k, 2 if Parish.SETTLED.has(k) else 1)
		Game.put("tw_cat"); Game.put("tw_admiral"); Game.put("tw_rank", int(a.get("r", "3"))); for i in int(a.get("beds", "17")): var q: Dictionary = Data.person("guard"); main.town.beds().append({"kind": ["skeleton", "zombie", "revenant", "wraith", "bone_hound", "skeleton_archer"][i % 6], "src": "guard", "name": q.name, "epi": "", "lv": 0, "kills": 60 - i * 3, "id": 700 + i})
		for i in 5: Game.roster.append({"kind": ["skeleton", "revenant"][i % 2], "src": "guard", "name": Data.person("guard").name, "epi": "", "lv": 0, "kills": 20 - i, "id": 900 + i})
		main.necro.place(); main.town.place(); var o: Vector3 = main.where("start"); p.global_position = main.world.ground(o + Vector3(-39, 0, -10)); p.yaw = -2.2; Field.muster(p.global_position); main.atmos.update(p.global_position, 1, true); main.town.think = 0.0; if a.has("guest"): main.town.arrive(a.guest)
		var tz := 0.0; while tz < float(a.get("t", "3")): await get_tree().process_frame; tz += get_process_delta_time()
		if a.has("page"):
			if a.page == "errands" and not a.has("trip"): main.town.send("hay", main.town.beds().slice(0, 3)); main.town.send("bells", main.town.beds().slice(0, 2)); main.town.parties()[0]["end"] = 0.0
			if a.has("trip"): main.menu.trip = a.trip; main.menu.party = main.town.pick(a.trip)
			main.menu.home_(a.page); await get_tree().create_timer(.4).timeout; await grab(); get_tree().quit(); return
		if a.has("in"):
			for k in Data.CHAMPIONS: Game.put(k)
			for k in Shore.ALL: Game.put("sh_" + k)
			for q in Data.CATCH: Game.put("ct_" + q[0])
			for i in 6: Game.put("six%d" % i); Game.put("raid%d" % i)
			for k in Parish.ERRANDS.keys().slice(0, 9): Game.put("tw_e_" + k)
			Game.put("hart_done"); Game.put("tw_portrait"); Game.lts = ["d_hale", "d_elowen", "d_bram", "d_ysolde", "d_cassian", "d_tobias"]; Game.lt_on = []; main.fight_hold = 0; await main.deep.enter("hall"); o = main.trophies.at(0, 0, 0); if a.has("sit"): main.trophies.sit(); await get_tree().create_timer(2.4).timeout; get_viewport().disable_3d = false; for z in 2: await get_tree().process_frame
			if a.has("sit"): await grab(); get_tree().quit(); return
		p.visible = false; main.hud.root.visible = false; for u in Field.allies(): u.visible = false
		var cam := Camera3D.new(); cam.fov = float(a.get("fov", "58")); cam.far = 1200; add_child(cam); cam.current = true
		for v in (a.get("eye", "-34,3,-26:-45,1,-46") as String).split(";"):
			var q := (v as String).split(":"); var A := q[0].split_floats(","); var B := q[1].split_floats(","); cam.look_at_from_position(main.world.ground(o + Vector3(A[0], 0, A[2])) + Vector3(0, A[1], 0) if not a.has("in") else o + Vector3(A[0], A[1], A[2]), main.world.ground(o + Vector3(B[0], 0, B[2])) + Vector3(0, B[1], 0) if not a.has("in") else o + Vector3(B[0], B[1], B[2]))
			get_viewport().disable_3d = false; for z in 2: await get_tree().process_frame
			await grab()
		get_tree().quit(); return
	if w == "hall":
		## a great one, in one act or another. who= act=0..2 move= t= seconds in, army=n, eye=x,y,z:x,y,z in their own terms (z toward you), reel=1
		main.life.evt = 1e9; main.patrol = 1e9; p.invuln = 1e9; get_viewport().disable_3d = true; Game.level = int(a.get("lv", "24")); Game.step = 16; for k in ["w1", "w2", "w3", "w4", "w6"]: Game.put(k)
		for c in main.camps: Game.put("camp_" + c)
		var who_: String = a.who; Game.put("met_" + who_); for i in int(a.get("army", "9")): Game.roster.append({"kind": ["skeleton", "revenant", "zombie", "wraith"][i % 4], "src": "guard", "name": "N%d" % i, "epi": "", "lv": 0, "kills": 0, "id": 900 + i})
		var q0: Vector3 = main.where(who_); var fw: Vector3 = Vector3(0, 0, 1).rotated(Vector3.UP, float(a.get("turn", "0"))); p.global_position = main.world.ground(q0 + fw * float(a.get("d", "7"))); p.yaw = atan2(fw.x, fw.z); p.pitch = -.16; main.start_boss(who_); await get_tree().process_frame; await get_tree().process_frame; var b_: Boss = main.bosses[who_]; b_.dmg = .1; Field.muster(p.global_position); b_.move_t = 1e9; b_.think = 1e9; b_.target = p; var n_ := int(a.get("act", "0"))
		if n_ > 0: b_.hp = b_.mhp * (Boss.GATE[n_ - 1] - .06); b_.phase = n_ - 1; b_.turn_over(n_)
		var ti := 0.0; var mv: bool = a.has("move"); while ti < float(a.get("t", "3")):
			await get_tree().process_frame; ti += get_process_delta_time(); b_.move_t = 1e9 if not mv or ti < 2.0 else b_.move_t
			if mv and ti > 2.2 and not b_.acting: b_.special(a.move); mv = false
			if a.has("reel") and ti > float(a.t) - 1.6 and b_.reel <= 0: b_.fell(true)
		if a.has("eye"):
			var q := (a.eye as String).split(":"); var A := q[0].split_floats(","); var B := q[1].split_floats(","); var cam := Camera3D.new(); cam.fov = 56; cam.far = 1200; add_child(cam); cam.current = true; main.hud.root.visible = a.has("hud"); var sd := Vector3(fw.z, 0, -fw.x); cam.look_at_from_position(main.world.ground(q0 + sd * A[0] + fw * A[2]) + Vector3(0, A[1], 0), main.world.ground(q0 + sd * B[0] + fw * B[2]) + Vector3(0, B[1], 0))
		main.atmos.update(p.global_position, 1, true); get_viewport().disable_3d = false; for z in 2: await get_tree().process_frame
		await grab(); get_tree().quit(); return
	if w == "side":
		## the shores once they are yours. id= heads|hammer|race|ring|stall|gun|yard|light|fish|plea|boat  t= seconds in
		main.life.evt = 1e9; main.patrol = 1e9; p.invuln = 1e9; get_viewport().disable_3d = true; Game.level = 20; Game.step = 9; Game.souls = 4000; for k in ["w1", "w2", "w3", "w4", "w6", "sh_weir", "sh_fair", "sh_sawyer", "sh_reeve", "sh_harbour", "sh_kings", "sh_engine", "sh_isle", "fit_lamps", "fit_guns", "fit_head", "fit_crew", "gn_met", "fg_open", "balloon"]: Game.put(k)
		for c in main.camps: Game.put("camp_" + c)
		for i in 7: Game.put("hang%d" % i)
		Game.flags["reeve_at"] = [0, 0]; for i in 9: Game.roster.append({"kind": ["zombie", "skeleton", "revenant"][i % 3], "src": "guard", "name": ["Hob", "Wat", "Joan"][i % 3], "epi": "", "lv": 0, "kills": 22 - i, "id": 900 + i})
		main.shore.place(); main.fair.place(); main.lake.place(); main.court.place(); main.auto["end"] = str(a.get("say", "0")); var id: String = a.id; var S_: Shore = main.shore; var E_ := {"heads": S_.spot("fair", -15, 19), "hammer": S_.spot("fair", 8, 15), "race": S_.spot("fair", -8, 21), "ring": S_.spot("fair", 0, 12), "stall": S_.spot("fair", 11, 23), "gun": S_.spot("engine", -5, 9), "yard": S_.spot("sawyer", 5.4, 13), "light": S_.spot("isle", 0, 6), "fish": main.shore.quay(int(a.get("j", "3"))), "plea": S_.spot("kings", -2, -7), "boat": S_.spot("harbour", -9, 24)}
		p.global_position = main.world.ground(E_[id]); Field.muster(p.global_position); main.atmos.update(p.global_position, 1, true); await get_tree().process_frame
		match id:
			"heads": main.fair.shoot()
			"hammer": main.fair.strike(); p.bot = {"hit": false}
			"race": main.fair.race()
			"ring": main.fair.ring()
			"gun": main.gunner.begin()
			"fish": main.lake.cast(int(a.get("j", "3"))); main.lake.t = .3
			"plea": main.menu.plea(Data.PLEAS[int(a.get("n", "4"))]); main.auto.erase("end")
			"boat": S_.place_ship()
			"light": main.lake.on = "climb"; p.visible = false; main.lake.view = Camera3D.new(); main.lake.view.fov = 62; main.lake.view.far = 1500; main.add_child(main.lake.view); main.lake.view.current = true; Game.flags["beam"] = int(a.get("say", "2")); main.lake._light(); main.lake.view_t = main.lake._bearing(int(a.get("say", "2"))) + .2; main.lake._look(0.0); main.hud.root.visible = false
		var tf := 0.0; while tf < float(a.get("t", "1")):
			await get_tree().process_frame; tf += get_process_delta_time()
			if id == "fish": p.bot = {"hit": main.lake.on == "bite", "haul": main.lake.on == "haul" and not main.hud.meter.bad}
			if id == "gun" and main.gunner.on and main.gunner.cam: main.gunner.range_ = float(a.get("rng", "62")); p.bot = {"kind": int(a.get("kind", "0")), "hit": tf > float(a.t) - 1.9}
			if id == "heads": p.bot = {"hit": true}
		if a.has("eye"):
			var q := (a.eye as String).split(":"); var A := q[0].split_floats(","); var B := q[1].split_floats(","); var cam := Camera3D.new(); cam.fov = 58; cam.far = 1200; add_child(cam); cam.current = true; main.hud.root.visible = false; var k: String = a.get("at", "fair"); cam.look_at_from_position(S_.spot(k, A[0], A[2]) + Vector3(0, A[1], 0), S_.spot(k, B[0], B[2]) + Vector3(0, B[1], 0))
		main.atmos.update(p.global_position, 1, true); get_viewport().disable_3d = false; for z in 2: await get_tree().process_frame
		await grab(); get_tree().quit(); return
	if w == "below":
		## the bottom of the lake. views=x,y,z:x,y,z;... or play=1
		main.life.evt = 1e9; p.invuln = 1e9; get_viewport().disable_3d = true; main.director.fast = true; Game.put("bl_in"); Game.put("sh_weir"); await main.deep.enter("lakebed"); for q in 12: await get_tree().process_frame
		main.hud.root.visible = a.has("play"); var cam := Camera3D.new(); cam.fov = 64; add_child(cam)
		for v in (a.get("views", "0,1.7,30:0,2.4,0") as String).split(";"):
			var q := (v as String).split(":"); var A := q[0].split_floats(","); var B := q[1].split_floats(","); if a.has("play"): p.global_position = main.below.at(A[0], 0, A[2]); p.yaw = float(a.get("yaw", "0"))
			else: cam.current = true; p.visible = false; cam.look_at_from_position(main.below.at(A[0], A[1], A[2]), main.below.at(B[0], B[1], B[2]))
			get_viewport().disable_3d = false; for z in 3: await get_tree().process_frame
			await grab()
		get_tree().quit(); return
	if w == "spell":
		## one of them caught in the act: s=lance f=1 at=wait seconds, side= up= r= for the eye, dir= for which way he faces. land= somewhere to do it
		main.life.evt = 1e9; main.patrol = 1e9; p.invuln = 1e9; Game.level = 24; get_viewport().disable_3d = true; main.hud.root.visible = false; var S_: String = a.s; Game.skills[S_] = 3; Game.practice[S_] = 9999; Game.forms[S_] = int(a.get("f", "0")); p.ess = 9999
		for c in main.camps: Game.put("camp_" + c)
		var c_: Vector3 = main.world.ground(main.where(a.get("land", "road0")) + Vector3(float(a.get("dx", "0")), 0, float(a.get("dz", "0")))); p.global_position = c_; p.yaw = float(a.get("dir", "0")); p.pitch = -.2; p.facing = p.yaw + PI; var fw_ := Vector3(-sin(p.yaw), 0, -cos(p.yaw)); var sd_ := Vector3(-fw_.z, 0, fw_.x); main.atmos.force = int(a.get("sky", "-1")); main.atmos.update(p.global_position, 1, true)
		for k in (a.get("fill", "") as String).split(",", false): for i in Data.SKY[k][4].size(): Game.stars.append("%s:%d" % [k, i])
		main.growth.tally(); main.growth.draw_sky(); for i in int(a.get("mine", "0")): Game.roster.append({"kind": ["revenant", "skeleton", "zombie"][i % 3], "src": "guard", "name": "N", "epi": "", "lv": 0, "kills": 26, "id": 800 + i, "calls": [Data.CALLS.keys()[i % 10]]})
		Field.muster(p.global_position)
		for i in int(a.get("foes", "9")): var u := Field.spawn(["guard", "archer", "knight"][i % 3], c_ + fw_ * (float(a.get("away", "9")) + (i / 5) * 1.7) + sd_ * ((i % 5) - 2) * 1.7, Data.HUMAN, 24); u.mhp *= 20; u.hp = u.mhp; u.rotation.y = p.yaw; u.awake = true; if a.has("dead"): u.die(null)
		for q in 12: await get_tree().process_frame
		p.control = false; p.aim_unit = null; if S_ != "none": p.cds.clear(); p.cast(S_)
		var tf := 0.0
		while tf < float(a.get("t", "1")): await get_tree().process_frame; tf += get_process_delta_time()
		if a.has("side"): var cam := Camera3D.new(); cam.fov = 58; cam.far = 1200; add_child(cam); cam.current = true; var mid: Vector3 = c_ + fw_ * float(a.get("fwd", "6")); cam.look_at_from_position(main.world.ground(mid + sd_ * float(a.side) - fw_ * float(a.get("back", "3"))) + Vector3(0, float(a.get("up", "2.4")), 0), mid + Vector3(0, float(a.get("h", "1.6")), 0))
		get_viewport().disable_3d = false; for q in 2: await get_tree().process_frame
		await grab(); get_tree().quit(); return
	if w == "hunt":
		## leg=0..4 : along the flowers at night, or fight=secs into it. view from d= paces off
		main.life.evt = 1e9; main.patrol = 1e9; p.invuln = 1e9; Game.level = 18; Game.step = 11; get_viewport().disable_3d = true; for k in ["w1", "w2", "w3", "a_pine", "boss_bram"]: Game.put(k)
		for c in main.camps: Game.put("camp_" + c)
		for c in Data.CHAMPIONS: Game.put(c)
		var H_: Hunt = main.hunt; Game.put("hart", 1); H_.begin(); main.hud.tip.visible = false; var g_ := int(a.get("leg", "0")); var A_: Vector3 = H_.path[g_]; var B_: Vector3 = H_.path[mini(g_ + 1, 4)]
		if a.has("fight"):
			Game.put("hart", 4); for i in 10: Game.roster.append({"kind": ["revenant", "skeleton", "skeleton_archer", "zombie", "wraith"][i % 5], "src": "guard", "name": "N", "epi": "", "lv": 0, "kills": 9, "id": 900 + i})
			p.global_position = main.world.ground(H_.path[4] + Vector3(0, 0, 13)); Field.muster(p.global_position); H_._stand(); var tf := 0.0; while tf < float(a.fight): await get_tree().process_frame; tf += get_process_delta_time()
			if a.has("move"): H_.beast.call(a.move); tf = 0.0; while tf < float(a.get("after", "1.6")): await get_tree().process_frame; tf += get_process_delta_time()
			var to_ := H_.beast.global_position - p.global_position; p.yaw = atan2(-to_.x, -to_.z)
			if a.has("near"):
				var cam := Camera3D.new(); cam.fov = 48; cam.far = 900; add_child(cam); cam.current = true; main.hud.root.visible = false; var be := H_.beast.global_position; var fw := Vector3(sin(H_.beast.rotation.y + float(a.near)), 0, cos(H_.beast.rotation.y + float(a.near))); cam.look_at_from_position(main.world.ground(be + fw * float(a.get("r", "6"))) + Vector3(0, float(a.get("up", "1.6")), 0), be + Vector3(0, 2.0, 0))
		else: p.global_position = main.world.ground(A_.lerp(B_, float(a.get("k", ".3")))); var d_ := (B_ if g_ < 4 else A_) - p.global_position; p.yaw = atan2(-d_.x, -d_.z); p.facing = p.yaw + PI
		main.atmos.update(p.global_position, 1, true); p.dist = float(a.get("d", "5")); get_viewport().disable_3d = false
		for q in 3: main.atmos.update(p.global_position, .05, true); await get_tree().process_frame
		await grab(); get_tree().quit(); return
	if w == "cellar":
		## i= to= : those of the eighteen, from inside. view=x,z,h:x,z,h from its middle, or play=1 from behind you
		main.life.evt = 1e9; p.invuln = 1e9; Game.level = 20; get_viewport().disable_3d = true; main.director.fast = true; var cam := Camera3D.new(); cam.fov = 62; add_child(cam)
		for i in range(int(a.i), int(a.get("to", a.i)) + 1):
			await main.deep.enter("cellar", i); var C_: Cellar = main.cellar; for q in 20: await get_tree().process_frame
			if a.has("play"): p.global_position = C_.at(float(a.get("px", "1")), float(a.get("pz", "6.5"))); p.yaw = float(a.get("yaw", "0")); p.dist = 5.0; main.hud.tip.visible = false
			else:
				p.visible = false; main.hud.root.visible = false; var v := (a.get("view", "5,7.4,4.2:-1,-3,.6") as String).split(":"); var A := v[0].split_floats(","); var B := v[1].split_floats(","); cam.current = true; cam.look_at_from_position(C_.at(A[0], A[1]) + Vector3(0, A[2], 0), C_.at(B[0], B[1]) + Vector3(0, B[2], 0))
			get_viewport().disable_3d = false; for q in 5: await get_tree().process_frame
			await grab(); get_viewport().disable_3d = true; p.visible = true; main.deep.busy = false; main.deep.leave(true); for q in 6: await get_tree().process_frame
		get_tree().quit(); return
	if w == "toil":
		## id=t0rubble with crew=zombie,zombie.. at work=secs (or done=1), seen from d= paces in front
		main.life.evt = 1e9; main.patrol = 1e9; p.invuln = 1e9; Game.level = 20; get_viewport().disable_3d = true; main.hud.root.visible = false; if a.has("sky"): main.atmos.force = int(a.sky)
		if a.has("done"):
			for S0 in main.toil.sites: for m in S0.n: if is_instance_valid(m): m.queue_free()
			Game.put(a.id); main.toil.sites.clear(); main.toil.place()
		var S_: Dictionary = main.toil.sites.filter(func(q): return q.id == a.id)[0]; Game.roster.clear(); for k in (a.get("crew", "") as String).split(",", false): Game.roster.append({"kind": k, "src": "guard", "name": "N", "epi": "", "lv": 0, "kills": 0, "id": Game.next_id}); Game.next_id += 1
		p.global_position = main.toil.front(S_, 5.0, 3.0); Field.muster(p.global_position); for q in 30: await get_tree().process_frame
		if a.has("work"): main.toil.begin(S_); var tw_ := 0.0; while S_.t < float(a.work) and tw_ < 20.0: await get_tree().process_frame; tw_ += get_process_delta_time()
		var cam := Camera3D.new(); cam.fov = 55; cam.far = 900; add_child(cam); cam.current = true; cam.look_at_from_position(main.toil.front(S_, float(a.get("d", "9")), float(a.get("s", "4"))) + Vector3(0, 2.6, 0), S_.at + Vector3(0, float(a.get("h", "1")), 0)); main.atmos.update(S_.at, 1, true); get_viewport().disable_3d = false; for q in 10: await get_tree().process_frame
		await grab(); get_tree().quit(); return
	if w == "city":
		## views=d,k,h:d,k,h;.. down the avenue from the gate (d is how far in)
		main.life.evt = 1e9; main.patrol = 1e9; p.visible = false; main.hud.root.visible = false; p.invuln = 1e9; Game.step = 15; for k in ["w1", "w2", "w3", "w4", "w6", "gate", "camp_gate1", "camp_dh0", "a_dawn"]: Game.put(k)
		main.world.remove("gate"); if main.door: main.door.visible = false
		var g: Vector3 = main.where("gate"); var F_: Vector3 = -main.wdir(); var S_ := Vector3(-F_.z, 0, F_.x); var A_ := func(q: PackedFloat64Array) -> Vector3: return main.world.ground(g + F_ * q[0] + S_ * q[1]) + Vector3(0, q[2], 0)
		var cam := Camera3D.new(); cam.fov = float(a.get("fov", "60")); cam.far = 900; add_child(cam); cam.current = true; if a.has("sky"): main.atmos.force = int(a.sky)
		if a.has("begin"): p.global_position = A_.call(PackedFloat64Array([6, 0, 0])); var t_ := 0.0; while t_ < float(a.begin): await get_tree().process_frame; t_ += get_process_delta_time()
		for v in (a.views as String).split(";"):
			var o := (v as String).split(":"); cam.look_at_from_position(A_.call(o[0].split_floats(",")), A_.call(o[1].split_floats(","))); main.atmos.update(cam.global_position, 1, true)
			for q in int(a.get("f", "8")): await get_tree().process_frame
			await grab()
		get_tree().quit(); return
	if w == "skies":
		## every face of every land. places=a,b with yaws=, skies=0,1,2,3
		main.life.evt = 1e9; main.patrol = 1e9; main.set_process(false); Field.paused = true; main.hud.root.visible = false; p.dist = 5.0; var sp := (a.places as String).split(","); var ys := (a.get("yaws", "0") as String).split(",")
		for i in sp.size():
			var c: Vector3 = main.world.ground(main.where(sp[i]) + Vector3(float(a.get("dx", "0")), 0, float(a.get("dz", "22")))); p.global_position = c; p.yaw = float(ys[i % ys.size()]); p.facing = p.yaw + PI; p.pitch = float(a.get("pitch", ".02"))
			for k in (a.get("skies", "0,1,2,3") as String).split(","):
				main.atmos.force = int(k); main.atmos.update(c, 1, true); main.atmos.update(c, 1, true); main.wild.update(c, .5); p.camera(1.0)
				for q in int(a.get("f", "7")): main.wild.update(c, .05); main.atmos.update(c, .05, true); await get_tree().process_frame
				await grab()
		get_tree().quit(); return
	if w == "line":
		## kinds=a,b,... clip=name at=.5 (how far through it) team=, side by side; close=1 for heads
		main.life.evt = 1e9; main.patrol = 1e9; p.invuln = 1e9; for k in ["w1", "w2", "w3", "w4", "w6", "gate", "tip_stay"]: Game.put(k)
		if main.tobias: main.tobias.visible = false
		var c: Vector3 = main.world.ground(main.where(a.get("place", "start")) + Vector3(float(a.get("dx", "4")), 0, float(a.get("dz", "2")))); var K := (a.kinds as String).split(","); p.global_position = c + Vector3(0, 0, 9); p.visible = false; Field.paused = true; get_viewport().disable_3d = true
		var L := []
		for i in K.size():
			var u := Field.spawn(K[i], main.world.ground(c + Vector3((i - (K.size() - 1) * .5) * float(a.get("gap", "1.5")), 0, 0)), Data.HUMAN if Data.UNITS[K[i]].has("raise") or Data.UNITS[K[i]].get("boss", false) else Data.UNDEAD, 20); u.rotation.y = deg_to_rad(float(a.get("turn", "20"))); if u.def.has("ward"): u.shine(0.0)
			if a.has("shut"): u.puppet.param("seed", -1.0)
			L.append(u)
		main.hud.root.visible = false; var cam := Camera3D.new(); cam.fov = float(a.get("fov", "40")); add_child(cam); cam.current = true; var hi := float(a.get("h", "1.0")); cam.look_at_from_position(c + Vector3(float(a.get("cx", "0")), hi + .25, float(a.get("cd", "7"))), c + Vector3(float(a.get("cx", "0")), hi, 0))
		for q in 20: await get_tree().process_frame
		if a.has("spout"):
			for u: Unit in L: u.spout()
			for q in int(a.spout):
				if q == int(a.spout) - 12: get_viewport().disable_3d = false
				await get_tree().process_frame
			await grab(); get_tree().quit(); return
		for t: String in (a.get("t", "0") as String).split(","):
			for u: Unit in L:
				var cl: String = a.get("clip", ""); if cl == "atk": cl = u.def.atk[0]
				if a.has("tool"): u.puppet.hold(a.tool, "R")
				if cl != "": u.puppet.play(cl, 1.0, 0, true); u.puppet.anim.seek(float(t), true); u.puppet.anim.pause()
			for q in 12: await get_tree().process_frame
			await grab()
		get_tree().quit(); return
	if w == "quiet":
		## t=town views=x,y,z:x,y,z in paces from the middle of it
		main.life.evt = 1e9; main.patrol = 1e9; var c: Vector3 = main.where(a.t); for k in main.camps: Game.put("camp_" + k)
		for k in ["w1", "w2", "w3", "w4", "w6", "gate", "tip_stay", "tip_rest"]: Game.put(k)
		Game.put("fallen%d" % int(Data.QUIET[a.t].land)); main.taint(c, 90, 1000); p.global_position = main.world.ground(c + Vector3(0, 0, 3)); p.invuln = 1e9; get_viewport().disable_3d = true
		for i in 90: await get_tree().process_frame
		p.visible = false; Field.paused = true; main.hud.play.visible = false; var cam := Camera3D.new(); cam.fov = float(a.get("fov", "50")); cam.far = 1500; add_child(cam); cam.current = true
		for v in (a.views as String).split(";"):
			var o := []; for t in (v as String).split(":"): var q := (t as String).split(","); var g: Vector3 = c + Vector3(float(q[0]), 0, float(q[2])); g.y = main.world.h(g.x, g.z) + float(q[1]); o.append(g)
			cam.look_at_from_position(o[0], o[1]); main.quiet.talk = 0; for i in 14: await get_tree().process_frame
			await grab()
		get_tree().quit(); return
	if w == "windows":
		## n=how many, prop=house_b back=paces dx= h= : stand outside the houses nearest a place and look in
		main.life.evt = 1e9; main.set_process(false); Field.paused = true; p.visible = false; main.hud.play.visible = false; var cam := Camera3D.new(); cam.fov = float(a.get("fov", "40")); cam.far = 1500; add_child(cam); cam.current = true; var c: Vector3 = main.where(a.at); var L: Array = main.world.spots[a.get("prop", "house_b")].duplicate(); L.sort_custom(func(x, y): return x.origin.distance_to(c) < y.origin.distance_to(c))
		for k in int(a.get("n", "3")):
			var T: Transform3D = L[k]; var side := Vector3(float(a.get("dx", "0")), float(a.get("h", "1.9")), float(a.get("back", "8"))); var e: Vector3 = T * side; e.y = maxf(e.y, main.world.h(e.x, e.z) + 1.5); cam.look_at_from_position(e, T * Vector3(float(a.get("tx", "0")), float(a.get("ty", "2.6")), float(a.get("tz", "3")))); main.atmos.update(e, 1, true); p.global_position = main.world.ground(e)
			for i in 14: await get_tree().process_frame
			await grab()
		get_tree().quit(); return
	if w == "eye":
		## views=place:x,up,z:x,up,z;... : from one point to another, in paces right of and beyond a place, as seen facing the lake
		main.life.evt = 1e9; main.set_process(false); Field.paused = true; p.visible = false; main.hud.play.visible = false; Game.level = 30; var cam := Camera3D.new(); cam.fov = float(a.get("fov", "60")); cam.far = 1500; add_child(cam); cam.current = true
		for v in (a.views as String).split(";"):
			var q := (v as String).split(":"); var c: Vector3 = main.where(q[0]); var u := -Vector3(c.x, 0, c.z).normalized() if c.length() > 60 else Vector3(0, 0, 1); var r := Vector3(u.z, 0, -u.x); var o := []
			for i in [1, 2]: var t := q[i].split(","); var g: Vector3 = c + r * float(t[0]) + u * float(t[2]); g.y = maxf(main.world.h(g.x, g.z), 0.0) + float(t[1]); o.append(g)
			cam.look_at_from_position(o[0], o[1]); main.atmos.update(o[0], 1, true); main.wild.update(o[0], .5)
			for i in int(a.get("fr", "14")): await get_tree().process_frame
			await grab(); print("EYE ", n, " ", v)
		get_tree().quit(); return
	if w == "tour":
		for f in Game.flags.keys(): if (f as String).begins_with("camp_"): Game.flags.erase(f)
		main.life.evt = 1e9; main.set_process(false); Field.paused = true; p.visible = false; main.hud.play.visible = false; Game.level = 30
		var off: String = a.get("off", ""); if off.contains("wild"): main.wild.visible = false
		if off.contains("chars"): for q in main.find_children("*", "Puppet", true, false): q.visible = false
		if off.contains("props"): for q in main.world.nodes: for m in main.world.nodes[q]: m.visible = false
		for k in (a.places as String).split(","):
			var c: Vector3 = main.where(k); var best := Vector3.ZERO; var bd := 1e9
			for rd in main.world.info.roads: for q in rd: var d := Vector2(q[0] - c.x, q[1] - c.z).length(); if d > 15 and d < 34 and absf(d - 22) < bd: bd = absf(d - 22); best = Vector3(q[0], 0, q[1])
			if best == Vector3.ZERO: best = c + Vector3(0, 0, 22)
			p.global_position = main.world.ground(best); p.yaw = atan2(best.x - c.x, best.z - c.z); p.pitch = -.06; p.dist = 1.0; p.camera(.1); p.camera(1.0); main.atmos.update(p.global_position, 1, true); main.wild.update(p.global_position, .5)
			for i in 14: await get_tree().process_frame
			await grab(); print("TOUR ", n, " ", k)
		get_tree().quit(); return
	if w == "sights":
		main.life.evt = 1e9; main.set_process(false); Field.paused = true; p.visible = false; main.hud.play.visible = false
		for k in (a.n as String).split(","):
			if a.has("sign"):
				var g: Dictionary = main.world.info.signs[int(k)]; var f := Vector3(sin(g.yaw), 0, cos(g.yaw)); p.global_position = main.world.ground(Vector3(g.x, 0, g.z) + f * 3.4); p.yaw = atan2(f.x, f.z); p.pitch = .12; p.dist = .8; p.camera(.1); p.camera(1.0); main.atmos.update(p.global_position, 1, true)
				for i in 10: await get_tree().process_frame
				await grab(); continue
			var q: Dictionary = main.world.info.sights[int(k)]; var c := Vector3(q.x, 0, q.z); var best := Vector3.ZERO; var bd := 1e9
			for rd in main.world.info.roads: for r in rd: var d := Vector2(r[0] - c.x, r[1] - c.z).length(); if d < bd: bd = d; best = Vector3(r[0], 0, r[1])
			if bd > 24: best = c + Vector3(0, 0, 11)
			var v := (best - c).normalized() * maxf(bd, 10.5) if bd <= 24 else best - c; best = main.world.ground(c + v); p.global_position = best; p.yaw = atan2(v.x, v.z); p.pitch = -.08; p.dist = 1.0; p.camera(.1); p.camera(1.0); main.atmos.update(best, 1, true); main.wild.update(best, .5)
			for i in 14: await get_tree().process_frame
			print("SIGHT ", k, " ", q.k); await grab()
		get_tree().quit(); return
	if w == "ending_b":
		var u := Field.spawn("mother", main.where("mother"), 1, 5); await main.director.ending_b(u); get_tree().quit(); return
	if w == "ward": await main.director.ward(main.ward(a.at)); get_tree().quit(); return
	p.control = true; p.yaw = deg_to_rad(float(a.get("yaw", "0"))); p.pitch = deg_to_rad(float(a.get("pitch", "-10"))); p.facing = p.yaw + PI; p.dist = float(a.get("dist", "5")); Game.skills = {"lance": 1, "blast": 2, "armor": 1, "legion": 3, "drain": 1, "frenzy": 1, "host": 1, "stitch": 1}; Game.bar = ["lance", "blast", "drain", "frenzy", "host"]; Game.xp = 700; Game.souls = 431; Game.points = 2
	for k in (a.get("army", "") as String).split(",", false): var src: String = {"zombie": ["peasant", "woman", "peasant2"].pick_random(), "skeleton": "guard", "skeleton_archer": "archer", "wraith": "priest", "revenant": "knight", "bone_hound": "hound"}.get(k, "peasant"); var per := Data.person(src); Game.roster.append({"kind": k, "src": src, "name": per.name, "epi": per.epi, "lv": 0, "kills": randi() % 17, "id": Game.next_id}); Game.next_id += 1
	Game.lts = Array((a.get("lts", "") as String).split(",", false)); Game.lt_on = Game.lts.slice(0, 2); Field.muster(p.global_position); for u in Field.allies(): u.global_position = main.world.ground(p.global_position + Field.spot(u.idx, p.facing) * Vector3(1, 0, 1))
	var i := 0
	for l in (a.get("foes", "") as String).split("", false): var f := Vector3(0, 0, -1).rotated(Vector3.UP, p.yaw); var s := Vector3(f.z, 0, -f.x); var u := Field.spawn(Data.LETTER[l], p.global_position + f * (float(a.get("fd", "9")) + (i % 3) * 1.8) + s * (i - 3) * 1.9, 1, int(a.get("flv", "8"))); u.awake = true; i += 1
	if a.has("safe"): p.invuln = 1e9
	Game.changed.emit(); if a.has("cast"): p.ess = 200
	if a.has("storm"): main.wild.storm = 1.0; main.wild.storm_t = 999
	if a.has("champ"):
		var cu := Field.spawn(Data.CHAMPIONS[a.champ][2], p.global_position + Vector3(0, 0, -1).rotated(Vector3.UP, p.yaw) * 6.5, 1, 9, {"name": Data.CHAMPIONS[a.champ][0], "epi": ""}); cu.make_champion(a.champ); cu.rotation.y = p.yaw; cu.root_t = 99; cu.think = 99; main.life.champs[a.champ] = cu
	if a.has("ranks"):
		var ri := 0
		for u in Field.allies():
			if u.entry.has("id") and not u.def.get("lt", false): u.credit([0, 9, 26][ri % 3]); ri += 1
	for k in int(float(a.get("secs", "1.5")) * 20):
		var tq := Time.get_ticks_msec(); var dq := Engine.get_frames_drawn(); await get_tree().process_frame; pass
		if a.has("cast") and k == int(a.get("ct", "10")): p.cast(a.cast)
		if a.has("raise") and k == 8: for c in Field.corpses.duplicate(): Field.raise(c, true)
		if a.has("kill") and k == 3: for u in Field.foes_of(0): u.die(p)
	if a.has("hit"):
		var hf: Array = Field.foes_of(0); if hf.size() > 0: p.invuln = 0; p.take(Game.max_hp() * .15, hf[0]); p.shield = 0
		main.hud.hurt_from(p.yaw + 2.4, .9); main.hud.hit_mark(true, false); main.hud.mark = 5.0
	if a.has("book"): main.menu.book(a.book)
	if a.has("read"): main.menu.letter(int(a.read))
	if a.has("altar"): main.menu.altar()
	if a.has("chatter"):  # everything speaking at once
		for t in ["+2 skill points", "Deed:  All Six of Them.   +1400 souls", "Captain Gale is yours, and costs no command"]: Game.toast.emit(t, "soul")
		main.hud.subtitle("Captain Harriet Gale", "I have sent the others home. It is only me, and the Second Wind. Come on, then. Come on, old girl. I do know that you can hear me, and I do know that it is not your fault.", 9.0); for k in 24: await get_tree().process_frame
	if a.has("pause"): main.menu.settings(func(): pass)
	for k in 3: await get_tree().process_frame
	await grab(); get_tree().quit()
var dbg := 0; var ld := -1; var said := 0
func _process(_d):
	if not main.auto.has("dbg"): return
	dbg += 1; var d := Engine.get_frames_drawn()
	if d == ld and said < 6: said += 1; print("  STALL frame ", dbg, " drawn ", d, " can_draw ", DisplayServer.window_can_draw(), " loop ", RenderingServer.render_loop_enabled, " mode ", DisplayServer.window_get_mode(), " paused ", get_tree().paused, " focus ", DisplayServer.window_is_focused(), " lowproc ", OS.low_processor_usage_mode, " mouse ", Input.mouse_mode)
	ld = d
