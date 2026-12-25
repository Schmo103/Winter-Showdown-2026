class_name Combo
extends RefCounted
## Keeps track of where a fighter is in a combo of their weapon, see [member AttackSet.combos]. The first blow
## decides which one it is.
##
## Each blow of it follows if its button is pressed from the strike of the one before until shortly after
## that is over. A button that comes sooner or later, or another one, strikes the usual blow. A block, a
## parry, a miss or being hit ends the combo. With nobody near it goes on, so that it can be practiced.

var _body: FighterBody
var _combo: WeaponCombo
## Which blow of the combo is playing, or -1.
var _step: int = -1
## Whether the next one may follow.
var _is_open: bool = false
## Whether the blow that is playing is meant for someone.
var _has_target: bool = false
var _playing: ActionClip


func _init(body: FighterBody) -> void:
	_body = body


## Call this for everything that the fighter starts to do.
func start(clip: ActionClip, has_target: bool) -> void:
	var book: AttackBook = _body.rules.attacks
	if book.follows(clip) and _combo != null and _step + 1 < _combo.buttons.size():
		_step += 1
	else:
		_combo = null
		if book.find_drawn(clip) != null:
			_combo = book.find_combo(_body.character.definition, book.kind_of(clip))
		_step = 0 if _combo != null else -1
	_is_open = _step >= 0
	_has_target = has_target
	_playing = clip


## Ends the combo. The blow that is playing goes on.
func stop() -> void:
	_is_open = false


## Ends the combo if the blow that touched nothing was meant for someone.
func miss() -> void:
	if _has_target:
		stop()


## Returns whether [param clip] is the last blow of a combo of which all the others hit.
func is_finisher(clip: ActionClip) -> bool:
	return _is_open and _step > 0 and _step == _combo.buttons.size() - 1 and clip == _playing


## Returns the [enum AttackBook.Kind] of the blow that may follow the one that is playing, or -1.
func get_next() -> int:
	if not _is_open or _combo == null or _step + 1 >= _combo.buttons.size():
		return -1
	if _body.character.get_action() != _playing:
		return -1
	return _combo.buttons[_step + 1]


## Returns the finisher that may follow the blow that is playing, or null if another blow comes first or the
## fighter can't do it.
func get_next_finisher() -> Finisher:
	if get_next() < 0 or _step + 2 < _combo.buttons.size() or _combo.finisher == null:
		return null
	return _combo.finisher if _body.can_finish(_combo.finisher) else null


## Call this when the button for [param kind] is pressed. Returns the blow that it goes on with, or null.
## The wrong button, or one pressed much too soon, ends the combo, so that hammering the buttons does not
## get anyone through it.
func press(kind: int) -> ActionClip:
	var next: int = get_next()
	if next < 0:
		return null
	var time: float = _body.character.get_action_time()
	if time > _playing.next_from + _body.rules.combo_patience:
		return null
	if next != kind or time < _playing.strike_from - _body.rules.combo_haste:
		stop()
		return null
	var finisher: Finisher = get_next_finisher()
	if finisher != null:
		return _body.rules.attacks.find_link(_playing, finisher)
	return _body.rules.attacks.find_follow_up(_playing, _body.pick_drawn(kind))


## Returns whether [param clip], a blow that follows, can start now.
func is_ready() -> bool:
	return get_next() >= 0 and _body.character.get_action_time() >= get_leave_time()


## Returns when in the blow that is playing the next one takes over.
func get_leave_time() -> float:
	return ComboLink.leaves_at(_playing)


## Returns how far from the attacker the opponent has to be now, in pixels, so that the next blow lands on
## them where it should. It is as far as the attacker still steps in until then. 0 if nothing follows.
func find_next_spot() -> float:
	var kind: int = get_next()
	if kind < 0:
		return 0.0
	var time: float = _body.character.get_action_time()
	var way: float = maxf(DrawnBlow.travel(_playing, time, get_leave_time()), 0.0)
	var unit: float = _body.character.get_leg_length() / 100.0
	var finisher: Finisher = get_next_finisher()
	if finisher != null:
		return (way + finisher.starts_at / finisher.drawn_leg * 100.0) * unit * _body.get_size()
	var next: DrawnBlow = _body.pick_drawn(kind)
	way += DrawnBlow.travel(next.clip, 0.0, next.lands_at)
	return (way * unit + next.meets_at) * _body.get_size()
