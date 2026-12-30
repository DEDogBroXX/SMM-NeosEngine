extends Node

var checks: int = 0
var failures: int = 0

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: ", message)

func _ready() -> void:
	GM.auto_tick = false
	GM.game_start(A.rm_logo)
	GM.tick()
	check(not GM.instance_exists(A.obj_panel_expand), "logo room has no expanded palette panel")
	check(GM.instance_prop(A.obj_panel_expand, &"header", 3.0) == 3.0, "missing instance returns fallback")
	check(is_equal_approx(float(Scr.scr_header(null, 1.0)), 49.0), "header size 1 survives missing panel")
	check(is_equal_approx(float(Scr.scr_header(null, 2.0)), 260.0), "header size 2 survives missing panel")
	check(is_equal_approx(float(Scr.scr_header(null, 3.0)), 288.0), "header size 3 survives missing panel")
	check(is_equal_approx(float(Scr.scr_header(null, 4.0)), 316.0), "header size 4 survives missing panel")
	check(float(GM.instance_prop(A.obj_levelmanager, &"editor", 0.0)) == 0.0, "missing level manager reads as gameplay")
	check(GM.instance_prop(A.obj_editormanager, &"expand_open", 1.0) == 1.0, "missing editor manager reads closed")
	var hidden = GM.instance_create(0.0, 0.0, A.obj_block_hidden)
	check(hidden != null, "hidden block instance created outside gameplay")
	if hidden != null:
		hidden.sprout = 0.0
		hidden._gm_draw()
		check(true, "hidden block draw survives missing level manager")
	var input = GM.instance_create(0.0, 0.0, A.obj_input)
	check(input != null, "input instance created")
	if input != null:
		input._step()
		check(true, "input step survives missing persistent object")
	var ted = GM.instance_create(0.0, 0.0, A.obj_torpedo_ted)
	check(ted != null, "torpedo ted instance created")
	if ted != null:
		check(not ted._is_swimming(), "torpedo ted swim probe survives missing lava water")
		ted._step()
		check(true, "torpedo ted step survives missing lava water")
	print("crash guard tests: %d checks, %d failed" % [checks, failures])
	await GM._quit_for_test(1 if failures else 0)
