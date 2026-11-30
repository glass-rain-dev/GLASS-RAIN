extends StaticBody3D
# Shootable target dummy: flashes on hit, topples + drops collision at 0 HP,
# then respawns after a few seconds so you can keep practicing.
const Build = preload("res://scripts/build.gd")

const MAX_HP := 100.0
const RESPAWN_TIME := 3.0
const FLASH_TIME := 0.12

var _hp := MAX_HP
var _mat: StandardMaterial3D
var _shape: CollisionShape3D
var _flash := 0.0
var _dead := false
var _respawn := 0.0
var _base_col := Color(0.80, 0.30, 0.28)

func _ready() -> void:
	_mat = Build.mat({albedo_color = _base_col})
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	Build.props(cap, {radius = 0.4, height = 1.8, material = _mat})
	body.mesh = cap
	body.position.y = 1.0
	add_child(body)
	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	Build.props(sph, {radius = 0.28, height = 0.56, material = _mat})
	head.mesh = sph
	head.position.y = 2.05
	add_child(head)
	_shape = CollisionShape3D.new()
	var cs := CapsuleShape3D.new()
	cs.radius = 0.4
	cs.height = 2.3
	_shape.shape = cs
	_shape.position.y = 1.15
	add_child(_shape)

func take_damage(amount: float, _point: Vector3) -> void:
	if _dead:
		return
	_hp -= amount
	_flash = FLASH_TIME
	if _hp <= 0.0:
		_die()

func _die() -> void:
	_dead = true
	_respawn = RESPAWN_TIME
	_shape.disabled = true
	rotation.x = deg_to_rad(-90.0)
	_mat.albedo_color = _base_col.darkened(0.4)

func _revive() -> void:
	_dead = false
	_hp = MAX_HP
	rotation.x = 0.0
	_shape.disabled = false
	_mat.albedo_color = _base_col

func _process(delta: float) -> void:
	if _flash > 0.0 and not _dead:
		_flash -= delta
		var k := clampf(_flash / FLASH_TIME, 0.0, 1.0)
		_mat.albedo_color = _base_col.lerp(Color(1.0, 1.0, 1.0), k)
	if _dead:
		_respawn -= delta
		if _respawn <= 0.0:
			_revive()
