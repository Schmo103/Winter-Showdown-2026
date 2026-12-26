class_name Combo
extends RefCounted
## Keeps track of where a fighter is in a combo of their weapon, see [member AttackSet.combos]. The first step
## decides which one it is: a blow, a kick, or a block that stopped something.
##
## Each blow of it follows if its button is pressed from the start of the one before until shortly after that
## is over. It waits for its moment by itself. Another button strikes the usual blow. A block, a parry, a miss
## or being hit ends the combo, but a kick gets through a block. With nobody near it goes on, so that it can be
## practiced.
##
## Its finisher only comes if every step before it hit, or else the last button strikes the usual blow. Those with
## [member Finisher.comes_freely] also come after steps that touched nothing.

var _body: FighterBody
var _combo: WeaponCombo
## Which step of the combo is playing, or -1.
var _step: int = -1
## Whether the next one may follow.
var _is_open: bool = false
## Whether the blow that is playing is meant for someone.
var _has_target: bool = false
## Whether the blow that is playing hit someone, or broke their guard.
var _has_landed: bool = false
## Whether all the steps before it did. A block that stopped something counts.
var _is_earned: bool = false
## The blow that is playing, or null right after a block.
var _playing: ActionClip
## Seconds left to answer a block with the next step.
var _answers_for: float = 0.0


func _init(body: FighterBody) -> void:
	_body = body


func step(delta: float) -> void:
	_answers_for = maxf(_answers_for - delta, 0.0)


## Call this for everything that the fighter starts to do.
func start(clip: ActionClip, has_target: bool) -> void:
	var book: AttackBook = _body.rules.attacks
	if is_after_block() and clip.kind == ActionClip.Kind.DEFENSE:
		# They raise the guard again and can still answer.
		return
	if book.follows(clip) and _combo != null and _step + 1 < _combo.buttons.size():
		_step += 1
		_is_earned = _is_earned and _has_landed
	else:
		_combo = null
		if book.find_drawn(clip) != null or clip.id == AttackBook.KICK:
			_combo = book.find_combo(_body.character.definition, book.kind_of(clip))
		_step = 0 if _combo != null else -1
		_is_earned = true
	_is_open = _step >= 0
	_has_target = has_target
	_has_landed = false
	_playing = clip


## Call this when the guard of the fighter stopped a blow. Some combos begin with that.
func start_with_block() -> void:
	_combo = _body.rules.attacks.find_combo(_body.character.definition, AttackBook.Kind.BLOCK)
	_step = 0 if _combo != null else -1
	_is_open = _combo != null
	_is_earned = true
	_has_landed = true
	_playing = null
	_answers_for = _body.rules.combo_answer_time


## Ends the combo. The blow that is playing goes on.
func stop() -> void:
	_is_open = false


## Call this when [param clip] hit someone or broke their guard.
func land(clip: ActionClip) -> void:
	if clip == _playing:
		_has_landed = true


## Ends the combo if the blow that touched nothing was meant for someone, unless its finisher comes freely.
func miss() -> void:
	if _has_target and not _comes_freely():
		stop()


func _comes_freely() -> bool:
	return _combo != null and _combo.finisher != null and _combo.finisher.comes_freely


## Returns whether every step before the one that is playing hit.
func is_earned() -> bool:
	return _is_earned


## Returns whether the fighter just blocked, and a combo goes on from there.
func is_after_block() -> bool:
	return _is_open and _step == 0 and _playing == null and _answers_for > 0.0


## Returns whether the combo began with a block.
func began_with_block() -> bool:
	return _is_open and _combo != null and _combo.buttons[0] == AttackBook.Kind.BLOCK


## Returns whether it is the combo of three steps, which hits harder at the end than the one of two.
func is_long() -> bool:
	return _combo != null and _combo.buttons.size() > 2


## Returns whether [param clip] is the last blow of a combo of which all the others hit.
func is_finisher(clip: ActionClip) -> bool:
	var is_last: bool = _step > 0 and _step == _combo.buttons.size() - 1
	return _is_open and _is_earned and is_last and clip == _playing


## Returns the [enum AttackBook.Kind] of the blow that may follow the one that is playing or the block that just
## stopped one, or -1.
func get_next() -> int:
	if not _is_open or _combo == null or _step + 1 >= _combo.buttons.size():
		return -1
	var doing: ActionClip = _body.character.get_action()
	if _playing == null:
		if not is_after_block() or doing != null and doing.kind != ActionClip.Kind.DEFENSE:
			return -1
	elif doing != _playing:
		return -1
	return _combo.buttons[_step + 1]


## Returns the finisher that may follow the blow that is playing, or null if another blow comes first or the
## fighter can't do it.
func get_next_finisher() -> Finisher:
	if get_next() < 0 or _step + 2 < _combo.buttons.size() or _combo.finisher == null:
		return null
	return _combo.finisher if _body.can_finish(_combo.finisher) else null


## Call this when the button for [param kind] is pressed. Returns the blow that it goes on with, or null. The
## wrong button ends the combo, so that hammering the buttons does not get anyone through it.
func press(kind: int) -> ActionClip:
	var next: int = get_next()
	if next < 0:
		return null
	var book: AttackBook = _body.rules.attacks
	var before: ActionClip = _playing
	if before == null:
		before = book.find_stance(_body.character.definition, _body.stance)
	elif _body.character.get_action_time() > before.next_from + _body.rules.combo_patience:
		return null
	if next != kind or before == null:
		stop()
		return null
	var finisher: Finisher = get_next_finisher()
	if finisher != null:
		return book.find_link(before, finisher)
	return book.find_follow_up(before, _body.pick_drawn(kind))


## Returns whether the blow that follows can start now. Ends the combo if the one before it has not hit whom it was
## meant for by then.
func is_ready() -> bool:
	if get_next() < 0 or _body.character.get_action_time() < get_leave_time():
		return false
	if not _has_landed:
		miss()
	return _is_open


## Returns what to play when [method is_ready], instead of [param clip] that [method press] gave: the usual blow
## if that is a finisher which needs hits that did not land, or someone to get hold of.
func settle(clip: ActionClip) -> ActionClip:
	var book: AttackBook = _body.rules.attacks
	var finisher: Finisher = book.find_finisher(clip)
	if finisher == null or finisher.comes_freely:
		return clip
	if _is_earned and _has_landed and _body.has_victim(finisher):
		return clip
	var kind: int = get_next()
	var before: ActionClip = _playing
	if before == null:
		before = book.find_stance(_body.character.definition, _body.stance)
	return book.find_follow_up(before, _body.pick_drawn(kind))


## Returns when in the blow that is playing the next one takes over. After a block it can come at once.
func get_leave_time() -> float:
	return ComboLink.leaves_at(_playing) if _playing != null else 0.0


## Returns how far from the attacker the opponent has to be now, in pixels, so that the next blow lands on
## them where it should. It is as far as the attacker still steps in until then. 0 if nothing follows.
func find_next_spot() -> float:
	var kind: int = get_next()
	if kind < 0:
		return 0.0
	var way: float = 0.0
	if _playing != null:
		var time: float = _body.character.get_action_time()
		way = maxf(DrawnBlow.travel(_playing, time, get_leave_time()), 0.0)
	var unit: float = _body.character.get_leg_length() / 100.0
	var finisher: Finisher = get_next_finisher()
	if finisher != null:
		return (way + finisher.starts_at / finisher.drawn_leg * 100.0) * unit * _body.get_size()
	var next: DrawnBlow = _body.pick_drawn(kind)
	way += DrawnBlow.travel(next.clip, 0.0, next.lands_at)
	return (way * unit + next.meets_at) * _body.get_size()
