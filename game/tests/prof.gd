extends Node
# which part of a frame costs what, by switching parts off (nothing drawn)
var main: Node
func run(t: String):
	for i in 40: await get_tree().process_frame
	var t0 := Time.get_ticks_usec(); for i in 400: await get_tree().process_frame
	print("PROF %-34s %5.2f ms a frame, %d units" % [t, (Time.get_ticks_usec() - t0) / 400000.0, Field.units.size()])
func _ready():
	OS.low_processor_usage_mode_sleep_usec = 1; Engine.max_fps = 0; main.director.fast = true; await main.begin(true); var w: World = main.world; var p: Player = Game.player; Game.level = 30; Game.step = 9; Game.put("cmd_bonus", 12); Game.skills["legion"] = 6; main.state = "play"; p.invuln = 1e9
	var k := ["zombie", "skeleton", "skeleton_archer", "bone_hound", "skeleton", "wraith", "revenant"]; var i := 0
	while Game.used() + int(Data.UNITS[k[i % 7]].cost) <= Game.command(): Game.roster.append({"kind": k[i % 7], "src": "guard", "name": "x", "epi": "", "lv": 0, "kills": 0, "id": i}); i += 1
	p.global_position = w.ground(main.where(main.auto.get("at", "harrow")) + Vector3(0, 0, 14)); Field.muster(p.global_position); main.life.think = 0; await get_tree().create_timer(1.0).timeout
	await run("everything"); await run("everything again")
	Field.set_process(false); await run("no unit thinking"); 
	for u in Field.units: u.puppet.anim.active = false
	await run("and no animation"); main.hud.set_process(false); await run("and no HUD"); main.set_process(false); await run("and no world director"); p.set_process(false); await run("and no player"); w.set_process(false); await run("and no terrain or grass upkeep"); get_tree().quit()
