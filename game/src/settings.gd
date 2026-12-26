extends Node
## Player options, saved to disk.
var quality := 2; var grass := 2; var scale := 1.0; var fullscreen := true; var vsync := true
var vol := {"Master": 0.9, "Music": 0.7, "Sfx": 0.9, "Voice": 1.0}
var adapt := true  # step detail down by itself when the picture stutters
var text := 0  # how big the letters are
var sens := 1.0; var invert := false; var subtitles := true; var shake := 1.0
const PATH := "user://settings.cfg"
const KEYS := ["quality", "grass", "scale", "fullscreen", "vsync", "vol", "sens", "invert", "subtitles", "shake", "adapt", "text"]
func _init() -> void:
	## the sound, and the furniture, travel in a file of their own, next to the game
	var p := OS.get_executable_path().get_base_dir().path_join("BringOutTheDead2.pck"); if FileAccess.file_exists(p): ProjectSettings.load_resource_pack(p)
	Ahead.start()
	inherit(OS.get_user_data_dir().get_base_dir().path_join("Dirge of the Living"))
static func inherit(old: String) -> int:
	## the game used to go by another name, and so did the folder that your saves are in
	var n := 0
	for f in ["save.json", "settings.cfg"]:
		if FileAccess.file_exists("user://" + f) or not FileAccess.file_exists(old.path_join(f)): continue
		if DirAccess.copy_absolute(old.path_join(f), OS.get_user_data_dir().path_join(f)) == OK: n += 1
	return n
func _ready() -> void:
	var c := ConfigFile.new(); var tall := DisplayServer.screen_get_size().y; if tall > 0 and tall <= 800 and OS.get_cmdline_user_args().is_empty(): text = 1  # a small screen wants larger print
	if c.load(PATH) == OK:
		for k in KEYS: set(k, c.get_value("o", k, get(k)))
		return
	## first run: start from what this machine is likely to manage
	match RenderingServer.get_video_adapter_type():
		RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU: quality = 1; grass = 1; scale = .77
		RenderingDevice.DEVICE_TYPE_CPU, RenderingDevice.DEVICE_TYPE_VIRTUAL_GPU: quality = 0; grass = 1; scale = .67
func lower() -> bool:
	## one step down the ladder; false when there is nothing left to give
	if scale > .99: scale = .77
	elif quality > 1: quality -= 1
	elif grass > 1: grass = 1
	elif scale > .7: scale = .67
	elif quality > 0: quality = 0
	elif scale > .55: scale = .5
	elif grass > 0: grass = 0
	else: return false
	apply_scale(); store(); return true
func apply_scale() -> void: get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if scale < .99 else Viewport.SCALING_3D_MODE_BILINEAR; get_viewport().scaling_3d_scale = scale
func store() -> void:
	var c := ConfigFile.new()
	for k in KEYS: c.set_value("o", k, get(k))
	c.save(PATH)
func apply_window() -> void:
	if DisplayServer.get_name() == "headless" or OS.get_cmdline_user_args().size() > 0: return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	apply_scale()
