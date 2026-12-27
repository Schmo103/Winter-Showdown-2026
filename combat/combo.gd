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
## [member Finisher.comes_freely] also come after steps that touched nothing. The strongest ones need their
## [ComboSituation] too.

## How long after a run and after a roll a blow still counts as coming out of it.
const RUN_COUNTS_FOR: float = 0.2
const ROLL_COUNTS_FOR: float = 0.7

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
## Seconds since the fighter ran or dashed, and since they rolled.
var _since_run: float = INF
var _since_roll: float = INF
## How the combo began, for its [ComboSituation]: out of a run, after a roll, with a parry, and by hitting someone
## who was open, who was striking, or whose guard it broke.
var _ran: bool = false
var _rolled: bool = false
var _parried: bool = false
var _was_open: bool = false
var _was_striking: bool = false
var _broke_guard: bool = false
## Whom the last blow hit.
var _victim: FighterBody


func _init(body: FighterBody) -> void:
	_body = body


func step(delta: float) -> void:
	_answers_for = maxf(_answers_for - delta, 0.0)
	_since_run = 0.0 if _body.is_running() else _since_run + delta
	_since_roll = 0.0 if _body.is_rolling() else _since_roll + delta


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
		_begin()
	_is_open = _step >= 0
	_has_target = has_target
	_has_landed = false
	_playing = clip


func _begin() -> void:
	_ran = _since_run <= RUN_COUNTS_FOR
	_rolled = _since_roll <= ROLL_COUNTS_FOR
	_parried = false
	_was_open = false
	_was_striking = false
	_broke_guard = false
	_victim = null


## Call this when the guard of the fighter stopped a blow. Some combos begin with that. [param with_parry] is
## true if it threw the blow back.
func start_with_block(with_parry: bool = false) -> void:
	_begin()
	_parried = with_parry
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


## Call this when [param clip] hit [param victim] or broke their guard, before they feel it.
func land(clip: ActionClip, victim: FighterBody) -> void:
	if clip != _playing:
		return
	_has_landed = true
	_victim = victim
	if _step == 0:
		_was_open = victim.is_open()
		_was_striking = victim.is_about_to_hit()
		_broke_guard = victim.is_guarding()


## Ends the combo if the blow that touched nothing was meant for someone, unless its finisher comes freely.
func miss() -> void:
	if _has_target and not (_comes_freely() and is_fitting()):
		stop()


func _comes_freely() -> bool:
	return _combo != null and _combo.finisher != null and _combo.finisher.comes_freely


## Returns whether this is the moment for the finisher, as far as the steps until now show.
func is_fitting() -> bool:
	if _combo == null:
		return false
	match _combo.situation:
		ComboSituation.Id.RUNNING:
			return _ran
		ComboSituation.Id.ROLLED:
			return _rolled
		ComboSituation.Id.HURT:
			return _body.is_hurt()
		ComboSituation.Id.THEY_ARE_HURT:
			return is_instance_valid(_victim) and _victim.is_hurt()
		ComboSituation.Id.OPEN:
			return _was_open
		ComboSituation.Id.FAR:
			# A blow that was blocked ends the combo, so this one touched nobody.
			return _playing != null and not _has_landed and _body.character.get_action_time() > _playing.strike_to
		ComboSituation.Id.STRIKING:
			return _was_striking
		ComboSituation.Id.GUARD_BROKEN:
			return _broke_guard
		ComboSituation.Id.PARRIED:
			return _parried
	return true


## Returns the button that brings a finisher which only comes at certain moments, if this is one, or -1.
func get_chance() -> int:
	if not _is_open or not is_strong() or not is_fitting() or get_next_finisher() == null:
		return -1
	return get_next()


## Returns whether every step before the one that is playing hit.
func is_earned() -> bool:
	return _is_earned


## Returns whether the fighter just blocked, and a combo goes on from there.
func is_after_block() -> bool:
	return _is_open and _step == 0 and _playing == null and _answers_for > 0.0


## Returns whether the combo began with a block.
func began_with_block() -> bool:
	return _is_open and is_counter()


## Returns whether the combo began with a block, also when it is over.
func is_counter() -> bool:
	return _combo != null and _combo.buttons[0] == AttackBook.Kind.BLOCK


## Returns which share of its damage its finisher does. A plain block only earns a light blow, and it comes for less
## too if the steps before it touched nobody.
func get_finisher_share() -> float:
	var rules: CombatRules = _body.rules
	if not _is_earned:
		return rules.free_finisher_damage
	return rules.blocked_finisher_damage if is_counter() and not _parried else 1.0


## Returns whether it is the combo that only works at certain moments, and hits harder at the end than the other.
func is_strong() -> bool:
	return _combo != null and _combo.situation != ComboSituation.Id.ANY


## Returns whether [param clip] is the last blow of a combo of which all the others hit, at the right moment.
func is_finisher(clip: ActionClip) -> bool:
	var is_last: bool = _step > 0 and _step == _combo.buttons.size() - 1
	return _is_open and _is_earned and is_last and clip == _playing and is_fitting()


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


## Returns the finisher that may follow the blow that is playing, or null if another blow comes first, this is not
## the moment for it, or the fighter can't do it.
func get_next_finisher() -> Finisher:
	if get_next() < 0 or _step + 2 < _combo.buttons.size() or _combo.finisher == null or not is_fitting():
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


## Returns whether the blow that is playing has hit and the button for the next one still counts.
func is_waiting() -> bool:
	if get_next() < 0 or not _has_landed or _playing == null:
		return false
	return _body.character.get_action_time() <= _playing.next_from + _body.rules.combo_patience


## Returns whether the blow that follows can start now. Ends the combo if the one before it has not hit whom it was
## meant for by then.
func is_ready() -> bool:
	if get_next() < 0 or _body.character.get_action_time() < get_leave_time():
		return false
	if not _has_landed:
		miss()
	return _is_open


## Returns what to play when [method is_ready]. Only now it shows whether that is the finisher: it may need hits
## that did not land, someone to get hold of, or a moment that did not come. Otherwise it is the usual blow.
func settle() -> ActionClip:
	var book: AttackBook = _body.rules.attacks
	var before: ActionClip = _playing
	if before == null:
		before = book.find_stance(_body.character.definition, _body.stance)
	var finisher: Finisher = get_next_finisher()
	if finisher != null:
		if finisher.comes_freely or _is_earned and _has_landed and _body.has_victim(finisher):
			return book.find_link(before, finisher)
	return book.find_follow_up(before, _body.pick_drawn(get_next()))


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
