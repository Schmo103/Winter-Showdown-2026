extends SceneTree
## Writes the fonts and the theme that every control of the game uses. Change it here and run it
## again:
## [codeblock]godot --headless -s res://ui/tools/make_theme.gd[/codeblock]

const PICTURES: String = "res://ui/pictures/%s.png"
const PLANK_SIDES: Vector4 = Vector4(34.0, 14.0, 34.0, 14.0)
const TILE_SIDES: Vector4 = Vector4(26.0, 26.0, 26.0, 26.0)
const SLAB_SIDES: Vector4 = Vector4(48.0, 48.0, 48.0, 48.0)
const DIM: Color = Color(0.62, 0.6, 0.62)

var _theme: Theme = Theme.new()


func _initialize() -> void:
	var text_font: Font = _make_font("res://ui/fonts/grenze.ttf", 560, "res://ui/fonts/text.tres")
	var title_font: Font = _make_font(
		"res://ui/fonts/grenze_gotisch.ttf", 680, "res://ui/fonts/title.tres"
	)
	_theme.default_font = text_font
	_theme.default_font_size = 19
	_dress_labels(title_font)
	_dress_buttons()
	_dress_panels()
	_dress_inputs()
	_dress_tabs(title_font)
	_dress_windows(title_font)
	print(error_string(ResourceSaver.save(_theme, "res://ui/theme.tres")))
	quit()


func _make_font(path: String, weight: int, target: String) -> Font:
	var server: TextServer = TextServerManager.get_primary_interface()
	var font: FontVariation = FontVariation.new()
	font.base_font = load(path)
	font.variation_opentype = {server.name_to_tag("wght"): weight}
	# Numbers as tall as capitals, because most of them are read in a hurry.
	font.opentype_features = {server.name_to_tag("lnum"): 1}
	ResourceSaver.save(font, target)
	font.take_over_path(target)
	return font


func _dress_labels(title_font: Font) -> void:
	_theme.set_color(&"font_color", &"Label", Ink.CREAM)
	_theme.set_color(&"font_outline_color", &"Label", Ink.BLACK)
	_theme.set_constant(&"outline_size", &"Label", 5)
	_theme.set_constant(&"line_spacing", &"Label", 0)
	_theme.set_type_variation(&"TitleLabel", &"Label")
	_theme.set_font(&"font", &"TitleLabel", title_font)
	_theme.set_font_size(&"font_size", &"TitleLabel", 32)
	_theme.set_constant(&"outline_size", &"TitleLabel", 8)
	_theme.set_type_variation(&"FadedLabel", &"Label")
	_theme.set_color(&"font_color", &"FadedLabel", Ink.FADED)
	_theme.set_font_size(&"font_size", &"FadedLabel", 17)


func _dress_buttons() -> void:
	var margins: Vector4 = Vector4(16.0, 5.0, 16.0, 6.0)
	for type: StringName in [&"Button", &"OptionButton", &"MenuButton"]:
		_set_button_colors(type)
		_theme.set_stylebox(&"normal", type, _slice("plank", PLANK_SIDES, margins))
		_theme.set_stylebox(&"hover", type, _slice("plank", PLANK_SIDES, margins, Color(1.3, 1.25, 1.2)))
		_theme.set_stylebox(&"pressed", type, _slice("plank_iced", PLANK_SIDES, margins, Color(0.9, 0.86, 0.84)))
		_theme.set_stylebox(&"hover_pressed", type, _slice("plank_iced", PLANK_SIDES, margins))
		_theme.set_stylebox(&"disabled", type, _slice("plank", PLANK_SIDES, margins, Color(DIM, 0.7)))
		_theme.set_stylebox(&"focus", type, _slice("plank_iced", PLANK_SIDES, margins))
	_theme.set_icon(&"arrow", &"OptionButton", _draw_arrow())
	_theme.set_constant(&"arrow_margin", &"OptionButton", 14)
	_theme.set_type_variation(&"TileButton", &"Button")
	var tile_margins: Vector4 = Vector4(7.0, 7.0, 7.0, 7.0)
	_theme.set_stylebox(&"normal", &"TileButton", _slice("tile", TILE_SIDES, tile_margins))
	_theme.set_stylebox(&"hover", &"TileButton", _slice("tile", TILE_SIDES, tile_margins, Color(1.5, 1.45, 1.4)))
	for state: StringName in [&"pressed", &"hover_pressed", &"focus"]:
		_theme.set_stylebox(state, &"TileButton", _slice("tile_iced", TILE_SIDES, tile_margins))
	# The one that is worn glows all around, the one that is only looked at has a pale edge.
	_theme.set_stylebox(&"focus", &"TileButton", _edge(Ink.CREAM, 2, 3.0))
	# A picker of colors is a square of its color in a dark edge.
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		var frame: StyleBoxFlat = _fill(Ink.BLACK, 4)
		frame.set_content_margin_all(3.0)
		frame.border_color = Color(0.42, 0.4, 0.42) if state == &"normal" else Ink.CREAM
		frame.set_border_width_all(2)
		_theme.set_stylebox(state, &"ColorPickerButton", frame)
	_theme.set_stylebox(&"focus", &"ColorPickerButton", _edge(Ink.FROST, 2, -2.0))
	# For long lists, such as moves and kinds of parts.
	_theme.set_type_variation(&"SmallButton", &"Button")
	_theme.set_font_size(&"font_size", &"SmallButton", 16)
	var tight: Vector4 = Vector4(10.0, 3.0, 10.0, 4.0)
	_theme.set_stylebox(&"normal", &"SmallButton", _slice("plank", PLANK_SIDES, tight))
	_theme.set_stylebox(&"hover", &"SmallButton", _slice("plank", PLANK_SIDES, tight, Color(1.3, 1.25, 1.2)))
	for state: StringName in [&"pressed", &"hover_pressed"]:
		_theme.set_stylebox(state, &"SmallButton", _slice("plank_iced", PLANK_SIDES, tight))
	_theme.set_stylebox(&"focus", &"SmallButton", _edge(Ink.CREAM, 2, 1.0))
	var type: StringName = &"CheckButton"
	_set_button_colors(type)
	for state: StringName in [&"normal", &"pressed", &"hover", &"hover_pressed", &"disabled"]:
		_theme.set_stylebox(state, type, _slice("plank", PLANK_SIDES, margins))
	_theme.set_stylebox(&"focus", type, _slice("plank_iced", PLANK_SIDES, margins))
	for icon: StringName in [&"checked", &"checked_disabled", &"unchecked", &"unchecked_disabled"]:
		var is_on: bool = String(icon).begins_with("checked")
		var knob: SmallPicture = _shrink("knob")
		knob.tint = Color.WHITE if is_on else Color(0.3, 0.33, 0.4)
		_theme.set_icon(icon, type, knob)


func _set_button_colors(type: StringName) -> void:
	_theme.set_color(&"font_color", type, Ink.CREAM)
	for state: StringName in [&"font_hover_color", &"font_focus_color", &"font_hover_pressed_color"]:
		_theme.set_color(state, type, Color.WHITE)
	_theme.set_color(&"font_pressed_color", type, Ink.FROST)
	_theme.set_color(&"font_disabled_color", type, Color(Ink.FADED, 0.6))
	_theme.set_color(&"font_outline_color", type, Ink.BLACK)
	_theme.set_constant(&"outline_size", type, 5)
	_theme.set_constant(&"h_separation", type, 8)


func _dress_panels() -> void:
	var slab: StyleBox = _slice("slab", SLAB_SIDES, Vector4(8.0, 8.0, 8.0, 10.0))
	_theme.set_stylebox(&"panel", &"PanelContainer", slab)
	_theme.set_stylebox(&"panel", &"Panel", slab)
	_theme.set_stylebox(&"panel", &"ScrollContainer", StyleBoxEmpty.new())
	_theme.set_stylebox(&"focus", &"ScrollContainer", StyleBoxEmpty.new())
	for type: StringName in [&"VScrollBar", &"HScrollBar"]:
		_theme.set_stylebox(&"scroll", type, _fill(Color(0.0, 0.0, 0.0, 0.4), 3))
		_theme.set_stylebox(&"scroll_focus", type, _fill(Color(0.0, 0.0, 0.0, 0.4), 3))
		_theme.set_stylebox(&"grabber", type, _fill(Color(0.4, 0.42, 0.46), 3))
		_theme.set_stylebox(&"grabber_highlight", type, _fill(Ink.FADED, 3))
		_theme.set_stylebox(&"grabber_pressed", type, _fill(Ink.FROST, 3))


func _dress_inputs() -> void:
	var field: StyleBoxFlat = _fill(Color(0.055, 0.05, 0.07, 0.95), 2)
	field.border_color = Color(0.32, 0.31, 0.33)
	field.border_width_bottom = 2
	field.set_content_margin_all(7.0)
	field.content_margin_left = 11.0
	_theme.set_stylebox(&"normal", &"LineEdit", field)
	_theme.set_stylebox(&"read_only", &"LineEdit", field)
	_theme.set_stylebox(&"focus", &"LineEdit", _edge(Ink.FROST, 2, 0.0))
	_theme.set_color(&"font_color", &"LineEdit", Ink.CREAM)
	_theme.set_color(&"caret_color", &"LineEdit", Ink.FROST)
	_theme.set_color(&"selection_color", &"LineEdit", Color(0.68, 0.25, 0.1, 0.8))
	var rod: SliceBox = _slice("rod", Vector4(16.0, 5.0, 16.0, 5.0), Vector4(4.0, 6.0, 4.0, 6.0))
	_theme.set_stylebox(&"slider", &"HSlider", rod)
	_theme.set_stylebox(&"grabber_area", &"HSlider", StyleBoxEmpty.new())
	_theme.set_stylebox(&"grabber_area_highlight", &"HSlider", StyleBoxEmpty.new())
	var knob: SmallPicture = _shrink("knob")
	knob.tint = Color(0.78, 0.74, 0.72)
	_theme.set_icon(&"grabber", &"HSlider", knob)
	_theme.set_icon(&"grabber_highlight", &"HSlider", _shrink("knob"))
	_theme.set_constant(&"center_grabber", &"HSlider", 1)


func _dress_tabs(title_font: Font) -> void:
	var margins: Vector4 = Vector4(20.0, 5.0, 20.0, 9.0)
	for type: StringName in [&"TabContainer", &"TabBar"]:
		_theme.set_font(&"font", type, title_font)
		_theme.set_font_size(&"font_size", type, 24)
		_theme.set_color(&"font_selected_color", type, Ink.FROST)
		_theme.set_color(&"font_unselected_color", type, Ink.FADED)
		_theme.set_color(&"font_hovered_color", type, Color.WHITE)
		_theme.set_color(&"font_outline_color", type, Ink.BLACK)
		_theme.set_constant(&"outline_size", type, 6)
		_theme.set_stylebox(&"tab_unselected", type, _slice("plank", PLANK_SIDES, margins, DIM))
		_theme.set_stylebox(&"tab_hovered", type, _slice("plank", PLANK_SIDES, margins))
		_theme.set_stylebox(&"tab_selected", type, _slice("plank", PLANK_SIDES, margins, Color(1.2, 1.15, 1.1)))
		_theme.set_stylebox(&"tab_disabled", type, _slice("plank", PLANK_SIDES, margins, Color(DIM, 0.5)))
		_theme.set_stylebox(&"tab_focus", type, _slice("plank_iced", PLANK_SIDES, margins))
	_theme.set_stylebox(&"panel", &"TabContainer", _slice("slab", SLAB_SIDES, Vector4(16.0, 14.0, 16.0, 18.0)))
	_theme.set_stylebox(&"tabbar_background", &"TabContainer", StyleBoxEmpty.new())
	_theme.set_constant(&"side_margin", &"TabContainer", 14)


func _dress_windows(title_font: Font) -> void:
	var slab: SliceBox = _slice("slab", SLAB_SIDES, Vector4(18.0, 14.0, 18.0, 16.0))
	_theme.set_stylebox(&"panel", &"AcceptDialog", slab)
	var border: SliceBox = _slice("slab", SLAB_SIDES, Vector4.ZERO)
	border.reach = Vector4(8.0, 38.0, 8.0, 8.0)
	_theme.set_stylebox(&"embedded_border", &"Window", border)
	_theme.set_stylebox(&"embedded_unfocused_border", &"Window", border)
	_theme.set_font(&"title_font", &"Window", title_font)
	_theme.set_font_size(&"title_font_size", &"Window", 22)
	_theme.set_color(&"title_color", &"Window", Ink.CREAM)
	_theme.set_stylebox(&"panel", &"PopupPanel", slab)
	var list: StyleBoxFlat = _fill(Color(0.1, 0.1, 0.125, 0.98), 2)
	list.border_color = Color(0.45, 0.34, 0.24)
	list.set_border_width_all(2)
	list.set_content_margin_all(8.0)
	_theme.set_stylebox(&"panel", &"PopupMenu", list)
	_theme.set_stylebox(&"hover", &"PopupMenu", _fill(Color(0.62, 0.24, 0.1), 2))
	_theme.set_color(&"font_color", &"PopupMenu", Ink.CREAM)
	_theme.set_color(&"font_hover_color", &"PopupMenu", Color.WHITE)
	_theme.set_constant(&"v_separation", &"PopupMenu", 6)
	_theme.set_stylebox(&"panel", &"TooltipPanel", list)
	_theme.set_color(&"font_color", &"TooltipLabel", Ink.CREAM)
	_theme.set_font_size(&"font_size", &"TooltipLabel", 16)


func _slice(
	picture: String, sides: Vector4, margins: Vector4, tint: Color = Color.WHITE
) -> SliceBox:
	var box: SliceBox = SliceBox.new()
	box.picture = load(PICTURES % picture)
	box.sides = sides
	box.tint = tint
	# Around the wood and stone there is room for the glow in every picture.
	box.reach = Vector4(3.0, 3.0, 3.0, 3.0)
	box.content_margin_left = margins.x
	box.content_margin_top = margins.y
	box.content_margin_right = margins.z
	box.content_margin_bottom = margins.w
	return box


func _fill(color: Color, radius: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(5.0)
	return box


func _edge(color: Color, width: int, inside: float) -> StyleBoxFlat:
	var box: StyleBoxFlat = _fill(color, 3)
	box.draw_center = false
	box.border_color = color
	box.set_border_width_all(width)
	box.set_expand_margin_all(-inside)
	return box


func _shrink(picture: String) -> SmallPicture:
	var small: SmallPicture = SmallPicture.new()
	small.picture = load(PICTURES % picture)
	return small


## The tip of a blade, pointing down.
func _draw_arrow() -> Texture2D:
	var small: SmallPicture = SmallPicture.new()
	small.picture = load(PICTURES % "tooth")
	small.scale = 0.32
	return small
