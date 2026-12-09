extends Area3D
# Healthkit dropped by enemies (rare): a medic's hard case stood on its edge,
# the cross lit on both faces (loot.gd). Bobs and spins; on touch it's STORED in
# the player's medkit pouch (up to 5, used with F) rather than healing on the
# spot. If the pouch is full it stays put. Despawns after a while if untouched.

const Sfx = preload("res://scripts/sfx.gd")
const Build = preload("res://scripts/build.gd")
const Loot = preload("res://scripts/loot.gd")
const Main = preload("res://scripts/main.gd")   # (the pouch's size: kit_cap)

const MAGNET_RANGE := 4.6   # drifts to you when close — but only if the pouch has room

var _mesh: Node3D
var _t := 0.0
var _base_y := 0.45
var _player: Node3D

func _ready() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Loot.medkit()
	_mesh = mi
	add_child(_mesh)
	_mesh.position.y = _base_y
	var glint := Loot.halo(Color(0.45, 1.0, 0.55))
	glint.position.y = _base_y
	add_child(glint)
	var l := OmniLight3D.new()
	Build.props(l, {light_color = Color(0.6, 1.0, 0.6), omni_range = 3.5, light_energy = 1.1})
	l.position.y = 0.5
	add_child(l)
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 1.1
	cs.shape = sh
	cs.position.y = 0.5
	add_child(cs)
	body_entered.connect(_on_body_entered)
	get_tree().create_timer(60.0, false).timeout.connect(queue_free)   # (a minute: time to cross a map for it)

func _process(delta: float) -> void:
	_t += delta
	_mesh.position.y = _base_y + sin(_t * 3.0) * 0.12
	_mesh.rotation.y = _t * 1.6
	# magnetism: only pull toward the player if their medkit pouch has room, so a
	# full player still leaves the kit sitting for later (matching the touch rule)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player != null:
		var kits := int(_player.get("_medkits"))
		if kits < Main.kit_cap():   # (the pouch: 5, or 7 with MEDICAL EXPERT)
			var to := (_player.global_position + Vector3(0.0, 0.6, 0.0)) - global_position
			var d := to.length()
			if d < MAGNET_RANGE and d > 0.05:
				global_position += to.normalized() * lerpf(3.0, 16.0, 1.0 - d / MAGNET_RANGE) * delta

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") and body.has_method("add_medkit"):
		if body.add_medkit():
			Sfx.play_2d(self, "pickup_med", -1.0, randf_range(0.97, 1.03))
			queue_free()
