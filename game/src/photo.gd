class_name Photo extends Camera3D
## Stop the world and look at it. WASD and Q/E fly, the wheel zooms, Enter saves a picture, P or Esc leaves.

var main: Node; var on := false; var home := Vector3.ZERO; var yaw := 0.0; var pitch := 0.0; var note: Label
func _ready() -> void: process_mode = Node.PROCESS_MODE_ALWAYS; far = 1500; attributes = CameraAttributesPractical.new()
func toggle() -> void:
	if on: _leave(); return
	if main.director.on or main.dying or main.menu.open: return
	on = true; var c: Camera3D = main.player.cam; global_transform = c.global_transform; fov = c.fov; home = main.player.global_position; var e := global_basis.get_euler(); yaw = e.y; pitch = e.x; main.hud.root.visible = false; current = true; get_tree().paused = true
	note = UI.label("WASD, Q, E  fly      wheel  zoom      Enter  save a picture      P  done", 20, Color(1, 1, 1, .7)); main.menu.add_child(UI.anchor(note, .5, 1, .5, 1, -400, -50, 400, -14)); note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
func _leave() -> void: on = false; main.shut = Engine.get_process_frames(); get_tree().paused = false; main.hud.root.visible = true; main.player.cam.current = true; note.queue_free()
func _input(e: InputEvent) -> void:
	if not on: return
	if e is InputEventMouseMotion: yaw -= e.relative.x * .0022 * Settings.sens; pitch = clampf(pitch - e.relative.y * .0022 * Settings.sens * (-1 if Settings.invert else 1), -1.5, 1.5)
	elif e is InputEventMouseButton and e.pressed: fov = clampf(fov + (-4 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 4 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else 0), 12, 95)
	elif e.is_action_pressed("photo") or e.is_action_pressed("menu"): get_viewport().set_input_as_handled(); _leave()
	elif e is InputEventKey and e.pressed and e.physical_keycode == KEY_ENTER: _save()
func _save() -> void:
	note.visible = false; await RenderingServer.frame_post_draw; var d := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES); if d == "": d = OS.get_user_data_dir()
	d = d.path_join("Bring Out the Dead"); DirAccess.make_dir_recursive_absolute(d); var f := d.path_join("dead-%s.png" % Time.get_datetime_string_from_system().replace(":", "-")); get_viewport().get_texture().get_image().save_png(f); note.text = "Saved to %s" % f; note.visible = true; Sfx.ui("page", -6)
func _process(dt: float) -> void:
	if not on: return
	var v := Vector3(Input.get_axis("left", "right"), float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q)), Input.get_axis("up", "down")); global_basis = Basis.from_euler(Vector3(pitch, yaw, 0)); var p := global_position + global_basis * v * dt * (14.0 if Input.is_action_pressed("sprint") else 5.0)
	if p.distance_to(home) < 60: p.y = maxf(p.y, World.I.h(p.x, p.z) + .3); global_position = p
