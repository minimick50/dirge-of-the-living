extends Node
# awkward moments a careful player would never cause and a real one will
var main: Node; var bad := 0
func ok(c: bool, t: String): print(("ok    " if c else "FAIL  ") + t); bad += int(not c)
func wait(t: float): await get_tree().create_timer(t, false).timeout
func until(f: Callable, t := 20.0) -> bool:
	while t > 0 and not f.call(): await get_tree().process_frame; t -= get_process_delta_time()
	return t > 0
func _ready():
	main.director.fast = true; await main.begin(true); var p: Player = Game.player; var w: World = main.world; Game.level = 12; Game.skills = {"lance": 1, "blast": 3, "mass": 3, "legion": 3, "puppet": 1}; Game.changed.emit(); p.control = true
	# blowing up a boss's body before its scene
	Game.step = 2; p.global_position = w.ground(main.where("hale") + Vector3(0, 0, 9)); await main.start_boss("hale"); await wait(.3); var b: Boss = main.bosses["hale"]; b.phase = 2; b.hp = 1; b.take(50, p); await wait(.2); p.aim_point = b.global_position; p.aim_unit = null; p.ess = 200; p.cds = {}; p.cast("blast"); p.near_corpse = b; p.raise_dead()
	ok(await until(func(): return Game.has("boss_hale") and main.boss_live == "", 60), "boss body cannot be blown up or raised early; scene still plays"); ok("d_hale" in Game.lts, "and he still joins you")
	# dying during a boss fight while the horde lands the last blow
	Game.step = 6; p.global_position = w.ground(main.where("elowen") + Vector3(0, 0, 9)); await main.start_boss("elowen"); await wait(.3); b = main.bosses["elowen"]; p.invuln = 0; p.shield = 0; p.take(1e6, b); await wait(.2); ok(p.dead and main.dying, "you can die to a boss"); b.take(1e6, null); ok(not b.dead, "the boss cannot die while you are down"); main.travel(0); ok(p.dead, "no travelling while dead")
	ok(await until(func(): return not p.dead and not main.dying, 20) and main.boss_live == "", "you wake at a waystone and the fight is reset"); await wait(.5); ok(p.control and p.hp > Game.max_hp() * .9, "awake with full health and in control")
	p.global_position = w.ground(main.where("elowen") + Vector3(0, 0, 9)); await main.start_boss("elowen"); ok(is_instance_valid(main.bosses["elowen"]) and main.boss_live == "elowen", "the fight can be started again"); p.global_position = w.ground(main.where("start")); await wait(1.2); ok(main.boss_live == "", "walking away resets the boss")
	# saving mid-fight and loading
	p.global_position = w.ground(main.where("elowen") + Vector3(0, 0, 9)); await main.start_boss("elowen"); Game.save_game(); await main.begin(false); p = Game.player; await wait(1.5); ok(main.boss_live == "elowen" and p.control, "a save made mid-fight loads back into the fight"); b = main.bosses["elowen"]; b.phase = 2; b.hp = 1; b.take(50, p); ok(await until(func(): return Game.has("boss_elowen"), 60), "which can then be won")
	await wait(.6)
	# E picks whatever is nearest: a body or a thing
	Field.muster(p.global_position); for u in Field.units.duplicate(): u.remove()
	for c in Field.corpses.duplicate(): c.remove()
	Game.roster.clear(); var m: Vector3 = main.where("mill0"); var t: Dictionary = main.things.filter(func(q): return q.text is String and q.text == "Burn the mill")[0]; Game.put("camp_mill0"); Game.step = 4; p.global_position = w.ground(t.pos + Vector3(2.5, 0, 0)); p.ess = 200; var g := Field.spawn("peasant", p.global_position + Vector3(.5, 0, 0), 1, 3); g.die(p); await wait(.4); p.hands(.016)
	ok(p.near.is_empty() and p.near_corpse == g, "standing on a body, E raises it"); Field.raise(g); await wait(.3); p.hands(.016); ok(not p.near.is_empty() or not t.on.call(), "body gone, E is for the mill")
	# champions cannot be charmed
	var ch := Field.spawn("guard", p.global_position + Vector3(4, 0, 0), 1, 5, {"name": "X", "epi": ""}); ch.make_champion("ch1"); p.aim_unit = ch; p.cds = {}; p.ess = 200; p.cast("puppet"); ok(ch.team == 1, "champions refuse to be puppets"); ch.remove()
	# many corpses at once with a small command
	for i in 30: var q := Field.spawn("guard", p.global_position + Vector3(sin(i) * 4, 0, cos(i) * 4), 1, 5); q.die(p)
	await wait(.3); p.ess = 1e5; p.near_corpse = Field.corpse_near(p.global_position, 5); p.raise_dead(); await wait(1.0); ok(Game.used() <= Game.command() and Game.used() >= Game.command() - 1, "mass raising stops at your command: %d of %d" % [Game.used(), Game.command()]); p.near_corpse = Field.corpse_near(p.global_position, 9); var n0 := Game.roster.size(); p.raise_dead(); await wait(.6); ok(Game.roster.size() == n0, "a full command refuses more")
	await wait(1.5); for i in 60: var q := Field.spawn("peasant", p.global_position + Vector3(sin(i) * 7, 0, cos(i) * 7), 1, 5); q.die(null)
	await wait(1.0); ok(Field.corpses.size() <= 46, "old bodies are cleared away: %d left" % Field.corpses.size())
	for i in 40: main.menu.book(["skills", "horde", "relics", "journal", "map"][i % 5]); await get_tree().process_frame; main.menu.close()
	ok(not get_tree().paused and p.control, "opening and closing menus quickly leaves you in control")
	# falling asleep at the title and coming back
	Sfx.ambience("wind", true); print("RESULT failures: ", bad); get_tree().quit()
