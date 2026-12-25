class_name ClothCrew
extends Node
## Lets cloth, sleeves and trousers of all fighters follow the bones, once before every picture.
##
## They are only ever looked at, so they don't have to move in every tick of the physics. A computer
## that falls behind has several ticks for each picture, and moving them in all of these made it fall
## behind further. Hanging cloth takes the longest, so without the library of [QuickMath] its steps are
## shared among the cores.
##
## It also paints parts whose look has changed, a few in every frame.
##
## [DamageableCharacter] signs up by itself.

## Milliseconds in every frame for painting parts that look different now, or that are about to be
## seen. One part is painted in any case.
const PAINT_TIME: float = 1.5

## Microseconds that all of this has taken so far. Whoever measures it may set it back.
static var time_spent: int = 0

static var _instance: ClothCrew
static var _members: Array[DamageableCharacter] = []

## The cloth that is worked on now, and the task that does it.
var _sheets: Array[SwiftClothRenderer] = []
var _tasks: PackedInt64Array = []


static func join(character: DamageableCharacter) -> void:
	_members.append(character)
	if is_instance_valid(_instance):
		return
	_instance = ClothCrew.new()
	_instance.name = &"ClothCrew"
	# The root is busy while a scene is put into it.
	character.get_tree().root.add_child.call_deferred(_instance)


static func leave(character: DamageableCharacter) -> void:
	_members.erase(character)


func _init() -> void:
	# After whatever still changes the pose or the clothes in this frame.
	process_priority = 100
	# The last tick before a pause counts too.
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	var start: int = Time.get_ticks_usec()
	_paint()
	# The compiled library is done before another core would even start.
	var has_library: bool = QuickMath.library != null
	SwiftCloth.waits = true
	for character: DamageableCharacter in _members:
		if character.has_late_parts():
			character.update_parts()
			for sheet: SwiftClothRenderer in character.get_cloth_renderers():
				if sheet.is_waiting() and has_library:
					sheet.solve()
					sheet.finish_update()
				elif sheet.is_waiting():
					# Another core starts right away, while this one goes on with the next fighter.
					_sheets.append(sheet)
					_tasks.append(WorkerThreadPool.add_task(sheet.solve, true))
	SwiftCloth.waits = false
	for index: int in _sheets.size():
		WorkerThreadPool.wait_for_task_completion(_tasks[index])
		_sheets[index].finish_update()
	_sheets.clear()
	_tasks.clear()
	time_spent += Time.get_ticks_usec() - start


## Paints for a moment, those first who can be seen.
func _paint() -> void:
	if PaintCache._kept.size() > PaintCache.ROOM:
		# It means to drop the oldest, but can't find it any more once the colors in its look have
		# changed. So in a long fight with many wounds it would grow forever.
		PaintCache._kept.clear()
	var until: int = Time.get_ticks_usec() + int(PAINT_TIME * 1000.0)
	for is_seen: bool in [true, false]:
		for character: DamageableCharacter in _members:
			while character.is_visible_in_tree() == is_seen and character.paint_next():
				if Time.get_ticks_usec() >= until:
					return
