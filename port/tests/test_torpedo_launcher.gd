extends Node

var _checks: int = 0
var _fails: int = 0


func ok(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_fails += 1
		printerr("FAIL: ", message)


func ticks(count: int) -> void:
	for i: int in count:
		GM.tick()


func _ready() -> void:
	GM.auto_tick = false
	GM._reset_for_test()
	GM.game_start(A.rm_logo)
	GM.instance_find(A.obj_persistent, 0).alarm[4] = -1.0
	_test_registry()
	_test_runtime()
	_test_palette()
	print("Torpedo launcher tests: %d checks, %d failed" % [_checks, _fails])
	GM._reset_for_test()
	await GM._quit_for_test(1 if _fails else 0)


func _test_registry() -> void:
	var definition: EntityDef = EntityRegistry.by_id(&"smmne:torpedo_launcher")
	ok(definition != null, "Torpedo launcher is registered.")
	if definition == null:
		return
	ok(definition.display_name == "Torpedo Launcher", "Torpedo launcher keeps its English display name.")
	ok(EntityRegistry.by_editor_object(&"obj_torpedolauncher_res") == definition, "Editor object resolves.")
	ok(EntityRegistry.by_legacy_object(&"obj_torpedo_base") == definition, "Runtime object resolves.")
	ok(definition.runtime_object_id == A.obj_torpedo_base, "Runtime object id is the torpedo base.")
	ok(definition.legacy_kind == "entity", "Torpedo launcher is a plain entity.")
	ok(definition.property_definitions().size() == 1, "Torpedo launcher exposes direction.")
	ok(definition.normalize_props({"direction": 2}).get("direction") == 2, "Direction survives normalization.")
	ok(LocalizedEntityText.entity("Torpedo Launcher") == "Torpedo Launcher", "Other languages keep the English name.")
	var language: float = G.config.language
	G.config.language = 4.0
	ok(LocalizedEntityText.entity("Torpedo Launcher") == "鱼雷发射器", "Chinese names the torpedo launcher.")
	G.config.language = language


func _test_runtime() -> void:
	GM.room_goto(A.rm_template)
	GM.tick()
	var base: GMObject = EntityRegistry.spawn_for_play(
		&"smmne:torpedo_launcher", Vector2(200.0, 100.0), {"direction": 2}
	)
	ok(base != null, "The torpedo launcher spawns a runtime object.")
	if base == null:
		return
	ok(base.object_index == A.obj_torpedo_base, "The runtime object is the torpedo base.")
	ok(base.direct_t == 2.0, "The saved direction is applied.")
	ok(base.depth == -5.0, "The base renders behind the glove.")
	ok(base.sprite_index == A.spr_torpedolauncher_res, "The base uses the launcher sprite.")
	GM.tick()
	var glove: GMObject = GM.instance_find(A.obj_torpedo_glove, 0)
	ok(glove != null, "A gap below spawns the glove.")
	if glove == null:
		return
	ok(glove.redireccion == 2.0, "The glove inherits the launcher direction.")
	ok(glove.depth == -4.0, "The glove sits in front of the base.")
	ok(base.direct_t == 0.0, "The base only arms one glove.")
	ticks(20)
	var torpedo: GMObject = GM.instance_find(A.obj_torpedo_ted, 0)
	ok(torpedo != null, "The glove loads a torpedo after its delay.")
	if torpedo == null:
		return
	ok(torpedo.tdir == 1.0, "Direction two launches the torpedo to the right.")
	ok(torpedo.depth == -3.0, "The torpedo renders in front of the glove.")
	ok(torpedo.hardness == 99.0 and torpedo.stomp == 1.0, "The torpedo behaves as a stomped enemy.")
	var start_x: float = torpedo.x
	ticks(45)
	ok(torpedo.hspeed > 0.0, "The launched torpedo accelerates rightwards.")
	ok(torpedo.x > start_x, "The launched torpedo travels rightwards.")
	ok(torpedo.y <= 150.0, "The torpedo leaves the block row with the glove.")
	GM.instance_destroy(torpedo)
	GM.instance_destroy(glove)
	GM.instance_destroy(base)
	GM.runtime._sweep()


func _test_palette() -> void:
	G.last_level = ""
	G.levelguardabot = ""
	GM.room_goto(A.rm_editor)
	GM.tick()
	ticks(100)
	G.instance_deactivate = 0.0
	var panel: GMObject = GM.instance_find(A.obj_panel_circle, 0)
	if panel == null:
		GM.instance_create(
			GM.camera_get_view_x(GM.view_get_camera(0)) + 192.0,
			GM.camera_get_view_y(GM.view_get_camera(0)) + 125.0, A.obj_panel_expand
		)
		panel = GM.instance_find(A.obj_panel_circle, 0)
	ok(panel != null, "The editor palette exists.")
	if panel == null:
		return
	panel._user_13()
	var found: int = 0
	var card_value: float = 0.0
	var card_image: float = 0.0
	var card_mask: int = -1
	for inst: GMObject in GM.with_list(A.obj_card_circle):
		if inst.obj == A.obj_torpedolauncher_res:
			found += 1
			card_value = inst.value
			card_image = inst.image_index
			card_mask = inst.mask_index
	ok(found == 1, "Page thirteen offers exactly one torpedo launcher card.")
	ok(card_image == 240.0, "The torpedo card uses the day thumbnail.")
	ok(card_mask == A.spr_circle_mask7_2, "The torpedo card uses the second slot.")
	ok(card_value == 1.0, "The torpedo card occupies the second slot value.")
	G.bg_level = "castle"
	GM.instance_destroy(GM.instance_find(A.obj_panel_expand, 0))
	GM.instance_create(
		GM.camera_get_view_x(GM.view_get_camera(0)) + 192.0,
		GM.camera_get_view_y(GM.view_get_camera(0)) + 125.0, A.obj_panel_expand
	)
	panel = GM.instance_find(A.obj_panel_circle, 0)
	panel._user_13()
	var expand: GMObject = GM.instance_find(A.obj_panel_expand, 0)
	ok(expand.img_torpedo == 244.0, "Dark themes use the night thumbnail.")
	var dark_image: float = 0.0
	for inst: GMObject in GM.with_list(A.obj_card_circle):
		if inst.obj == A.obj_torpedolauncher_res:
			dark_image = inst.image_index
	ok(dark_image == 244.0, "The dark palette card uses the night thumbnail.")
