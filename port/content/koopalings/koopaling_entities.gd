class_name KoopalingEntities
extends RefCounted
## Registers the seven Koopalings in the four SMM2 art styles as boss entities.

const Actor = preload("res://content/koopalings/obj_koopaling.gd")
const SPRITE_DIR: String = "res://assets/sprites/"
const STYLES: Array[String] = ["smb", "smb3", "smw", "nsmbu"]
const LIST: Array[Dictionary] = [
	{"key": "larry", "title": "Larry Koopa", "variant": 0},
	{"key": "morton", "title": "Morton Koopa Jr.", "variant": 1},
	{"key": "wendy", "title": "Wendy O. Koopa", "variant": 2},
	{"key": "iggy", "title": "Iggy Koopa", "variant": 3},
	{"key": "lemmy", "title": "Lemmy Koopa", "variant": 4},
	{"key": "roy", "title": "Roy Koopa", "variant": 5},
	{"key": "ludwig", "title": "Ludwig von Koopa", "variant": 6},
]
const TITLE_SUFFIX: Dictionary = {
	"smb": " (SMB)",
	"smb3": " (SMB3)",
	"smw": " (SMW)",
	"nsmbu": " (NSMBU)",
}


static var _play_sprites: Dictionary = {}


static func entity_id(style: String, key: String) -> StringName:
	if style == "nsmbu":
		return StringName("smmne:koopaling_" + key)
	return StringName("smmne:koopaling_%s_%s" % [style, key])


static func style_for_apariencia(apariencia: int) -> String:
	match apariencia:
		1:
			return "smb3"
		2:
			return "smw"
		3:
			return "nsmbu"
		_:
			return "smb"


static func current_style() -> String:
	return style_for_apariencia(int(G.level.game_style))


static func play_sprite_for(style: String, key: String) -> int:
	return int(_play_sprites.get("%s:%s" % [style, key], -1))


static func resolve(definition: EntityDef) -> EntityDef:
	if definition == null or not (definition is KoopalingDef):
		return definition
	var kd: KoopalingDef = definition as KoopalingDef
	var style: String = current_style()
	if kd.style_tag == style:
		return definition
	var other: EntityDef = EntityRegistry.by_id(entity_id(style, kd.koopaling_key))
	return other if other != null else definition


static func register_all() -> void:
	for style: String in STYLES:
		for entry: Dictionary in LIST:
			var key: String = str(entry["key"])
			var icon_path: String = "%ssmm2_koopaling_%s_%s_icon.png" % [SPRITE_DIR, style, key]
			var play_path: String = "%ssmm2_koopaling_%s_%s.png" % [SPRITE_DIR, style, key]
			if not ResourceLoader.exists(icon_path, "Texture2D"):
				push_warning("Koopaling icon missing: %s" % icon_path)
				continue
			if not ResourceLoader.exists(play_path, "Texture2D"):
				push_warning("Koopaling sprite missing: %s" % play_path)
				continue
			var icon: int = AssetRegistry.register_sprite_sheet(
				StringName("smmne:koopaling_icon_%s_%s" % [style, key]), icon_path, 1,
				Vector2(64.0, 64.0), Rect2i(0, 0, 128, 128), 10.0, false
			)
			var play_texture: Texture2D = load(play_path) as Texture2D
			var play_origin: Vector2 = Vector2(play_texture.get_width() * 0.5, float(play_texture.get_height()))
			var play_sprite: int = AssetRegistry.register_sprite_sheet(
				StringName("smmne:koopaling_play_%s_%s" % [style, key]), play_path, 1,
				play_origin, Rect2i(), 10.0, false
			)
			if icon < 0 or play_sprite < 0:
				push_warning("Koopaling sprite could not be registered: %s %s" % [style, key])
				continue
			_play_sprites["%s:%s" % [style, key]] = play_sprite
			var definition: KoopalingDef = KoopalingDef.new(entry, style, icon, play_sprite)
			var status: Error = EntityRegistry.register(definition)
			if status != OK:
				push_error("Could not register koopaling %s %s: %s" % [style, key, error_string(status)])


class KoopalingDef extends EntityDef:
	var variant: int = 0
	var style_tag: String = "nsmbu"
	var koopaling_key: String = "larry"
	var play_sprite: int = -1

	func _init(entry: Dictionary, style: String, icon: int, runtime_sprite: int) -> void:
		variant = int(entry.get("variant", 0))
		style_tag = style
		koopaling_key = str(entry["key"])
		play_sprite = runtime_sprite
		id = KoopalingEntities.entity_id(style, koopaling_key)
		display_name = str(entry["title"]) + String(TITLE_SUFFIX.get(style, ""))
		category = Category.BOSSES
		editor_sprite = icon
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
			actor.set("style_tag", style_tag)
			actor.set("koopaling_key", koopaling_key)
			actor.set("play_sprite_id", play_sprite)
			actor.call("_on_spawn")
