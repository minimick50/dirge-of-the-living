extends Node
func _ready():
	var n := 0
	for d in ["res://src/", "res://tests/"]:
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"): var s = load(d + f); n += 1 if s and s.can_instantiate() else 0
	print("OK scripts: ", n); get_tree().quit()
