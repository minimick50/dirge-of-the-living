extends Node
# The villages. v=0..3, part=day|talk|favours|walk|caught|open|last|listen|games|after
var main: Node; var bad := 0; var p: Player; var V: Village; var v := 0
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t).timeout
func until(f: Callable, t := 20.0) -> bool:
	while t > 0 and not f.call(): await wait(.1); t -= .1
	return f.call()
func words(t: Dictionary) -> String: return "" if t.is_empty() else (t.text.call() if t.text is Callable else t.text)
func near(at: Vector3) -> Dictionary: p.global_position = at; await wait(.12); return main.nearest_thing(p.global_position)
func beside(f: Dictionary) -> Vector3: var a: Puppet = f.a; var u := Vector3(sin(a.rotation.y), 0, cos(a.rotation.y)); var s: Vector2 = main.world.push(Vector2(a.global_position.x + u.x * 1.5, a.global_position.z + u.z * 1.5), .45); return main.world.at(s.x, s.y)
func plain() -> Callable: return func(k): return V.st(k) == 0
func slot_to(n: int):
	while V.slot != n: V._next("sat"); await until(func(): return not V.busy, 6.0)
	V.t = 0.0
func say(id: String, picks: Array): V.plan = picks.duplicate(); await V.talk(id); await wait(.05)
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); p = Game.player; V = main.village; v = int(main.auto.get("v", "0")); Game.level = int(main.auto.get("lv", "24")); Game.step = 12; p.invuln = 1e9
	for k in ["w1", "w2", "w3", "w4", "w6", "vil_met"]: Game.put(k); main.world.remove(k)
	for i in 5: Game.put("fallen%d" % i)
	for i in 5: Game.roster.append({"kind": ["skeleton", "zombie"][i % 2], "src": "guard", "name": "N%d" % i, "epi": "", "lv": 0, "kills": 0, "id": Game.next_id}); Game.next_id += 1
	for c in main.camps: if main.where(c).distance_to(V.mid(v)) < 90.0: Game.put("camp_" + c)
	p.global_position = V.gate(v); Field.muster(p.global_position); await wait(.4); await call("_" + str(main.auto.get("part", "day"))); print("RESULT failures: ", bad); get_tree().quit()
func come():
	Game.flags["vl_%d" % v] = 1; V._dress(v); await V.begin(v); await until(func(): return not V.busy and p.control, 8.0)
func _day():
	ok(words(await near(V.gate(v))).begins_with("Leave the gate"), "the last lamp: " + words(main.nearest_thing(p.global_position))); main.nearest_thing(p.global_position).call.call(); ok(await until(func(): return V.on == v and not V.busy and p.control, 25.0), "they came back"); ok(V.lived(v) and Field.allies().is_empty() and is_instance_valid(V.cloak) and not p.puppet.visible, "you have your hood up, and nobody with you")
	ok(V.folk.size() == V.ids(v).size() and V.kids.size() == 1, "%d people and a child" % V.folk.size()); ok(main.world.corrupt(V.mid(v).x, V.mid(v).z) < .05, "and the grass is green")
	for s in 4:
		await slot_to(s); var L := []
		for id in V.folk:
			var g: Dictionary = V.goal(id); var c := V.way(V.gate(v), g.p); var q: Vector3 = c[-2] if c.size() > 1 else V.gate(v); if q.distance_to(g.p) > 3.4 or c.size() < 2: L.append("%s %.1f" % [id, q.distance_to(g.p)])
			if V.folk[id].a.global_position.distance_to(g.p) > .3: L.append(id + " is not there")
			if s < 3 and not V.folk[id].a.anim.has_animation(g.clip): L.append(id + " " + g.clip)
			for o in V.folk: if o < id and V.folk[o].a.visible and V.folk[id].a.visible and V.folk[o].a.global_position.distance_to(V.folk[id].a.global_position) < .45: L.append("%s on top of %s" % [id, o])
		ok(L.is_empty(), "%s: everybody has somewhere to be, and a way to it   %s" % [Census.HOURS[s], ", ".join(L)])
	await slot_to(0); V.t = Village.SLOT - .2; await until(func(): return V.slot == 1, 3.0); var M := V.folk.values().filter(func(f): return f.st == "go").size(); ok(M > int(v != 2), "%d of them put it down and walk" % M); ok(await until(func(): return V.folk.values().all(func(f): return f.st == "at"), 60.0), "and get there: %s" % ", ".join(V.folk.keys().filter(func(k): return V.folk[k].st != "at")))
	var b: Array = V.bits_.filter(func(q): return q.on.call()); ok(not b.is_empty(), "%d places to sit" % b.size()); var w := V.slot; b[0].call.call(); ok(await until(func(): return V.slot == w + 1 and not V.busy, 6.0), "sat down until the evening")
	V.over(); ok(await until(func(): return V.on < 0 and not V.busy and p.control, 8.0), "and home"); ok(Field.allies().size() == 5 and p.puppet.visible and main.atmos.override.is_empty() and V.folk.is_empty(), "with your hood down, and your dead about you"); await near(V.gate(v)); ok(words(main.nearest_thing(p.global_position)).begins_with("Put your hood up"), "you can go in again: " + words(main.nearest_thing(p.global_position)))
func _talk():
	await come(); var L := V.ids(v).filter(func(k): return not Census.FOLK[k].get("last", false))
	for id in V.ids(v):
		var q: Dictionary = Census.FOLK[id]; ok(Sfx.lines.has("v%sa" % id) and Sfx.stream("vo/v%sa" % id) != null and Sfx.lines.has("v%sb" % id) and (q.get("last", false) or Sfx.lines.has("v%sc" % id) and Sfx.stream("vo/v%sd" % id) != null), "%s has a voice" % q.n); if not V.can(id): ok(false, "cannot get at " + id); continue
		var t := await near(beside(V.folk[id])); if not t.text is Callable or not words(t).contains(q.what): print("            by %s there is: %s" % [id, words(t)])
		await say(id, [0, 9]); ok(V.knows(id, 0) and V.knows(q.about, 1) and Game.has("vm_" + id) and p.control and not main.director.on, "%s: said good morning, and asked about %s" % [q.n, Census.FOLK[q.about].n])
	ok(V.ids(v).all(func(k): return V.known(k) >= 2), "you know two things about all of them"); await slot_to(1); var id: String = L[0]; var q: Dictionary = Census.FOLK[id]; var F := Census.FAVOUR.keys().filter(func(k): return Census.FAVOUR[k].who == id).size() + int(q.has("bones") and V.slot in [1, 2]); var wrong := (int(q.yes) + 1) % 3; var was := V.sus
	await say(id, [F, wrong]); ok(V.st(id) == 0 and V.sus > was, "%s was not having that one" % q.n); await say(id, [F, 0]); ok(V.st(id) == 0, "and will not hear another one today"); Game.flags["vday_%d" % v] = 5; await say(id, [F, int(q.yes)]); ok(V.st(id) == 1, "but tomorrow: %s" % q.say[q.yes]); ok(V.objective().contains(q.n), V.objective())
func _walk():
	await come(); await slot_to(1); var L := V.ids(v).filter(func(k): return not Census.FOLK[k].get("last", false)); for k in L.slice(0, 3): Game.flags["vp_" + k] = 1; Game.flags["vf_" + k] = 7
	await slot_to(3); ok(await until(func(): return L.slice(0, 3).all(func(k): return V.folk[k].st == "at" and V.folk[k].a.visible), 40.0), "three of them are by the last lamp"); var n := Game.roster.size()
	for i in 3:
		var t := await near(beside(V.folk[L[i]])); ok(words(t).begins_with("Walk on"), words(t)); V.plan = [0 if i < 2 else 1]; await V.walk_out(L[i]); await wait(.1); ok(V.st(L[i]) == (2 if i < 2 else 4), "%s %s" % [Census.FOLK[L[i]].n, "is yours" if i < 2 else "went home"])
	ok(Game.roster.size() == n + 2 and Game.roster[-1].has("vid") and Game.roster[-1].seen == 9, "two more in the horde"); ok(V.dread(v) == 1 and V.spared(v) == 1, "and it has been noticed"); await slot_to(0); ok(V.day(v) == 1 and V.folk.size() == V.ids(v).size() - 2, "morning, and there are %d" % V.folk.size()); V.over(); await until(func(): return V.on < 0 and not V.busy, 8.0)
	var U: Array = Field.allies().filter(func(u): return u.entry.has("vid")); ok(U.size() == 2 and U.all(func(u): return u.kind == "neighbour" and u.puppet.kind == Census.FOLK[u.entry.vid].m and u.mhp > 50), "they look like themselves: %s" % ", ".join(U.map(func(u): return "%s, %s, %d life" % [u.entry.name, u.def.get("w", ""), int(u.mhp)]))); await wait(2.5); var T := Census.TIES.filter(func(q): return q[0] in L.slice(0, 2) and q[1] in L.slice(0, 2)); ok(T.is_empty() or U[0].tied > 1.0, "and they stand together: %.2f" % U[0].tied); ok(get_tree().get_nodes_in_group("state").any(func(m): return m is MeshInstance3D and m.has_meta("vil")), "it is still dressed")
	Game.save_game(); var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(Game.SAVE)); ok(int(d.flags["vp_" + L[0]]) == 2 and d.roster.any(func(e): return e.has("vid")), "and it is written down"); await main.begin(false); await wait(1.0); p = Game.player; ok(V.st(L[0]) == 2 and V.lived(v) and Field.allies().any(func(u): return u.entry.has("vid") and u.kind == "neighbour"), "and read back")
func _caught():
	await come(); await slot_to(1); var n := V.folk.size(); p.global_position = V.at(v, 0, 3); V.sus = 99.0; V.watch.clear(); V.found_out(); await wait(.6); ok(V.on < 0 and not V.hot.is_empty() and p.puppet.visible, "found out"); ok(V.hot.live.filter(func(u): return u.person.has("vid")).size() >= n - 2, "%d people running" % V.hot.live.filter(func(u): return u.person.has("vid")).size()); ok(Field.allies().size() == 5 and Game.has("vrang_%d" % v), "and your dead are up")
	await wait(1.0); ok(V.kids.is_empty() and not Field.units.any(func(u): return u.puppet.kind in ["boy", "posy"]), "the children are not out in it"); var u: Unit = V.hot.live.filter(func(x): return is_instance_valid(x) and x.person.has("vid") and not x.dead)[0]; var id: String = u.person.vid; u.die(p); await wait(.4); ok(V.st(id) == 3, "%s is dead" % Census.FOLK[id].n); p.ess = 999.0; var r := Field.raise(u, true); await wait(.2); ok(r != null and r.kind == "neighbour" and r.entry.get("vid", "") == id and V.st(id) == 2 and r.puppet.kind == Census.FOLK[id].m, "and up again, as themselves")
	p.global_position = main.where("crypt"); for a in Field.allies(): a.global_position = p.global_position
	V.think = 0; ok(await until(func(): return V.hot.is_empty(), 6.0), "and when you have gone, the rest come back"); ok(V.left(v).size() == V.ids(v).size() - 1, "%d of them" % V.left(v).size()); p.global_position = V.gate(v); main.fight_hold = 0; p.combat = 0; await wait(1.5); await V.begin(v); await until(func(): return not V.busy, 6.0); ok(V.on == v and V.folk.size() == V.ids(v).size() - 1, "and you can put your hood up again")
	p.bot = {"dir": Vector2.ZERO}; Input.action_press("order_attack"); await wait(1.4); Input.action_release("order_attack"); ok(V.on < 0 and not V.hot.is_empty(), "or take it down yourself, with Q")
func _open():
	Game.flags["vl_%d" % v] = 1; V._dress(v); for a in Field.allies(): a.remove()
	Game.roster.clear(); p.global_position = V.gate(v); V.think = 0; ok(await until(func(): return not V.hot.is_empty(), 5.0), "they are about their business"); var U: Array = V.hot.live.filter(func(u): return u.person.has("vid")); ok(U.size() == V.ids(v).size() and V.hot.calm, "%d of them, and not looking" % U.size()); await wait(3.0); ok(U.filter(func(u): return is_instance_valid(u) and u.puppet.current == u.job.clip).size() >= U.size() - 2, "and doing it: %s" % ", ".join(U.map(func(u): return u.puppet.current)))
	p.global_position = U[0].global_position + Vector3(3, 0, 0); V.think = 0; ok(await until(func(): return not V.hot.calm, 6.0), "until you walk in without your hood"); var n := 0
	for u in U: if is_instance_valid(u) and not u.dead: u.die(p); n += 1
	await wait(.6); ok(n == V.ids(v).size() and V.ended(v) and P_("gift") in Game.bag and Game.flags.get("vil_soft", 0) == 0, "nobody left in %s" % V.P(v).n)
func P_(k: String) -> String: return V.P(v)[k]
func _last():
	var L := V.ids(v); var z: String = L.filter(func(k): return Census.FOLK[k].get("last", false))[0]; var c := int(main.auto.get("c", "0")); await come(); await say(z, [1, 9]); ok(V.st(z) == 0, "not yet"); for k in L: if k != z: Game.flags["vp_" + k] = 2 if k != L[0] else 4
	V._all(); for k in V.folk.keys(): if k != z: V._off(k)
	for i in 3: ok(Sfx.stream("vo/v%sz%d" % [z, i + 1]) != null, "      a last thing to say")
	ok(V.dread(v) == 3 and V.label(z).begins_with("Sit down"), V.label(z)); var pts := Game.points; var n := Game.roster.size(); await say(z, [c]); await wait(.3); ok(V.st(z) == (2 if c == 0 else 4) and V.ended(v), "and that is all of them"); ok(P_("gift") in Game.bag and int(Game.flags.get("vil_soft", 0)) == 1 and Game.points > pts, "%s, and nobody raised their voice" % Data.ITEMS[P_("gift")].n); ok(Game.roster.size() == n + int(c == 0), "horde: %d" % Game.roster.size()); V.over(); await until(func(): return V.on < 0 and not V.busy, 14.0); await wait(.5); ok(not V.lived(v) and words(await near(V.gate(v))) == "", "nobody lives there")
func _listen():
	await come(); var H := Census.HEARD.filter(func(h): return h.v == v)
	for h in H:
		await slot_to(h.s); V._all(); await wait(.1); var c := V.at(v, h.at[0], h.at[1]); ok(V.markers().any(func(m): return m.pos.distance_to(c) < .5), "      it is marked"); var q := Vector3.INF; for k in 24: var a := k * .5; var s: Vector2 = main.world.push(Vector2(c.x + sin(a) * 4.0, c.z + cos(a) * 4.0), .45); if q == Vector3.INF and main.world.clear(main.world.at(s.x, s.y) + Vector3.UP, c + Vector3.UP, .5): q = main.world.at(s.x, s.y)
		p.global_position = q; p.vel_now = Vector3.ZERO; ok(await until(func(): return Game.has("vh_" + h.k), 12.0), "%s and %s, overheard" % [Census.FOLK[h.who[0]].n, Census.FOLK[h.who[1]].n]); ok(h.learn.all(func(l): return V.knows(l[0], l[1])), "      and understood"); for i in int(h.n): ok(Sfx.stream("vo/" + h.k + "abc"[i]) != null, "      line %d" % (i + 1)) if Sfx.stream("vo/" + h.k + "abc"[i]) == null else null
func go_to(at: Vector3, sprint := false, t := 40.0, r := 1.2) -> bool:
	var P := V.way(p.global_position, at)
	while t > 0 and p.global_position.distance_to(at) > r and not P.is_empty():
		if Vector2(P[0].x - p.global_position.x, P[0].z - p.global_position.z).length() < .7 and P.size() > 1: P.pop_front()
		var d: Vector3 = P[0] - p.global_position; p.yaw = atan2(-d.x, -d.z); p.bot = {"dir": Vector2(0, -1), "sprint": sprint}; await wait(.03); t -= .03
	p.bot = {}; p.vel_now = Vector3.ZERO; return p.global_position.distance_to(at) <= r + .8
func _favours():
	await come(); await slot_to(1); V.watch.clear()
	for k in Census.FAVOUR:
		var F: Dictionary = Census.FAVOUR[k]; if F.v != v: continue
		await slot_to(1); V.plan = [1, 0]; V.sus = 0; for h in V.herd: if h.kind == "hound": h.global_position = V.at(v, 40, -40)
		V.start(k); await wait(.1); ok(not V.task.is_empty() and V.objective() != "", "%s: %s" % [k, V.objective()])
		match F.t:
			"carry":
				ok(await go_to(V.acts[0].pos), "      a way to it"); V.acts[0].call.call(); await wait(.1); ok(V.task.step == 1 and V.carry == F.hold, "      got it"); p.bot = {"dir": Vector2(0, -1), "sprint": true}; var sp := await until(func(): return V.task.step == 0, 3.0); p.bot = {}; ok(sp, "      and spilt it, running"); await wait(.3); ok(await go_to(V.acts[0].pos), "      back again"); V.acts[0].call.call(); await wait(.1); ok(await go_to(V.acts[0].pos, false, 60.0), "      and carried it, walking"); V.acts[0].call.call()
			"touch":
				if F.has("who_"): for w in F.who_: p.global_position = beside(V.folk[w]); ok(V.label(w).begins_with("Give"), V.label(w)); await V.talk(w)
				else: for a in V.acts.duplicate(): ok(await go_to(a.pos, true, 60.0, 1.8), "      a way to the trap"); a.call.call(); await wait(.1)
			"find": ok(await go_to(V.acts[0].pos, true, 60.0, 1.8), "      a way to him"); await V._hand(); await wait(.2); ok(await go_to(beside(V.folk["t1"]), false, 90.0, 2.4), "      and back, by the hand"); await until(func(): return V.task.has("back"), 8.0)
			"herd":
				var t := 100.0
				while t > 0 and not V.task.is_empty() and not V.task.has("back"):
					var B: Array = V.task.beasts.filter(func(b): return is_instance_valid(b) and not b.penned); if B.is_empty(): await wait(.2); continue
					var b: Beast = B[0]; var d: Vector3 = b.global_position - V.task.pen; d.y = 0; var z: Vector3 = main.world.ground(b.global_position + d.normalized() * 2.6); if p.global_position.distance_to(z) > 9.0: var w := V.way(p.global_position, z); if not w.is_empty(): z = w[0]
					var o := p.global_position; V.sus = 0; p.global_position = o.move_toward(z, .16); p.vel_now = Vector3.ZERO; await wait(.03); t -= .03; if p.global_position.distance_to(o) < .02 and o.distance_to(z) > .5: p.global_position = z
				ok(V.task.has("back"), "      all in, in %d seconds" % int(100.0 - t)); if not V.task.has("back"): for b in V.task.beasts: print("            ", b.global_position - V.mid(v), " in " if b.penned else " out ", b.scare, " pen ", V.task.pen - V.mid(v), " you ", p.global_position - V.mid(v))
		ok(V.task.has("back"), "      done"); if not V.task.has("back"): V._drop(); continue
		var W: String = F.who; p.global_position = beside(V._who(W)); if Census.KIDS.has(W): await V.talk_kid(W)
		else: await V.talk(W)
		ok(V.task.is_empty() and Game.has("vq_" + k) and F.learn.all(func(l): return V.knows(l[0], l[1])), "      and thanked"); if V.on < 0: ok(false, "found out"); return
func _games():
	await come(); await slot_to(2)
	for id in V.ids(v):
		var q: Dictionary = Census.FOLK[id]
		if q.has("bones"):
			main.menu.bones(id); ok(main.menu.page == "bones", "sat down with %s" % q.n); var n := 0
			while not main.menu.dice.is_empty() and n < 4000:
				n += 1; if not main.menu.dice.mine: await wait(.02); continue
				if main.menu.dice.run >= 18: main.menu._keep()
				else: main.menu._throw()
			ok(main.menu.page == "" and int(Game.flags.get("bones_n", 0)) > 0, "      a whole game"); await wait(.1); V.bones_over(id, true); ok(V.knows(id, 2), "      and something said over it")
		if q.has("dance"):
			V._all(); V.dance(id); ok(not V.ball.is_empty() and p.at_game == V, "dancing with %s" % q.n); p.bot = {"dance": true}; ok(await until(func(): return V.ball.is_empty(), 30.0), "      to the end"); p.bot = {}; ok(V.knows(id, 2) and p.at_game == null, "      in time"); V.dance(id); await until(func(): return V.ball.is_empty(), 30.0); ok(p.at_game == null and p.control, "      and once with two left feet")
func _after():
	Game.flags["vl_%d" % v] = 1; var L := V.ids(v); for k in L.slice(0, 6 if v < 2 else 5): Game.flags["vp_" + k] = 2; Game.roster.append(V.entry(k))
	Field.muster(p.global_position); V._dress(v); await wait(.3); var num := func(k: String) -> int: return get_tree().get_nodes_in_group("state").filter(func(m): return m is MeshInstance3D and m.mesh == Mats.prop_mesh(k)).size()
	ok(num.call("vl_ribbon") >= 3 and num.call("vl_missing") == 1 and num.call("vl_packed") == 2, "%d ribbons, a board and two carts" % num.call("vl_ribbon"))
	await V.begin(v); await until(func(): return not V.busy, 6.0); ok(V.watch.size() >= 3, "%d of the watch" % V.watch.size()); await slot_to(2); ok(V.folk.values().all(func(f): return f.goal.clip in ["pray", "idle"]), "nobody is dancing"); for k in V.folk: if V.grief(k): await say(k, [9]); await say(k, [9]); ok(Game.has("vg_" + k) or not Sfx.lines.has("v%sg" % k), "%s misses somebody" % Census.FOLK[k].n)
	for pg in ["people", "horde", "deeds", "map"]: main.menu.book(pg); await wait(.1); ok(main.menu.page == pg, "      the page of " + pg); main.menu.close()
	V.over(); await until(func(): return V.on < 0 and not V.busy, 8.0); await wait(2.2); ok(Game.has("vil_ties") or v == 2 or v == 3, "they knew each other"); main.menu.book("people"); await wait(.1); ok(main.menu.page == "people", "and it is in the book"); main.menu.close()
