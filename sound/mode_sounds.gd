class_name ModeSounds
extends Node
## Tells how the match goes: rounds, waves, bosses, who is down, and who sits down on the join screen. It only
## watches the mode that it hangs on.

## The door to the fight rings on for this long. The drum of the first round would drown in it.
const DOOR: int = 2500

static var _door_opened: int = -DOOR

var _mode: Node
var _phase: int = -1
var _wave: int = 0
var _down: Array[bool] = [false, false, false, false]
## What was on each seat: its fighter, or null, and whether its player was ready.
var _seats: Array[CharacterDefinition] = [null, null, null, null]
var _ready_seats: Array[bool] = [false, false, false, false]


func _init(of: Node) -> void:
	_mode = of
	process_physics_priority = 41
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if _mode is JoinScreen:
		_look_at_seats(false)
		_mode.tree_exiting.connect(_on_left)
		(_mode as JoinScreen).refused.connect(_on_refused)


func _process(_delta: float) -> void:
	if _mode is JoinScreen and Sounds.main != null:
		_look_at_seats(true)


func _physics_process(_delta: float) -> void:
	if Sounds.main == null:
		return
	if _mode is Duel:
		_follow_duel(_mode as Duel)
	elif _mode is Survival:
		_follow_survival(_mode as Survival)


func _follow_duel(duel: Duel) -> void:
	if duel.phase == _phase:
		return
	_phase = duel.phase
	match duel.phase:
		Duel.Phase.COUNTDOWN:
			if Time.get_ticks_msec() - _door_opened > DOOR:
				Sounds.main.tell(&"mo_round")
		Duel.Phase.FIGHT:
			Sounds.main.tell(&"pa_draw")
		Duel.Phase.ROUND_OVER, Duel.Phase.MATCH_OVER:
			if duel._find_standing().size() == 1:
				Sounds.main.tell(&"mo_match" if duel.phase == Duel.Phase.MATCH_OVER else &"mo_win")


func _follow_survival(survival: Survival) -> void:
	var is_back: bool = false
	for index: int in survival._bodies.size():
		var is_down: bool = survival._bodies[index].is_dead()
		if is_down and not _down[index] and survival._bodies.size() > 1:
			Sounds.main.tell(&"mo_down")
		is_back = is_back or _down[index] and not is_down
		_down[index] = is_down
	if is_back:
		Sounds.main.tell(&"mo_rez")
	if survival.phase == _phase and survival.wave == _wave:
		return
	_phase = survival.phase
	_wave = survival.wave
	match survival.phase:
		Survival.Phase.GET_READY:
			if survival._plan.has_boss():
				Sounds.main.tell(&"mo_boss")
		Survival.Phase.WAVE:
			Sounds.main.tell(&"pa_draw")
			if not survival._plan.has_boss():
				Sounds.main.tell(&"mo_wave")
		Survival.Phase.WAVE_WON:
			Sounds.main.tell(&"mo_clear")
		Survival.Phase.LOST:
			Sounds.main.tell(&"mo_lose")


# ---- The join screen

func _look_at_seats(is_heard: bool) -> void:
	var places: Array = (_mode as JoinScreen)._places
	for index: int in places.size():
		var place: JoinScreen.Place = places[index]
		var fighter: CharacterDefinition = place.seat.character if place != null else null
		var is_ready_now: bool = place != null and place.is_ready
		if is_heard:
			if is_ready_now != _ready_seats[index] and place != null and not place.seat.is_computer:
				Sounds.main.tell(&"me_ready" if is_ready_now else &"me_unready")
			elif fighter != _seats[index]:
				var key: StringName = &"me_char"
				if fighter == null or _seats[index] == null:
					key = &"me_back" if fighter == null else &"me_ok"
				Sounds.main.tell(key)
		_seats[index] = fighter
		_ready_seats[index] = is_ready_now


func _on_refused() -> void:
	if Sounds.main != null:
		Sounds.main.tell(&"me_no")


## The fight begins when everyone was ready.
func _on_left() -> void:
	if Sounds.main == null or not (_mode as JoinScreen)._is_everyone_ready():
		return
	if (_mode as JoinScreen)._start_in <= 0.0:
		_door_opened = Time.get_ticks_msec()
		Sounds.main.tell(&"me_start")
