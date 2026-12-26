extends Node
var main: Node
func _ready():
	var bad := 0
	for a in [["moor", 3.5, .4, "battle", 1.2], ["battle", 1.2, .3, "moor", 3.5], ["moor", 3.5, 1.0, "dead", 3.5], ["dead", 2.0, .1, "boss", .6]]:
		Sfx.play_music(a[0], a[1]); await get_tree().create_timer(a[2]).timeout; Sfx.play_music(a[3], a[4])
		while Sfx.coming != "": await get_tree().process_frame
		await get_tree().create_timer(6).timeout
		var p: AudioStreamPlayer = Sfx.music[0]; var ok: bool = p.playing and p.volume_db > -1 and not Sfx.music[1].playing; print("ok    " if ok else "FAIL  ", a[0], " then ", a[3], " after ", a[2], " s: playing ", p.playing, " at ", snappedf(p.volume_db, .1), " dB"); bad += int(not ok)
	var id: String = Sfx.lines.keys()[0]; Sfx.say(id)
	while Sfx.waiting != "": await get_tree().process_frame
	await get_tree().create_timer(.6).timeout; var d := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")); Sfx.hush(); await get_tree().create_timer(2.0).timeout; var u := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")); print("ok    " if u - d > 8 else "FAIL  ", "music sits %.1f dB lower while someone speaks" % (u - d)); print("RESULT failures: ", bad + int(u - d <= 8)); get_tree().quit()
