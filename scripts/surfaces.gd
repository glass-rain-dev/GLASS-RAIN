extends RefCounted
# Tags live on collision shapes, since a single FortKit body can carry a
# wooden floor, masonry walls and steel stairs. Never change physics materials.
const KEY := &"surface_kind"
const STONE := "stone"
const TYPES := ["stone", "wood", "steel", "glass", "earth", "sand", "snow", "mud", "water"]
const RECIPES := {
	"planks": "wood", "logs": "wood", "bark": "wood", "parquet": "wood", "charwood": "wood", "boards": "wood",
	"walnut": "wood", "carved": "wood", "shingles": "wood",
	"turf": "earth", "gravel": "earth", "mud": "mud", "snowfield": "snow", "sand": "sand",
	"plate": "steel", "gunmetal": "steel", "rusted": "steel", "ribbed": "steel",
}

static func finish(mat: Material) -> String:
	if mat == null:
		return STONE
	if mat.has_meta(KEY):
		return mat.get_meta(KEY)
	if mat is StandardMaterial3D:
		var m := mat as StandardMaterial3D
		if m.albedo_texture != null:
			var recipe: String = m.albedo_texture.get_meta(&"recipe", "")
			if RECIPES.has(recipe):
				return RECIPES[recipe]
		if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and m.roughness < 0.25:
			return "glass"
		if m.metallic >= 0.34:
			return "steel"
	return STONE

static func tag(node: Object, kind: String) -> void:
	if kind != STONE and not kind.is_empty():
		node.set_meta(KEY, kind)

# A wall there is nothing to see of (a map's edge, a lid over its cliffs): it
# stops whoever walks into it, but a round goes on through (Main.seen_ray).
const UNSEEN := &"unseen"

static func hide(shape: CollisionShape3D) -> void:
	shape.set_meta(UNSEEN, true)

static func unseen(body: Object, index: int) -> bool:
	if not body is CollisionObject3D or index < 0:
		return false
	var col := body as CollisionObject3D
	var shape := col.shape_owner_get_owner(col.shape_find_owner(index))
	return shape != null and shape.has_meta(UNSEEN)

# Some panes are trim on a solid wall. Store their visible rectangles on the
# shared body so only the glazed part sounds like glass.
static func pane(body: Object, xf: Transform3D, size: Vector2, round_pane: bool) -> void:
	var panes: Array = body.get_meta(&"glass_panels", [])
	panes.append([xf.inverse(), size * 0.5, round_pane])
	body.set_meta(&"glass_panels", panes)

static func at(body: Object, index: int, normal: Vector3) -> String:
	if not is_instance_valid(body):
		return STONE
	var kind := STONE
	if body is CollisionObject3D and index >= 0:
		var col := body as CollisionObject3D
		var shape := col.shape_owner_get_owner(col.shape_find_owner(index))
		if shape != null:
			kind = shape.get_meta(KEY, STONE)
	if kind == STONE:
		kind = body.get_meta(KEY, STONE)
	# A height field can include exposed rock on its steep banks.
	if kind == "earth" and normal.y < 0.55:
		return STONE
	return kind

class Contact:
	var kind: String
	var point: Vector3
	var mark := true

# Position the visible effect on the finish. A pane can be slightly in
# front of the wall, just as a pool can be well above the ground.
static func contact(body: Object, index: int, normal: Vector3, point: Vector3, water: float) -> Contact:
	var c := Contact.new()
	c.point = point
	if water > -INF and normal.y > 0.48:
		c.kind = "water"
		c.point.y = maxf(water, point.y)
		return c
	c.kind = at(body, index, normal)
	if absf(normal.y) < 0.15 and is_instance_valid(body) and body.has_meta(&"glass_panels"):
		# Broken bays have a glass proxy but no intact pane to hold a crack.
		c.mark = c.kind != "glass"
		for panel: Array in body.get_meta(&"glass_panels"):
			var inv: Transform3D = panel[0]
			var local := inv * point
			if absf(local.z) > 0.42 or absf((inv.basis * normal).z) < 0.9:
				continue
			var uv: Vector2 = Vector2(local.x, local.y) / panel[1]
			if (uv.length() if panel[2] else maxf(absf(uv.x), absf(uv.y))) < 0.96:
				c.kind = "glass"
				c.mark = true
				local.z = 0.0
				c.point = inv.inverse() * local
				break
	return c

static var _take := 0

static func impact_sound(kind: String) -> String:
	_take = (_take + 1) % 3
	return "env_hit_%s_%d" % [kind, _take]

# Only sample at contact time. A short vertical check also works on static
# stairs where the last slide collision belongs to a wall beside the player.
static func underfoot(player: Node3D) -> String:
	var p := player.global_position
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.32, p + Vector3.DOWN * 0.68, 1)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	return STONE if hit.is_empty() else at(hit.collider, hit.shape, hit.normal)
