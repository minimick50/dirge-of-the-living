extends Node
# every cellar: go down, do what it wants, and come back up with it done and nothing left behind. from= to= way=0|1 (what you say, where there is something to say)
var main: Node; var bad := 0; var p: Player; var C: Cellar; var D: Deep; var way := 0
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func press(starts: String, all := false) -> int:
	var n := 0
	for t in main.things.duplicate():
		if not t.has("deep") or not t.on.call(): continue
		var x: String = t.text.call() if t.text is Callable else str(t.text)
		if x.begins_with(starts): p.global_position = t.pos; await wait(.15); t.call.call(); n += 1; await wait(.25); if not all: break
	return n
func kill(): for u in Field.units.duplicate(): if u.team == Data.HUMAN: u.take(1e9, p)
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); p = Game.player; C = main.cellar; D = main.deep; Game.step = 18; Game.level = 24; p.invuln = 1e9; main.patrol = 1e9; main.life.evt = 1e9; main.notice.due = 1e9; way = int(main.auto.get("way", "0")); main.auto["end"] = str(way)
	for c in main.camps: Game.put("camp_" + c)
	for i in range(int(main.auto.get("from", "0")), int(main.auto.get("to", "17")) + 1):
		Game.roster.clear(); for k in ["zombie", "zombie", "abomination", "wraith", "skeleton_archer", "skeleton_archer"]: Game.roster.append({"kind": k, "src": "guard", "name": "N", "epi": "", "lv": 0, "kills": 0, "id": Game.next_id}); Game.next_id += 1
		main.fight_hold = 0; p.global_position = main.world.ground(main.where("start")); await D.enter("cellar", i); await wait(.8); ok(D.on and not C.over, "%2d  %s" % [i, Data.CELLARS[i][0]]); var bad_ := 0; for u in Field.allies(): bad_ += int(absf(u.global_position.y - Deep.Y) > 2.0)
		ok(bad_ == 0 and p.control, "      everybody is standing on something"); var s0 := Game.souls
		match i:
			0: ok(await press("Carry", true) == 3, "      three sacks"); await press("Light")
			1:
				for k in 3: await press("Take some")
				await press("That is enough")
			2: await press("Leave them" if way == 0 else "Raise him")
			3: var kicked: int = await press("Kick", true); ok(kicked == 8 or kicked >= 4 and C.left() == 0, "      %d of eight barrels, %d of seven men left" % [kicked, C.left()]); await wait(1.2); ok(C.left() < 7, "      %d of seven still up" % C.left()); kill(); await wait(1.0)
			4: ok(await press("Look", true) == 9, "      nine")
			5: await press("Cut him"); await wait(1.0); ok(C.left() == 1, "      he gets down"); kill(); await wait(1.0)
			6: ok(await press("Open it", true) == 5, "      five"); kill()
			7:
				await press("Stand"); for k in 3: await wait(1.0); ok(C.left() >= 3, "      wave %d: %d" % [k + 1, C.left()]); kill(); await wait(2.6)
			8:
				p.global_position = C.at(0, 5); await wait(2.0); ok(not C.st.has("up"), "      nobody wakes")
				if way == 0: await press("Take what")
				else: C._rouse(); await wait(.5); ok(C.left() == 7, "      they all do"); kill(); await wait(1.0)
			9: ok(await press("Break", true) == 6, "      six"); await press("Read")
			10: for k in 3: await press_at(C.at([-4.6, 4.6, 0.0][k], [-1.0, -1.0, -5.4][k]), [2, 2, 2][k])
			11: await press("Read"); await press("Ask him")
			12:
				for k in ["vault0", "vault1", "vault2"]: Game.flags.erase(k)
				ok(await press("A l", true) == 3, "      three locks")
			13: await press("Take"); await wait(.5); ok(C.left() == 2, "      two of them breathe"); kill(); await wait(.6)
			14: await press("Knock"); await wait(1.0)
			15:
				ok(await press("Grab", true) == 5, "      five"); if way == 0: p.global_position = C.at(0, 13)
				p.invuln = 0; var h := p.hp; await wait(16.5); p.invuln = 1e9; ok((p.hp < h - 20.0) == (way == 1), "      %s" % ("it hurts" if way == 1 else "out in time"))
			16: await press("Talk"); await wait(1.0)
			17: await wait(3.0); await press("Take a piece")
		await wait(.8); ok(C.over and Game.has("cellar%d" % i), "      done   (+%d souls)" % (Game.souls - s0)); kill(); await wait(3.6); main.fight_hold = 0; await D.leave(); await wait(.4); ok(not D.on and not C.on and p.control, "      and out")
		main.fight_hold = 0; await D.enter("cellar", i); await wait(.4); ok(C.over and Field.units.filter(func(u): return u.team == Data.HUMAN).is_empty(), "      a second time there is nobody"); await wait(3.2); await D.leave(); await wait(.3)
	print("RESULT failures: ", bad); get_tree().quit()
func press_at(at: Vector3, n: int) -> void:
	for k in n:
		p.global_position = at; await wait(.1); var t: Dictionary = main.nearest_thing(at); if not t.is_empty(): t.call.call()
		await wait(1.0)
