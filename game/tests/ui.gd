extends Node
var main: Node
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Game.has("again"): await main.begin(false); print("returned to title and continued: level ", Game.level); get_tree().quit(); return
	main.director.fast = true; await main.begin(true); for i in 5: await get_tree().process_frame
	var h: Hud = main.hud; var vs := get_viewport().get_visible_rect().size; print("view ", vs, " hud root ", h.root.size, " health orb ", h.hp.global_position, " quest ", h.q_t.global_position, " compass ", h.comp.global_position)
	for pg in ["skills", "horde", "relics", "journal", "map"]:
		main.menu.book(pg); for i in 3: await get_tree().process_frame
		var out := []; for c in main.menu.root.find_children("*", "Control", true, false): if c.is_visible_in_tree() and c.size.x > 0 and (c is Button or c is Label) and not c.get_parent() is ScrollContainer: var r: Rect2 = c.get_global_rect(); if r.position.x < -1 or r.position.y < -1 or r.end.x > vs.x + 1 or (r.end.y > vs.y + 1 and not _scrolled(c)): out.append([c.get_class(), c.text.left(20), r])
		print(pg, " off-screen: ", out.slice(0, 4)); main.menu.close()
	for m in ["altar", "pause", "controls"]:
		main.menu.call(m); for i in 3: await get_tree().process_frame
		print(m, " panel ", _panel())
	main.menu.settings(func(): pass); for i in 3: await get_tree().process_frame
	print("settings ", _panel()); main.menu.close(); Game.put("again"); Game.save_game(); get_tree().paused = false; get_tree().reload_current_scene()
func _scrolled(c: Node) -> bool:
	while c:
		if c is ScrollContainer: return true
		c = c.get_parent()
	return false
func _panel(): for c in main.menu.root.find_children("*", "PanelContainer", true, false): return c.get_global_rect()
