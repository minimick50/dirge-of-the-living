extends Node
# the riders, the bell and the harpoon, living and dead
var main: Node; var bad := 0
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func clear():
	for u in Field.units.duplicate(): u.remove()
	for c in Field.corpses.duplicate(): c.remove()
func _ready():
	main.director.fast = true; await main.begin(true); var p: Player = Game.player; Game.level = 20; Game.step = 8; p.invuln = 1e9; main.life.evt = 1e9; main.patrol = 1e9; Game.roster.clear(); clear(); var o: Vector3 = main.where("oldchapel"); Game.put("camp_oldchapel"); p.global_position = main.world.ground(o + Vector3(0, 0, 14)); Field.tell("hold", p.global_position)
	var r := Field.spawn("outrider", p.global_position + Vector3(14, 0, 0), Data.HUMAN, 15); r.awake = true; r.target = p; ok(r.horse != null and r.puppet.position.y > .6 and r.horse.is_hound and r.horse.anim.has_animation("roar") and r.horse.anim.get_animation("walk").get_track_count() < 40, "an outrider sits up, on a horse that moves like one"); var charges := 0; var far := 0.0; var hit := false; p.invuln = -1; p.hp = Game.max_hp(); var was := false
	for i in 400:
		await get_tree().process_frame
		if not is_instance_valid(r): break
		if r.run_t > 0 and not was: charges += 1
		was = r.run_t > 0; far = maxf(far, r.flat(p.global_position)); hit = hit or p.hp < Game.max_hp() * .999; p.hp = Game.max_hp()
	p.invuln = 1e9; ok(charges >= 2 and far > 8.0 and far < 45.0, "%d charges, never further than %d paces, %s" % [charges, int(far), "you were hit" if hit else "you were missed"])
	var at := r.global_position; r.take(1e9, p); await wait(.6); ok(r.horse == null and r.dead, "off it comes, and the horse runs on"); await wait(1.6); ok(r.puppet.position.y < .05, "the rider is on the ground"); var d := Field.raise(r, true); ok(d.kind == "palerider" and d.horse and not d.horse.visible, "raised on foot"); await wait(2.6); ok(d.horse.visible and d.puppet.position.y > .6, "and mounts")
	var foe := []; for i in 4: foe.append(Field.spawn("guard", at + Vector3(9 + i * 1.5, 0, 6), Data.HUMAN, 14))
	Field.rally(); p.global_position = main.world.ground(at + Vector3(3, 0, 2)); var tt := 0.0
	while tt < 20.0 and not foe.any(func(u): return not is_instance_valid(u) or u.dead or u.hp < u.mhp): await wait(.25); tt += .25
	var down := foe.filter(func(u): return not is_instance_valid(u) or u.dead or u.hp < u.mhp).size(); ok(down >= 1, "the Pale Rider has met %d of 4" % down); clear()
	var x := Field.spawn("sexton", p.global_position + Vector3(0, 0, 9), Data.HUMAN, 15); x.awake = true; x.skill_t = 0.0; Game.roster.clear(); for k in ["skeleton", "skeleton", "zombie", "revenant"]: var e := {"kind": k, "src": "guard", "name": "N", "epi": "", "lv": 0, "kills": 0, "id": Game.next_id}; Game.next_id += 1; Game.roster.append(e); Field.conscript(e, x.global_position + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)))
	x.mhp = 1e7; x.hp = 1e7; var low := 0
	for i in 200: await get_tree().process_frame; low = maxi(low, Field.allies().filter(func(u): return u.puppet.current == "kneel_idle").size())
	ok(low >= 2, "the bell tolls, and %d of the dead kneel" % low); x.hp = 1; x.take(1e9, p); await wait(.4); var k2 := Field.raise(x, true); ok(k2.kind == "knell", "he rings for you now"); k2.skill_t = 0; k2.mhp = 1e7; k2.hp = 1e7; foe.clear(); for i in 4: foe.append(Field.spawn("guard", k2.global_position + Vector3(sin(i * 1.5) * 3, 0, cos(i * 1.5) * 3), Data.HUMAN, 14))
	low = 0
	for i in 260: await get_tree().process_frame; low = maxi(low, foe.filter(func(u): return is_instance_valid(u) and u.puppet.current == "cower").size())
	ok(low >= 2, "and %d of the living forget themselves" % low); clear(); Game.roster.clear()
	p.global_position = main.where("ws0"); await wait(.3); clear()
	var h := Field.spawn("harpooner", p.global_position + Vector3(0, 0, 11), Data.HUMAN, 15); h.awake = true; h.target = p; p.invuln = -1; p.hp = Game.max_hp(); var z := p.global_position; var pull := 0.0
	for i in 260:
		await get_tree().process_frame; pull = maxf(pull, p.global_position.distance_to(z)); p.hp = maxf(p.hp, 50.0)
	p.invuln = 1e9; ok(pull > .8, "a harpoon drags you %.1f paces" % pull); clear()
	Game.roster = [{"kind": "palerider", "src": "knight", "name": "R", "epi": "", "lv": 0, "kills": 0, "id": 9999}]; Field.muster(p.global_position); Game.put("boss_hale"); main.fight_hold = 0; await main.deep.enter("stair", 0, 1); await wait(1.0); var u: Array = Field.allies().filter(func(q): return q.kind == "palerider"); ok(u.size() == 1 and u[0].horse == null and u[0].def.idle == "idle_heavy", "underground everybody walks"); await main.deep.leave(); await wait(1.0); u = Field.allies().filter(func(q): return q.kind == "palerider"); ok(u.size() == 1 and u[0].horse != null, "and the horse is waiting outside")
	print("RESULT failures: ", bad); get_tree().quit()
