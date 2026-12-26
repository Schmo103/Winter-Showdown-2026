class_name BuffSounds
extends Node
## The choice of a buff between two waves.

var _picker: BuffPicker
var _was_open: bool = false
var _marked: Array[int] = []
var _done: Array[bool] = []


func _init(of: BuffPicker) -> void:
	_picker = of


func _process(_delta: float) -> void:
	if Sounds.main == null:
		return
	var is_open: bool = _picker.is_processing()
	if is_open and not _was_open:
		Sounds.main.tell(&"mo_offer")
	var is_new: bool = is_open and not _was_open
	_was_open = is_open
	if is_new:
		_marked.clear()
		_done.clear()
	for index: int in _picker._choices.size():
		var choice: BuffPicker.Choice = _picker._choices[index]
		if index >= _marked.size():
			_marked.append(choice.marked)
			_done.append(choice.is_done)
		if choice.is_done and not _done[index]:
			Sounds.main.tell(&"mo_buff")
		elif choice.marked != _marked[index]:
			Sounds.main.tell(&"me_move")
		_marked[index] = choice.marked
		_done[index] = choice.is_done
