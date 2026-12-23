class_name WorkMeter
extends Node
## Measures how long the physics ticks of the game take, all nodes together.

## The average of the last ticks, in milliseconds.
signal measured(milliseconds: float)

const TICKS: int = 90


class Start:
	extends Node
	var time: int = 0

	func _physics_process(_delta: float) -> void:
		time = Time.get_ticks_usec()


var _start: Start = Start.new()
var _total: int = 0
var _count: int = 0


func _ready() -> void:
	process_physics_priority = 10000
	_start.process_physics_priority = -10000
	add_child(_start)


func _physics_process(_delta: float) -> void:
	_total += Time.get_ticks_usec() - _start.time
	_count += 1
	if _count < TICKS:
		return
	measured.emit(_total / 1000.0 / _count)
	_total = 0
	_count = 0
