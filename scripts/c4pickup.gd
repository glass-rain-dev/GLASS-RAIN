extends Area3D
# A brick of C4 a dead man dropped (very rarely: bot.gd C4_DROP_CHANCE): one
# more charge, if you have room for it (c4.gd MAX). Bobs and turns like the
# other loot, with a red halo, and drifts to you when you are near and have room.

const Sfx = preload("res://scripts/sfx.gd")
const Build = preload("res://scripts/build.gd")
const Loot = preload("res://scripts/loot.gd")
const C4 = preload("res://scripts/c4.gd")

const MAGNET_RANGE := 4.6

var _mesh: Node3D
var _t := 0.0
var _base_y := 0.45
var _player: Node3D

func _ready() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Loot.c4()
	_mesh = mi
	add_child(_mesh)
	_mesh.position.y = _base_y
	var glint := Loot.halo(Color(1.0, 0.32, 0.18))
	glint.position.y = _base_y
	add_child(glint)
	var l := OmniLight3D.new()
	Build.props(l, {light_color = Color(1.0, 0.35, 0.2), omni_range = 3.5, light_energy = 1.2})
	l.position.y = 0.5
	add_child(l)
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 1.1
	cs.shape = sh
	cs.position.y = 0.5
	add_child(cs)
	body_entered.connect(_on_body_entered)
	get_tree().create_timer(90.0, false).timeout.connect(queue_free)   # (rare: it waits longer than the rest)

func _room() -> bool:
	return _player != null and is_instance_valid(_player) and int(_player.get("_c4")) < C4.MAX

func _process(delta: float) -> void:
	_t += delta
	_mesh.position.y = _base_y + sin(_t * 3.0) * 0.12
	_mesh.rotation.y = _t * 1.6
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _room():
		var to := (_player.global_position + Vector3(0.0, 0.6, 0.0)) - global_position
		var d := to.length()
		if d < MAGNET_RANGE and d > 0.05:
			global_position += to.normalized() * lerpf(3.0, 16.0, 1.0 - d / MAGNET_RANGE) * delta

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") and body.has_method("add_c4") and body.add_c4():
		Sfx.play_2d(self, "pickup", -1.0, randf_range(0.9, 0.96))
		queue_free()
