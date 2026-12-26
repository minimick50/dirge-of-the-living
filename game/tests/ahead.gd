extends Node
# test=ahead : what has been loaded by the time the title is up, in the order that it was wanted: data/ahead.txt is this
var main: Node
func _ready():
	await main.warm(); var L: Array = []; for n in Mats.meshes: L.append("res://assets/props/%s.glb" % n)
	L.append("res://assets/chars/shades.res"); L.append("res://assets/chars/anims.glb"); for p in Puppet.scenes: L.append(p)
	var f := FileAccess.open("res://data/ahead.txt", FileAccess.WRITE); f.store_string("\n".join(L) + "\n"); f.close(); print("%d of them" % L.size()); get_tree().quit()
