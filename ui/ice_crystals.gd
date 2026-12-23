class_name IceCrystals
extends Node2D
## Ice that grows out of the ground to say yes: first hoar creeps along the snow, then icicles push
## up on both sides, each in its own time. Its origin is on the ground, in its middle.

const PICTURE: Texture2D = preload("res://ui/pictures/ice.png")
const GROWTH: Texture2D = preload("res://ui/pictures/ice_growth.png")
const SHADER: Shader = preload("res://ui/ice.gdshader")
const GROW_TIME: float = 1.35
const MELT_TIME: float = 0.3
## The last ice has to lose its frost too.
const FULL: float = 1.2
## How high above the bottom of the picture the ground is.
const GROUND: float = 12.0

var is_grown: bool = false:
	set(value):
		if value == is_grown:
			return
		is_grown = value
		if _change != null:
			_change.kill()
		_change = create_tween()
		if is_grown:
			show()
			modulate.a = 1.0
			_powder.restart()
			# It starts at once and slows down, like water that runs out.
			_change.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			_change.tween_method(_set_grown, _grown, FULL, GROW_TIME)
		else:
			_change.set_parallel()
			_change.tween_method(_set_grown, minf(_grown, 1.0), 0.0, MELT_TIME)
			_change.tween_property(self, ^"modulate:a", 0.0, MELT_TIME)
			_change.chain().tween_callback(hide)

var _grown: float = 0.0
var _change: Tween
var _ice: Sprite2D
var _powder: CPUParticles2D


func _ready() -> void:
	_ice = Sprite2D.new()
	_ice.texture = PICTURE
	_ice.scale = Vector2.ONE * Ink.PICTURE_SCALE
	_ice.position.y = GROUND - PICTURE.get_height() * Ink.PICTURE_SCALE * 0.5
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = SHADER
	paint.set_shader_parameter(&"growth", GROWTH)
	_ice.material = paint
	add_child(_ice)
	_powder = _make_powder()
	add_child(_powder)
	_set_grown(0.0)
	hide()


func _set_grown(value: float) -> void:
	_grown = value
	(_ice.material as ShaderMaterial).set_shader_parameter(&"grown", value)


## Snow that the growing ice throws up.
func _make_powder() -> CPUParticles2D:
	var powder: CPUParticles2D = CPUParticles2D.new()
	powder.emitting = false
	powder.one_shot = true
	powder.amount = 36
	powder.lifetime = 0.9
	powder.explosiveness = 0.55
	powder.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	powder.emission_rect_extents = Vector2(125.0, 3.0)
	powder.direction = Vector2.UP
	powder.spread = 35.0
	powder.gravity = Vector2(0.0, 190.0)
	powder.initial_velocity_min = 40.0
	powder.initial_velocity_max = 135.0
	powder.scale_amount_min = 1.0
	powder.scale_amount_max = 2.6
	powder.color = Color(0.93, 0.98, 1.0, 0.85)
	return powder
