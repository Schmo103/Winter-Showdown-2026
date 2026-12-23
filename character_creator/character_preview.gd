class_name CharacterPreview
extends Control
## Shows a character the way it looks and moves in a fight.

enum Move { STAND, WALK, RUN, THRUST, OVERHEAD, UNDERHAND, BLOCK }

const NAMES: Array[String] = [
	"Stand", "Walk", "Run", "Thrust", "Overhead", "Underhand", "Block"
]
const BLOWS: Dictionary[Move, AttackBook.Kind] = {
	Move.THRUST: AttackBook.Kind.THRUST,
	Move.OVERHEAD: AttackBook.Kind.OVERHEAD,
	Move.UNDERHAND: AttackBook.Kind.UNDERHAND,
}
## How much of the height a character fills, and how high one is that is not scaled.
const FILLS: float = 0.62
const CHARACTER_HEIGHT: float = 100.0
## Where the ground is, as a share of the height.
const GROUND: float = 0.82
## What the character stands on, and how far its snow reaches over the feet.
const LEDGE: Texture2D = preload("res://ui/pictures/ledge.png")
const LEDGE_SIZE: Vector2 = Vector2(460.0, 102.0)
const SNOW_DEPTH: float = 18.0
## Seconds between two blows.
const PAUSE: float = 0.5
## Where blows are aimed, from the feet, in character pixels.
const TARGET: Vector2 = Vector2(70.0, -62.0)

var _move: Move = Move.STAND
var _rest: float = 0.0

@onready var character: DamageableCharacter = $Stage/Character
@onready var _stage: Node2D = $Stage


func _ready() -> void:
	resized.connect(_fit)
	_fit()


func _draw() -> void:
	var place: Vector2 = Vector2(size.x - LEDGE_SIZE.x, size.y * GROUND * 2.0) * 0.5
	draw_texture_rect(LEDGE, Rect2(place - Vector2(0.0, SNOW_DEPTH), LEDGE_SIZE), false)


func _physics_process(delta: float) -> void:
	if character.definition == null:
		return
	var speed: float = 0.0
	if _move == Move.WALK:
		speed = character.definition.motion_set.walk_speed
	elif _move == Move.RUN:
		speed = character.definition.motion_set.run_speed
	# The speed is in pixels on the screen, where the character is bigger.
	character.motion.set_state(Vector2(speed * _stage.scale.x, 0.0), true, Vector2.UP)
	if character.get_action() != null:
		_rest = PAUSE
		return
	_rest -= delta
	if _rest <= 0.0:
		_strike()


## Shows [param definition] and goes on with what the last one was doing.
func show_character(definition: CharacterDefinition) -> void:
	character.definition = definition
	character.animate(0.0)
	_rest = minf(_rest, PAUSE)


## Makes the character do [param move] over and over.
func play(move: Move) -> void:
	_move = move
	_rest = 0.0
	character.stop_action()


## Plays the clip of the current move, if it has one.
func _strike() -> void:
	var book: AttackBook = character.rules.attacks
	var clip: ActionClip = null
	if _move == Move.BLOCK:
		clip = book.find_guard(character.definition)
	elif BLOWS.has(_move):
		clip = book.find_attack(character.definition, BLOWS[_move])
		character.aim_layer.aim_at = _stage.to_global(TARGET)
	if clip != null:
		character.play_action(clip, 1.0)


func _fit() -> void:
	if size.y < 1.0:
		# Not laid out yet. A character that starts with no size at all stays squashed.
		return
	_stage.position = Vector2(size.x * 0.45, size.y * GROUND)
	_stage.scale = Vector2.ONE * size.y * FILLS / CHARACTER_HEIGHT
	queue_redraw()
