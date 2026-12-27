extends Node3D
# DAYBREAK, you, for the story's scenes and whatever else wants him (2026-11-21,
# asked for: grey-black armour head to toe, "the only distinction being a single
# line break that goes around the front and sides of his helmet at the eyeline
# and has bright, white light glowing from within"; the helmet covers every
# feature of the face). Add one of these anywhere: it builds itself in _ready.
#
# The body is soldier.gd's (kind "daybreak", headgear 11: _daybreak_body,
# _daybreak_head), on the garrison's rig, so `sk` (a Skeleton3D, bones named as
# soldier.gd NAMES, every rest unrotated: limbs hang down -Y) poses him bone by
# bone like any of them. A man's height (1.8 m: the player's), not scaled up
# like the garrison. He stands at rest facing -Z, arms down.
const Soldier = preload("res://scripts/soldier.gd")
const Bot = preload("res://scripts/bot.gd")
const Build = preload("res://scripts/build.gd")

const VISOR := Color(0.92, 0.96, 1.0)    # the light in the line: white, the faintest cold in it
const VISOR_GLOW := 4.0                   # (well over the glow's threshold: it blooms)

var sk: Skeleton3D
var mats := {}
var lamp: OmniLight3D                     # a little of the line's light, on the helmet round it

func _ready() -> void:
	var tx := Bot._rig_textures()
	var surf := func(kind: String, tint: Color, uv: float, rough: float, metal: float, nscale: float) -> StandardMaterial3D:
		var t: Dictionary = tx[kind]
		return Build.mat({
			albedo_color = tint, albedo_texture = t["albedo"], roughness = rough, roughness_texture = t["rough"],
			roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED, metallic = metal, normal_enabled = true,
			normal_texture = t["normal"], normal_scale = nscale, uv1_scale = Vector3(uv, uv, uv),
			texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,
		})
	var plate: StandardMaterial3D = surf.call("plate", Color(0.1, 0.103, 0.11), 2.0, 0.55, 0.45, 0.3)
	var cuirass := plate.duplicate() as StandardMaterial3D
	cuirass.texture_repeat = false
	cuirass.uv1_scale = Vector3.ONE * 0.86
	cuirass.detail_enabled = true
	cuirass.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	cuirass.detail_albedo = preload("res://scripts/jubilee.gd").stamp()
	mats = {
		"plate": plate,
		"cuirass": cuirass,
		"gear": plate,
		"suit": surf.call("cloth", Color(0.05, 0.05, 0.056), 4.0, 0.92, 0.0, 0.8),
		"boot": surf.call("leather", Color(0.07, 0.07, 0.076), 3.0, 0.62, 0.1, 0.8),
		"glove": surf.call("leather", Color(0.07, 0.07, 0.076), 4.0, 0.6, 0.1, 0.8),
		"rubber": Build.mat({albedo_color = Color(0.035, 0.035, 0.04), roughness = 0.95}),
		"dark": Build.mat({albedo_color = Color(0.012, 0.012, 0.014), roughness = 1.0}),
		"visor": Build.mat({albedo_color = Color(0.0, 0.0, 0.0), emission_enabled = true, emission = VISOR,
			emission_energy_multiplier = VISOR_GLOW}),
	}
	var built: Dictionary = Soldier.mesh_for({"kind": "daybreak", "headgear": 11}, Callable())
	sk = Soldier.new().skeleton()
	add_child(sk)
	var mi := MeshInstance3D.new()
	mi.mesh = built["mesh"]
	var slots: Array = built["slots"]
	for i in slots.size():
		mi.set_surface_override_material(i, mats.get(slots[i], mats["dark"]))
	sk.add_child(mi)
	# the line's light on the helmet's lips and his shoulders, riding the head
	var at := BoneAttachment3D.new()
	sk.add_child(at)
	at.bone_name = "head"
	lamp = OmniLight3D.new()
	Build.props(lamp, {light_color = VISOR, light_energy = 0.2, omni_range = 0.5, shadow_enabled = false,
		position = Vector3(0.0, Soldier.DB_EYE - 1.585, -0.24)})
	at.add_child(lamp)

# A bone's index by name (soldier.gd NAMES: pelvis, spine, chest, neck, head,
# uarm_r, farm_r, hand_r, ...).
func bone(name: String) -> int:
	return sk.find_bone(name)

# Turn a bone from its rest by euler angles (radians, in its own frame).
func turn(name: String, euler: Vector3) -> void:
	sk.set_bone_pose_rotation(bone(name), Basis.from_euler(euler).get_rotation_quaternion())
