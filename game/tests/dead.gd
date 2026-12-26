extends Node
# calls on objects that no longer exist: the shipped engine must shrug, not fall over
var main: Node
func _ready():
	await main.begin(true); var got := 0
	for i in 400:
		var u: Variant = Field.spawn("guard", main.where("start"), 1, 3); var q: Variant = u; Field.drop(u); u.free(); var junk := []; for k in range(200, 4200, 8): var b := PackedByteArray(); b.resize(k); b.fill(0x41); junk.append(b)
		q.idle(); q.take(5.0, null); var r: Variant = q.eye(); got += int(r == null)
	print("DEAD survived 1200 calls on nothing, ", got, " of 400 came back empty"); get_tree().quit()
