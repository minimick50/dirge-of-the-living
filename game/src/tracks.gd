class_name Tracks extends Node
## Where everybody has walked: grass and wheat lie down, snow and ash keep the mark, and it fades in a few minutes.
## A square of ground that moves with you, held as a picture that wraps round at its edges.

const N := 256; const STEP := .375  # texels to a side, metres to a texel
var bytes := PackedByteArray(); var tex: ImageTexture; var t := 0.0; var row := 0; var corner := Vector2i(1 << 20, 0)

func _ready() -> void: bytes.resize(N * N); tex = ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_R8, bytes)); RenderingServer.global_shader_parameter_set("trail_map", tex)
func reset() -> void: corner = Vector2i(1 << 20, 0)
func press(p: Vector3, r: float, k: int) -> void:
	var x := p.x / STEP; var z := p.z / STEP; var R := r / STEP
	for i in range(floori(z - R), ceili(z + R) + 1):
		for j in range(floori(x - R), ceili(x + R) + 1):
			var d := Vector2(j + .5 - x, i + .5 - z).length(); if d > R + .5: continue
			var q := posmod(i, N) * N + posmod(j, N); bytes[q] = mini(255, bytes[q] + int(k * clampf(R + .5 - d, 0, 1)))
func _process(dt: float) -> void:
	t -= dt; if t > 0 or Game.player == null or World.I == null or World.I.under >= 0: return
	t = .08; var p: Vector3 = Game.player.global_position; var c := Vector2i(floori(p.x / STEP), floori(p.z / STEP)) - Vector2i(N / 2, N / 2)
	if (c - corner).length() > N / 2: bytes.fill(0)  # somewhere else entirely
	else:  # what has just come in at one edge has gone out at the other
		for j in range(mini(c.x, corner.x), maxi(c.x, corner.x)): var x := posmod(j, N); for i in N: bytes[i * N + x] = 0
		for i in range(mini(c.y, corner.y), maxi(c.y, corner.y)): var z := posmod(i, N) * N; for j in N: bytes[z + j] = 0
	corner = c
	for i in 4:  # it stands up again, a few rows at a time
		var z := row * N; row = (row + 1) % N
		for j in N: if bytes[z + j] > 0: bytes[z + j] = maxi(0, bytes[z + j] - 3)
	if Game.player.speed_now > .4: press(p, .8 if Game.player.horse else .45, 90)
	for u in Field.units: if u.speed_now > .4 and not u.def.get("fly", false) and u.global_position.distance_squared_to(p) < 1900.0: press(u.global_position, u.radius, 70)
	tex.update(Image.create_from_data(N, N, false, Image.FORMAT_R8, bytes))
