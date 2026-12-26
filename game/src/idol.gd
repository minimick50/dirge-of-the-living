class_name Idol extends Unit
## something that can be knocked down: a flag, a pair of eyes, somebody who is only light

signal felled
var body: Node3D; var foil := ""  # who goes through it like paper

func stand(prop: String, life_: float, h := 1.6) -> void:
	## prop: what it looks like. "" for nothing at all, or a dead hero's name to be made of light
	mhp = life_; hp = life_; tall = h
	if prop.begins_with("hall_"): puppet.visible = false; body = Mats.prop(prop); add_child(body)
	elif prop == "": puppet.visible = false
func tick(dt: float) -> void:
	invuln -= dt; curse -= dt; if poison > 0: poison -= dt; hp -= mhp * .012 * dt; if hp <= 0: die(null)
func idle() -> void: pass
func take(a: float, by: Node, o := {}) -> void: super(a * (9.0 if foil != "" and by is Unit and by.kind == foil else 1.0), by, o)
func die(_by: Node) -> void:
	if dead: return
	dead = true; hp = 0; felled.emit(); gone = true; Field.drop(self); var at := global_position; Fx.dust(at, 1.4, 18); Fx.ring(at, 3.0, Fx.HOLY, .5); Sfx.at("crumble", at, 1)
	if body: var tw := body.create_tween(); tw.tween_property(body, "rotation:x", (1.0 if randf() < .5 else -1.0) * 1.5, .7).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); tw.tween_interval(.8); tw.tween_property(body, "scale", Vector3.ONE * .01, .4); tw.tween_callback(queue_free)
	else: Fx.soul(at + Vector3.UP * 1.2, 22, Fx.HOLY); puppet.fade("dissolve", .25, 1.0, .8).tween_callback(queue_free)
