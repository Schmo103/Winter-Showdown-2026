class_name SpeedDisplay
extends CanvasLayer
## Shows how fast the game runs, and what takes the time: a corner of small numbers for finding out why it is slow
## on some computer. Remembered for the next time.

const KEY: String = "shows_speed"
const EVERY: float = 0.5
## From the right end and the bottom, above the version in the main menu.
const PLACE: Vector2 = Vector2(-16.0, -36.0)

## Notes when the first or the last script runs, of a physics step or of a picture.
class Clock:
	extends Node
	var notes: Callable

	func _init(priority: int, notes_now: Callable) -> void:
		process_priority = priority
		process_physics_priority = priority
		process_mode = Node.PROCESS_MODE_ALWAYS
		notes = notes_now

	func _process(_delta: float) -> void:
		notes.call(1)

	func _physics_process(_delta: float) -> void:
		notes.call(0)


static var _instance: SpeedDisplay

var _label: Label = Label.new()
var _pictures: int = 0
var _time: float = 0.0
var _longest: float = 0.0
var _started: int = 0
## Milliseconds in this stretch: the steps of the fight, what is worked out once for each picture, handing the
## picture over, and the chip.
var _sums: PackedFloat64Array = [0.0, 0.0, 0.0, 0.0]


static func is_shown() -> bool:
	return is_instance_valid(_instance)


## Shows it if it was chosen the last time.
static func apply() -> void:
	var file: ConfigFile = ConfigFile.new()
	if file.load(GameSettings.FILE) == OK and file.get_value(Detail.SECTION, KEY, false) == true:
		_put_up()


static func set_shown(on: bool) -> void:
	if on:
		_put_up()
	elif is_shown():
		_instance.queue_free()
		_instance = null
	var file: ConfigFile = ConfigFile.new()
	file.load(GameSettings.FILE)
	file.set_value(Detail.SECTION, KEY, on)
	file.save(GameSettings.FILE)


static func _put_up() -> void:
	if is_shown():
		return
	_instance = SpeedDisplay.new()
	(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_instance)


func _ready() -> void:
	name = &"SpeedDisplay"
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_label.offset_right = PLACE.x
	_label.offset_bottom = PLACE.y
	_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override(&"font_size", 14)
	_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_label.add_theme_constant_override(&"outline_size", 5)
	add_child(_label)
	add_child(Clock.new(-100000, func(_kind: int) -> void: _started = Time.get_ticks_usec()))
	add_child(Clock.new(100000, _note))
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


func _exit_tree() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), false)


func _note(kind: int) -> void:
	_sums[kind] += (Time.get_ticks_usec() - _started) / 1000.0


func _process(delta: float) -> void:
	var picture: RID = get_viewport().get_viewport_rid()
	_pictures += 1
	_time += delta
	_longest = maxf(_longest, delta)
	_sums[2] += RenderingServer.viewport_get_measured_render_time_cpu(picture)
	_sums[2] += RenderingServer.get_frame_setup_time_cpu()
	_sums[3] += RenderingServer.viewport_get_measured_render_time_gpu(picture)
	if _time < EVERY:
		return
	_write()
	_pictures = 0
	_time = 0.0
	_longest = 0.0
	_sums.fill(0.0)


func _write() -> void:
	var full: Vector2i = get_window().size
	var lines: PackedStringArray = [
		"%d pictures a second, slowest %.0f ms" % [roundi(_pictures / _time), _longest * 1000.0],
		"fight %.1f ms   animation %.1f ms" % [_sums[0] / _pictures, _sums[1] / _pictures],
		"drawing %.1f ms   graphics chip %.1f ms" % [_sums[2] / _pictures, _sums[3] / _pictures],
		"%d x %d of %d x %d, %s" % [
			roundi(full.x * SmallScreen.share), roundi(full.y * SmallScreen.share), full.x, full.y,
			Detail.get_label()
		],
		"%s" % RenderingServer.get_video_adapter_name(),
		"%s, v%s" % [OS.get_processor_name(), ProjectSettings.get_setting("application/config/version")],
	]
	_label.text = "\n".join(lines)
