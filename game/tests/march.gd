extends Node
# where a siege's attackers get to, and where they are held up
var main: Node
func _ready():
	main.director.fast = true; await main.begin(true); var N: Necro = main.necro; var p: Player = Game.player; Game.level = 14; Game.step = 8; Game.put("boss_hale"); p.invuln = 1e9; main.life.evt = 1e9; main.patrol = 1e9
	p.global_position = main.world.ground(N.altar + Vector3(3, 0, 3)); await get_tree().create_timer(.5, false).timeout; N.bell(); print("altar ", N.altar.round(), " gaps ", N._gaps().map(func(g): return int(rad_to_deg(g))))
	for w in 3:
		N.siege.rest = .05; await get_tree().create_timer(.4, false).timeout; var from := {}
		for u in N.foes(): from[u] = u.global_position.round()
		for t in 6:
			await get_tree().create_timer(4.0, false).timeout; var o := []
			for u in N.foes(): o.append("%d" % Vector2(u.global_position.x - N.altar.x, u.global_position.z - N.altar.z).length())
			print("wave ", w + 1, " t=", (t + 1) * 4, " dist ", " ".join(o), "  gates ", from.values().slice(0,3) if t == 0 else "")
		for u in N.foes(): if u.global_position.distance_to(N.altar) > 12: print("   held ", u.kind, " from ", from[u], " at ", u.global_position.round(), " route ", u.route.size(), " target ", u.target)
		for u in N.foes(): u.die(p)
		N._siege(.02); await get_tree().create_timer(.1, false).timeout
	get_tree().quit()
