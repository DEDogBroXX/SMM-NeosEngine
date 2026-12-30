class_name HdSmm1Style
extends RefCounted
## Skins native panels with the chunky paper-and-outline look of Super Mario Maker 1.

const PAPER: Color = Color("#fff7e2")
const PAPER_TINT: Color = Color("#ffe9b8")
const OUTLINE: Color = Color("#6b3f1d")
const SHADOW: Color = Color("#c79a5b")
const TEXT_DARK: Color = Color("#4a2a10")

const GREEN: Color = Color("#46b14c")
const GREEN_DARK: Color = Color("#2c8a35")
const RED: Color = Color("#e4584c")
const RED_DARK: Color = Color("#b23a30")
const YELLOW: Color = Color("#ffd23f")
const YELLOW_DARK: Color = Color("#d9a01e")
const BLUE: Color = Color("#3b9de4")
const BLUE_DARK: Color = Color("#2376b5")

const STYLE_META: StringName = &"smm1_styled"
const WATCH_META: StringName = &"smm1_styled_watch"


static func panel_style(corner: int = 18, fill: Color = PAPER, border: Color = OUTLINE) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(3)
	box.set_corner_radius_all(corner)
	box.shadow_color = Color(0.36, 0.2, 0.08, 0.35)
	box.shadow_size = 5
	box.shadow_offset = Vector2(0.0, 4.0)
	box.content_margin_left = 12.0
	box.content_margin_right = 12.0
	box.content_margin_top = 8.0
	box.content_margin_bottom = 8.0
	return box


static func button_style(fill: Color, dark: Color, pressed: bool = false, corner: int = 14) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = dark if pressed else fill
	box.border_color = OUTLINE
	box.set_border_width_all(3)
	box.set_corner_radius_all(corner)
	box.shadow_color = Color(0.36, 0.2, 0.08, 0.4)
	box.shadow_size = 0 if pressed else 4
	box.shadow_offset = Vector2(0.0, 2.0 if pressed else 4.0)
	box.content_margin_left = 14.0
	box.content_margin_right = 14.0
	box.content_margin_top = 6.0
	box.content_margin_bottom = 6.0
	return box


static func palette_for(node_name: String) -> Array[Color]:
	var key: String = node_name.to_lower()
	if key.contains("back") or key.contains("close") or key.contains("delete") or key.contains("cancel"):
		return [RED, RED_DARK] as Array[Color]
	if key.contains("start") or key.contains("play") or key.contains("confirm") or key.contains("ok"):
		return [GREEN, GREEN_DARK] as Array[Color]
	if key.contains("save") or key.contains("upload") or key.contains("online"):
		return [BLUE, BLUE_DARK] as Array[Color]
	return [YELLOW, YELLOW_DARK] as Array[Color]


static func muted(color: Color, amount: float) -> Color:
	var gray: Color = Color(color.get_luminance(), color.get_luminance(), color.get_luminance(), color.a)
	return color.lerp(gray, clampf(amount, 0.0, 1.0))


static func attach(root: Node) -> void:
	if root == null or not is_instance_valid(root):
		return
	style_tree(root)
	if root.has_signal("child_entered_tree") and not root.has_meta(WATCH_META):
		root.set_meta(WATCH_META, true)
		root.child_entered_tree.connect(_on_child_entered.bind(root))


static func _on_child_entered(child: Node, _root: Node) -> void:
	style_tree(child)


static func style_tree(root: Node) -> void:
	if root == null or not is_instance_valid(root):
		return
	if root is Control:
		style_node(root)
	for child: Node in root.get_children():
		style_tree(child)


static func style_node(node: Node) -> void:
	if node == null or node.has_meta(STYLE_META):
		return
	if node.has_meta(&"smm1_skip"):
		return
	if node is Button:
		style_button(node as Button)
	elif node is Panel:
		style_panel(node as Panel)
	elif node is PanelContainer:
		style_panel_container(node as PanelContainer)
	elif node is LineEdit:
		style_line_edit(node as LineEdit)


static func style_button(button: Button) -> void:
	var normal: StyleBox = button.get_theme_stylebox("normal")
	if normal == null or normal is StyleBoxEmpty:
		return
	if button is CheckBox or button is CheckButton:
		return
	var colors: Array[Color] = palette_for(String(button.name))
	button.add_theme_stylebox_override("normal", button_style(colors[0], colors[1], false))
	button.add_theme_stylebox_override("hover", button_style(colors[0].lightened(0.18), colors[1], false))
	button.add_theme_stylebox_override("pressed", button_style(colors[0], colors[1], true))
	button.add_theme_stylebox_override("focus", button_style(colors[0].lightened(0.08), colors[1], false))
	var disabled: StyleBoxFlat = button_style(muted(colors[0], 0.55), muted(colors[1], 0.5), false)
	disabled.bg_color.a = 0.55
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_color_override("font_color", TEXT_DARK)
	button.add_theme_color_override("font_hover_color", TEXT_DARK)
	button.add_theme_color_override("font_pressed_color", Color("#fff7e2"))
	button.add_theme_color_override("font_focus_color", TEXT_DARK)
	button.add_theme_color_override("font_disabled_color", Color(0.29, 0.16, 0.06, 0.6))
	button.set_meta(STYLE_META, true)


static func style_panel(panel: Panel) -> void:
	var box: StyleBoxFlat = panel_style()
	panel.add_theme_stylebox_override("panel", box)
	panel.set_meta(STYLE_META, true)


static func style_panel_container(container: PanelContainer) -> void:
	container.add_theme_stylebox_override("panel", panel_style())
	container.set_meta(STYLE_META, true)


static func style_line_edit(line: LineEdit) -> void:
	line.add_theme_stylebox_override("normal", panel_style(10, Color("#ffffff")))
	line.add_theme_stylebox_override("focus", panel_style(10, Color("#ffffff"), GREEN_DARK))
	line.add_theme_color_override("font_color", TEXT_DARK)
	line.set_meta(STYLE_META, true)
