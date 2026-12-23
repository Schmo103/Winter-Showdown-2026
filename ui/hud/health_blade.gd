class_name HealthBlade
extends Control
## The health of a fighter as a sword with a blade as red as garnet: as far as it is red there is
## health left, and where that is lost only dark steel remains.

const HILT: Texture2D = preload("res://ui/pictures/hilt.png")
const RIBBON: Texture2D = preload("res://ui/pictures/ribbon.png")
const BLOODY: Texture2D = preload("res://ui/pictures/blade_blood.png")
const COLD: Texture2D = preload("res://ui/pictures/blade_cold.png")
const HIGH: float = 44.0
## Where the blade starts, and where it lies in its picture, whose edges are empty.
const BLADE: Vector2 = Vector2(52.0, 6.0)
const BLADE_SIZE: Vector2 = Vector2(242.0, 32.0)
const EMPTY_END: float = 4.0
## The ribbon hangs from the grip.
const RIBBON_PLACE: Vector2 = Vector2(17.0, 21.0)
const LOW_SHARE: float = 0.3
const LOW_TINT: Color = Color(1.5, 0.8, 0.85)
## What was just lost flashes white and goes out more slowly than it was lost, so that a hit is seen.
const LOST: Color = Color(2.6, 2.4, 2.1)
const COOLS_AFTER: float = 0.35
const COOLS_PER_SECOND: float = 0.9
const NUMBER_SIZE: int = 23

## The color of the player.
var color: Color = Color.WHITE:
	set(value):
		color = value
		queue_redraw()

var _health: float = 0.0
var _most: float = 1.0
var _glow: float = 0.0
var _wait: float = 0.0


func _init() -> void:
	custom_minimum_size = Vector2(BLADE.x + 120.0, HIGH)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_process(false)


## Shows [param health] out of [param most]. Cheap to call every frame: it is only drawn again when
## the number changes.
func show_health(health: float, most: float) -> void:
	if ceili(health) == ceili(_health) and is_equal_approx(most, _most):
		return
	if health < _health and _glow <= _health / _most:
		_wait = COOLS_AFTER
	_health = health
	_most = maxf(most, 1.0)
	_glow = maxf(_glow, _health / _most)
	set_process(_glow > _health / _most)
	queue_redraw()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_glow = move_toward(_glow, _health / _most, COOLS_PER_SECOND * delta)
	set_process(_glow > _health / _most)
	queue_redraw()


func _draw() -> void:
	var share: float = clampf(_health / _most, 0.0, 1.0)
	var length: float = minf(size.x - BLADE.x, BLADE_SIZE.x)
	# A shorter blade is cut at the guard, where all of its pictures look the same.
	var skipped: float = BLADE_SIZE.x - length
	var usable: float = length - EMPTY_END
	var full_end: float = usable * share
	var glow_end: float = usable * clampf(_glow, share, 1.0)
	var is_low: bool = share <= LOW_SHARE
	_draw_blade(COLD, skipped, glow_end if _glow < 1.0 else full_end, length, Color.WHITE)
	_draw_blade(BLOODY, skipped, 0.0, full_end, LOW_TINT if is_low else Color.WHITE)
	_draw_blade(COLD, skipped, full_end, glow_end, LOST)
	Ink.draw_picture(self, HILT, Vector2.ZERO)
	Ink.draw_picture(self, RIBBON, RIBBON_PLACE, color)
	var number_color: Color = Color(1.0, 0.72, 0.76) if is_low else Color.WHITE
	Ink.draw_text(
		self, Ink.TEXT_FONT, BLADE + Vector2(10.0, 23.5), str(ceili(_health)), NUMBER_SIZE,
		number_color, HORIZONTAL_ALIGNMENT_LEFT, 8
	)


func _draw_blade(
	picture: Texture2D, skipped: float, from: float, to: float, tint: Color
) -> void:
	var part: Rect2 = Rect2(skipped + from, 0.0, to - from, BLADE_SIZE.y)
	Ink.draw_part(self, picture, BLADE + Vector2(from, 0.0), part, tint)
