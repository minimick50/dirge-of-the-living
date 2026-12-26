extends Node
# how the blight spreads over the graveyard, second by second
var main: Node
func _ready():
	main.director.fast = true; await main.begin(true); Game.step = 8; main.life.evt = 1e9; var w: World = main.world; var c: Vector3 = main.where("crypt"); Game.player.global_position = main.world.ground(c + Vector3(-4, 0, -14)); print("before ", w.blights); Game.put("boss_hale")
	for t in 12: await get_tree().create_timer(2.0, false).timeout; print(t * 2 + 2, " s  crypt ", snappedf(w.corrupt(c.x, c.z) if w.has_method("corrupt") else -1, .01), "  ", w.blights.map(func(b): return [int(b.x), int(b.z), int(b.r), int(b.goal)]))
	get_tree().quit()
