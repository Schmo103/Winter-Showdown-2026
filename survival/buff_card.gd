class_name BuffCard
extends PanelContainer
## One buff to pick, as plain text in a frame.

const BACK: Color = Color(0.09, 0.11, 0.16, 0.92)
const MARKED: Color = Color(0.17, 0.2, 0.28, 0.98)

var _style: StyleBoxFlat = StyleBoxFlat.new()
var _color: Color = Color.WHITE


## Shows [param buff], which the player already took [param taken] times.
func setup(number: int, buff: Buff, taken: int, color: Color) -> void:
	_color = color
	custom_minimum_size = Vector2(270.0, 104.0)
	_style.set_corner_radius_all(6)
	_style.set_border_width_all(2)
	_style.set_content_margin_all(12.0)
	add_theme_stylebox_override(&"panel", _style)
	var list: VBoxContainer = VBoxContainer.new()
	var title: Label = Label.new()
	title.text = "%d  %s" % [number, buff.title]
	if taken > 0:
		title.text += "  (have %d)" % taken
	list.add_child(title)
	var text: Label = Label.new()
	text.text = buff.text
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override(&"font_size", 14)
	text.modulate.a = 0.85
	list.add_child(text)
	add_child(list)


func show_state(is_marked: bool, is_done: bool) -> void:
	_style.bg_color = MARKED if is_marked else BACK
	_style.border_color = _color if is_marked else Color.TRANSPARENT
	modulate.a = 0.3 if is_done and not is_marked else 1.0
