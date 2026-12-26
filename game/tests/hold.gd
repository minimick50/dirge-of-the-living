extends "res://tests/bot.gd"
# a player who fights sieges for real: lv=14 clumsy=1 walls=2 . Says which wave ends it
var N: Necro; var over_ := false; var wave := 0; var from := 0.0; var had := 0.0
func _ready():
	var L := int(main.auto.get("lv", "14")); main.director.fast = true; Settings.shake = 0; await main.begin(true); p = Game.player; N = main.necro; Game.level = L; Game.points = L; Game.step = 8; Game.put("boss_hale"); Game.difficulty = int(main.auto.get("diff", "1")); main.life.evt = 1e9
	for s in ["blast", "marrow", "legion", "might", "flesh", "nova", "drain", "mass", "storm", "curse", "armor", "reap", "well"]:
		if Data.SKILLS.has(s):
			while Game.points > 0 and Game.rank(s) < 3 and Game.learn(s): pass
	Game.put("nb_wall", int(main.auto.get("walls", "1"))); Game.put("nb_pit", 3); p.hp = Game.max_hp(); p.ess = Game.max_ess(); p.global_position = main.world.ground(N.altar + Vector3(-3, 0, -5)); N.fill(); Field.muster(p.global_position); await get_tree().create_timer(.4, false).timeout; Engine.time_scale = 3; N.bell(); N.siege.wave = int(main.auto.get("w0", "0")); from = Game.time
func _process(dt):
	if N == null or from == 0.0 or over_: return
	sim += dt; p.bot.clear()
	if N.siege.is_empty() or p.dead or main.dying or sim > 460: over_ = true; print("LEVEL ", Game.level, " ended in wave ", wave, " after ", int(sim), " s,  best ", int(Game.flags.get("siege_best", 0)), ",  souls ", Game.souls, ",  now level ", Game.level, " ", "you died" if p.dead or main.dying else "time" if sim > 460 else "the altar burned"); get_tree().quit(); return
	if N.siege.wave != wave: wave = N.siege.wave; print("wave ", wave, " at ", int(sim), " s  hp ", int(100 * p.hp / Game.max_hp()), "%  altar ", int(N.siege.hp), "  horde ", Field.allies().size(), "  foes ", N.foes().size())
	if p.hp < had - Game.max_hp() * .18: print("   hit for ", int(had - p.hp), " of ", int(Game.max_hp()), " at ", int(sim), " s by ", p.get_meta("by", "?"), "   foes in reach ", Field.within(p.global_position, 0, 20).map(func(u): return "%s%s %d" % [u.kind, "*" if u.get("elite") else "", int(u.dmg) if u is Unit else 0]))
	had = p.hp
	var f := N.foes(); var best: Unit = null; var bd := 1e9
	for u in f: var d: float = u.global_position.distance_to(p.global_position) + u.global_position.distance_to(N.altar) * .6; if d < bd: bd = d; best = u
	if best and best.global_position.distance_to(N.altar) < 44: fight(best)
	else:
		var c := Field.corpse_near(p.global_position, 30.0)
		if c and Game.used() < Game.command():
			walk(c.global_position)
			if p.global_position.distance_to(c.global_position) < 3 and p.raise_cd <= 0: p.near_corpse = c; p.bot["use"] = true
		elif p.global_position.distance_to(N.altar) > 9: walk(N.altar)
