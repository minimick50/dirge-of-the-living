extends Node
# test=voice : every line that anybody speaks can be spoken, starts at once, and is as long as it was said to be
var main: Node; var bad := 0; var n := 0
func ok(b: bool, s: String) -> void: print(("ok    " if b else "FAIL  ") + s); bad += int(not b)
func _ready():
	await get_tree().process_frame; var slow := 0; var off := 0; var mute := []; Sfx.voice.volume_db = -80
	for id in Sfx.lines:
		var t := Sfx.say(id); if t <= 0: mute.append(id); continue
		if not Sfx.speaking(): off += 1
		var f := Engine.get_process_frames(); while Sfx.waiting != "": await get_tree().process_frame
		var w := Engine.get_process_frames() - f; slow = maxi(slow, w); n += 1
		if not Sfx.voice.playing or absf(Sfx.voice.stream.get_length() - t) > .001: off += 1; print("   ", id, " ", t, " ", Sfx.voice.stream.get_length())
	ok(off == 0, "%d lines spoken, each as long as it says" % n); ok(mute.is_empty(), "nobody is left without a voice %s" % [mute]); print("      the slowest to begin took %d frames" % slow)
	Sfx.say("g3"); Sfx.hush(); await get_tree().create_timer(.3).timeout; ok(not Sfx.speaking(), "and hushed is hushed, even before it has begun")
	for m in ["town", "battle", "title"]: Sfx.play_music(m, .1)
	await get_tree().create_timer(3.0).timeout; ok(Sfx.music[0].playing and not Sfx.music[1].playing and Sfx.music[0].stream == Sfx.stream("mus_title"), "changing its mind three times, the music ends up on the last")
	print("RESULT failures: ", bad); get_tree().quit()
