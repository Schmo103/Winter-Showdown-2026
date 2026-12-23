class_name BuffCard
extends Control
## One buff to pick, carved into a stone. The stone that is marked freezes over at its edges, and once it
## is picked the others go dark.

const PLAIN: Texture2D = preload("res://ui/pictures/rune.png")
const ICED: Texture2D = preload("res://ui/pictures/rune_iced.png")
const CARD_SIZE: Vector2 = Vector2(264.0, 108.0)
const SIGN_PLACE: Vector2 = Vector2(39.0, 50.0)
const SIGN_SIZE: float = 42.0
const TEXT_LEFT: float = 74.0
const TITLE_SIZE: int = 22
const TEXT_SIZE: int = 16
const TEXT_TOP: float = 34.0
## Closer than usual, so that three lines stay on the stone.
const LINE_SPACING: float = -3.0
const CARVED: Color = Color(0.62, 0.64, 0.7)
const LEFT_BEHIND: Color = Color(0.45, 0.45, 0.5, 0.75)

var _buff: Buff
var _number: int = 0
var _taken: int = 0
var _is_marked: bool = false
var _text: TextParagraph = TextParagraph.new()


## Shows [param buff], which the player already took [param taken] times.
func setup(number: int, buff: Buff, taken: int) -> void:
	_number = number
	_buff = buff
	_taken = taken
	_text.width = CARD_SIZE.x - TEXT_LEFT - 14.0
	_text.line_spacing = LINE_SPACING
	_text.add_string(buff.text, Ink.TEXT_FONT, TEXT_SIZE)
	custom_minimum_size = CARD_SIZE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func show_state(is_marked: bool, is_done: bool) -> void:
	modulate = LEFT_BEHIND if is_done and not is_marked else Color.WHITE
	if is_marked != _is_marked:
		_is_marked = is_marked
		queue_redraw()


func _draw() -> void:
	Ink.draw_picture(self, ICED if _is_marked else PLAIN, Vector2.ZERO)
	BuffSign.draw_on(self, _buff.id, SIGN_PLACE, SIGN_SIZE, Ink.FROST if _is_marked else CARVED)
	var title_color: Color = Color.WHITE if _is_marked else Ink.CREAM
	Ink.draw_text(self, Ink.TITLE_FONT, Vector2(TEXT_LEFT, 29.0), _buff.title, TITLE_SIZE, title_color)
	Ink.draw_text(
		self, Ink.TEXT_FONT, Vector2(SIGN_PLACE.x, 95.0), str(_number), TEXT_SIZE, Ink.FADED,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	if _taken > 0:
		Ink.draw_text(
			self, Ink.TEXT_FONT, Vector2(CARD_SIZE.x - 14.0, 28.0), "have %d" % _taken, TEXT_SIZE - 1,
			Ink.FROST, HORIZONTAL_ALIGNMENT_RIGHT
		)
	_text.draw(get_canvas_item(), Vector2(TEXT_LEFT, TEXT_TOP), Ink.CREAM)
