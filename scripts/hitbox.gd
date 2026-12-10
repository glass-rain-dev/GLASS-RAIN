extends StaticBody3D
# A big enemy's hitbox: the whole of it, on a layer rays find and nothing walks
# into, standing over the smaller capsule it walks on (so the lean of it, its
# head or its weapon never wedge it in a doorway). In "bot_part", so every gun
# counts it a character. Whatever a round, a pellet, a blade or a fire does to
# it is handed on to `body`, if the body takes that sort of thing. One script
# for them all (2026-12-10: the soldier, the Mangler and each boss had their own
# copy).
var body: Node

var _dead: bool:
	get:
		return body == null or not is_instance_valid(body) or body.get("_dead") == true

func _alive_with(method: StringName) -> bool:
	return body != null and is_instance_valid(body) and body.has_method(method)

func take_damage(amount: float, point: Vector3, attacker: Node = null) -> void:
	if not _alive_with(&"take_damage"):
		return
	if body.get_method_argument_count(&"take_damage") >= 3:
		body.take_damage(amount, point, attacker)     # (Wynard's ward turns on who struck)
	else:
		body.take_damage(amount, point)

func is_head_point(point: Vector3) -> bool:
	return _alive_with(&"is_head_point") and bool(body.is_head_point(point))

func ignite(t: float) -> void:
	if _alive_with(&"ignite"):
		body.ignite(t)

func flinch() -> void:
	if _alive_with(&"flinch"):
		body.flinch()

func melee_struck() -> void:
	if _alive_with(&"melee_struck"):
		body.melee_struck()     # lets the Bad Man tell a parry from gunfire

func melee_knock(dir: Vector3) -> void:
	if _alive_with(&"melee_knock"):
		body.melee_knock(dir)
