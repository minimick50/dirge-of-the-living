extends Node
# a drawing of the ground at each shore, as seen facing the lake: # something in the way, ~ water, ^ steep, . free. For deciding where things go
var main: Node
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; main.director.fast = true; await main.begin(true); var S: Shore = main.shore; var W: World = main.world
	for k in Shore.ALL:
		print("== ", k, "  jetty ends ", S.quay(Shore.ALL.find(k)).distance_to(main.where(k))); var u := S.dir(k); var c: Vector3 = main.where(k); var r := Vector3(u.z, 0, -u.x)
		for z in range(34, -32, -2):
			var l := "%4d " % z
			for x in range(-32, 34, 2): var q := c + r * x + u * z; var v := Vector2(q.x, q.z); var h := W.h(v.x, v.y); l += "#" if W.push(v, .8).distance_to(v) > .01 else ("~" if h < -.05 else ("^" if W.grad(v.x, v.y).length() > .45 else "."))
			print(l)
		print("      -32    -24     -16     -8      0       8       16      24      32")
	get_tree().quit()
