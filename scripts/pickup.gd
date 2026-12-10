extends Area3D
# Ammo pickup dropped by enemies: an ammunition can, its lid open on a row of
# brass (loot.gd). Bobs and spins, tops up every gun the player
# carries by that gun's own PICKUP_AMMO (a magazine for semi-autos, half for
# full-autos, four shells for the shotgun) and AMMO_MULT more, the gun in your
# hands only IN_HAND of that (none of it if that gun is the pistol, whose
# reserve is endless), counts toward your next charge of C4 (player.gd
# ammo_found), and despawns if left alone.

const Sfx = preload("res://scripts/sfx.gd")
const Main = preload("res://scripts/main.gd")
const Build = preload("res://scripts/build.gd")
const Loot = preload("res://scripts/loot.gd")

const AMMO_MULT := 1.275    # every gun gets this much more than its own PICKUP_AMMO (1.15, then 30% more on 2026-10-31, 15% less on 2026-11-15)
const IN_HAND := 0.5        # the gun you are holding gets this much of its share, the rest all of theirs (2026-11-16, asked for: it was the other way round since 2026-11-14); holding the pistol, every gun gets all of its

const MAGNET_RANGE := 4.6   # loot drifts to you inside this radius

var _mesh: MeshInstance3D
var _t := 0.0
var _base_y := 0.4
var _player: Node3D

func _ready() -> void:
	_mesh = MeshInstance3D.new()
	_mesh.mesh = Loot.ammo()
	_mesh.position.y = _base_y
	_mesh.rotation.z = 0.14                # (canted a little, as it lies in the air)
	add_child(_mesh)
	var glint := Loot.halo(Color(1.0, 0.74, 0.2))
	glint.position.y = _base_y
	add_child(glint)
	var l := OmniLight3D.new()
	Build.props(l, {light_color = Color(1.0, 0.8, 0.3), omni_range = 3.5, light_energy = 1.2})
	l.position.y = 0.5
	add_child(l)
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 1.1
	cs.shape = sh
	cs.position.y = 0.5
	add_child(cs)
	body_entered.connect(_on_body_entered)
	get_tree().create_timer(60.0, false).timeout.connect(queue_free)   # (a minute, as the medkits)

func _process(delta: float) -> void:
	_t += delta
	_mesh.position.y = _base_y + sin(_t * 3.0) * 0.12
	_mesh.rotation.y = _t * 2.0
	# magnetism: vacuum toward the player when they get close (faster as it nears)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player != null:
		var to := (_player.global_position + Vector3(0.0, 0.6, 0.0)) - global_position
		var d := to.length()
		if d < MAGNET_RANGE and d > 0.05:
			global_position += to.normalized() * lerpf(3.0, 16.0, 1.0 - d / MAGNET_RANGE) * delta

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		var guns := get_tree().get_nodes_in_group("weapon")
		var pistol_out := false             # (holding the pistol: no gun is short-changed)
		for w in guns:
			if bool(w.get("active")) and str(w.get_script().resource_path).ends_with("pistol.gd"):
				pistol_out = true
		for w in guns:
			# the fraction left over (six-tenths of a shell) is kept on the gun
			# and paid on a later pickup, so four shells average 15% more rather
			# than rounding up to a whole extra shell every time
			var slung := IN_HAND if bool(w.get("active")) and not pistol_out else 1.0   # (the gun in your hands gets half)
			var flat = w.get("PICKUP_FLAT")   # (a gun that names its own whole count: the launcher's two)
			var due := (float(flat) if flat != null else float(w.get("PICKUP_AMMO")) * AMMO_MULT * slung) + float(w.get_meta("ammo_carry", 0.0))
			var give := int(due)
			w.set_meta("ammo_carry", due - float(give))
			w.add_reserve(give)
		if body.has_method("ammo_found"):
			body.ammo_found()             # (every C4.PER_AMMO cans a charge of C4: player.gd)
		Sfx.play_2d(self, "pickup_ammo", -2.0, randf_range(0.96, 1.04))
		queue_free()
