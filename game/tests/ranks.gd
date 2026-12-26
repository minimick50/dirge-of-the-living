extends Node
# orders for part of the horde: each rank does as it is told and no more, one order for all still works, the recall gathers everybody
var main: Node; var bad := 0
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func far(n: int, q: Vector3) -> float: return Field.allies().filter(func(u): return u.squad == n).reduce(func(a, u): return maxf(a, u.global_position.distance_to(q)), 0.0)
func _ready():
	main.director.fast = true; await main.begin(true); var p: Player = Game.player; Game.level = 26; Game.step = 12; p.invuln = 1e9; main.life.evt = 1e9; main.patrol = 1e9; main.notice.due = 1e9
	for c in main.camps: Game.put("camp_" + c)
	for k in ["skeleton", "zombie", "revenant", "skeleton_archer", "skeleton_archer", "bone_hound", "palerider"]: Game.roster.append({"kind": k, "src": "guard", "name": "N", "epi": "", "lv": 0, "kills": 0, "id": 900 + Game.roster.size()})
	var at: Vector3 = main.world.ground(main.where("harrow") + Vector3(0, 0, 62)); p.global_position = at; Field.muster(at); await wait(1.0); var n := Field.ranks(); ok(n == [7, 3, 2, 2], "three ranks: %s" % str(n)); ok(not Field.split(), "one order to begin with")
	p.choose(); ok(Field.who == 1, "the front rank listens"); p.order("hold"); ok(Field.split() and Field.orders[0].o == "hold" and Field.orders[1].o == "follow", "   and only they hold"); await wait(.1); ok(main.hud.ord.text.contains("front holding") and main.hud.ord.text.contains("back following"), "   and it says so: " + main.hud.ord.text)
	p.global_position = main.world.ground(at + Vector3(0, 0, 30)); await wait(7.0); ok(far(1, at) < 12, "   the front stayed (%d)" % int(far(1, at))); ok(far(2, p.global_position) < 14 and far(3, p.global_position) < 14, "   the rest came along (%d, %d)" % [int(far(2, p.global_position)), int(far(3, p.global_position))])
	p.choose(); ok(Field.who == 2, "then the back"); p.choose(); ok(Field.who == 3, "then the runners"); Field.tell("attack", at + Vector3(24, 0, 0)); await wait(1.5); ok(Field.orders[2].o == "attack" or far(3, at + Vector3(24, 0, 0)) < 14, "   and only they go"); ok(Field.orders[1].o == "follow" and Field.orders[0].o == "hold", "   the others keep their orders"); await wait(6.0); ok(Field.orders[2].o == "follow", "   and they come back when it is done")
	p.choose(); ok(Field.who == 0, "then everyone"); p.order("follow"); ok(not Field.split(), "one order for all")
	p.choose(); p.order("hold"); p.recall_cd = 0; p.recall(); ok(not Field.split() and Field.who == 0, "the recall is for everybody"); await wait(.5); ok(far(1, p.global_position) < 14, "   and they are here")
	for u in Field.allies(): if u.squad == 2: u.crumble()
	await wait(.3); p.choose(); p.choose(); ok(Field.who == 3, "nobody in the back rank: it is passed over")
	var foe := Field.spawn("guard", p.global_position + Vector3(0, 0, 12), 1, 5); Field.who = 1; Field.tell("attack", foe.global_position, foe); foe.take(1e9, p); await wait(.8); ok(Field.orders[0].u == null or not is_instance_valid(Field.orders[0].u) or Field.orders[0].u.dead, "a dead target is let go"); print("RESULT failures: ", bad); get_tree().quit()
