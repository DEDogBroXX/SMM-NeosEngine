class_name KoopalingEntities
extends RefCounted
## Registers the seven Koopalings as native boss entities with HD sprite sheets.

const Actor = preload("res://content/koopalings/obj_koopaling.gd")
const SPRITE_DIR: String = "res://assets/sprites/"
const LIST: Array[Dictionary] = [
	{"key": "larry", "title": "Larry Koopa", "variant": 0},
	{"key": "morton", "title": "Morton Koopa Jr.", "variant": 1},
	{"key": "wendy", "title": "Wendy O. Koopa", "variant": 2},
	{"key": "iggy", "title": "Iggy Koopa", "variant": 3},
	{"key": "lemmy", "title": "Lemmy Koopa", "variant": 4},
	{"key": "roy", "title": "Roy Koopa", "variant": 5},
	{"key": "ludwig", "title": "Ludwig von Koopa", "variant": 6},
]
const FRAME_COUNT: int = 4
const FRAME_SIZE: int = 64


static func register_all() -> void:
	for entry: Dictionary in LIST:
		var key: String = str(entry["key"])
		var sprite_path: String = "%skoopaling_%s.png" % [SPRITE_DIR, key]
		if not ResourceLoader.exists(sprite_path, "Texture2D"):
			push_warning("Koopaling sprite missing: %s" % sprite_path)
			continue
		var sprite: int = AssetRegistry.register_sprite_sheet(
			StringName("smmne:koopaling_" + key), sprite_path, FRAME_COUNT,
			Vector2(FRAME_SIZE * 0.5, FRAME_SIZE - 6.0),
			Rect2i(8, 6, FRAME_SIZE - 16, FRAME_SIZE - 10), 6.0, false
		)
		if sprite < 0:
			push_warning("Koopaling sprite could not be registered: %s" % key)
			continue
		var definition: KoopalingDef = KoopalingDef.new(entry, sprite)
		var status: Error = EntityRegistry.register(definition)
		if status != OK:
			push_error("Could not register koopaling %s: %s" % [key, error_string(status)])


class KoopalingDef extends EntityDef:
	var variant: int = 0

	func _init(entry: Dictionary, sprite: int) -> void:
		variant = int(entry.get("variant", 0))
		id = StringName("smmne:koopaling_" + str(entry["key"]))
		display_name = str(entry["title"])
		category = Category.BOSSES
		editor_sprite = sprite
		spawn_offset = Vector2.ZERO
		runtime_script = Actor
		runtime_parent_id = A.obj_enemyparent
		presentation_mode = GMClass.PresentationMode.INTERPOLATED_ACTOR
		casts_shadow = true
		legacy_kind = "boss"

	func apply_runtime_props(inst: GMObject, _props: Dictionary) -> void:
		var actor: GMObject = inst
		if actor != null:
			actor.set("variant_id", variant)
			actor.call("_on_spawn")
