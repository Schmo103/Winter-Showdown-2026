class_name FinisherSounds
extends Node
## Plays the layers of a [FinisherScore] along with one [FinisherPlay].
##
## Finishers wait, hurry, freeze and get blocked. So this never counts seconds of its own: in every tick it asks
## how long it is until a cue, and a layer that rises up to one starts just early enough. What is hit is heard in
## the tick in which the cue runs. If the finisher ends before it got anyone, everything goes quiet.

const LETS_GO: float = 0.12
const WET_INSTEAD: StringName = &"ar_leather"


class Layer:
	extends RefCounted
	var clip: SoundBank.Clip
	var kind: FinisherScore.Kind
	var is_wet: bool
	## Its cue, or -1 for the moment when it catches.
	var cue: int
	var shift: float
	## Real seconds until it is heard, once its cue ran.
	var waits: float = INF
	var is_done: bool = false


var play: FinisherPlay

var _layers: Array[Layer] = []
var _voices: Array[Sounds.Voice] = []
var _has_caught: bool = false
var _is_over: bool = false


func _init(of: FinisherPlay) -> void:
	play = of
	# Right after the finisher.
	process_physics_priority = 6


func _ready() -> void:
	var title: StringName = StringName(play.finisher.resource_path.get_file().get_basename())
	var choices: Array = FinisherScore.LAYERS.get(title, [])
	play.struck.connect(_on_struck)
	if choices.is_empty() or Sounds.main == null:
		return
	var choice: int = randi() % choices.size()
	for index: int in choices[choice].size():
		var row: Array = choices[choice][index]
		var layer: Layer = Layer.new()
		layer.cue = _find_cue(row[0])
		layer.shift = row[1]
		layer.kind = row[2]
		layer.is_wet = row[3]
		layer.clip = Sounds.main.bank.find("fin_%s_%s_%d" % [title, SoundBank.OPTIONS[choice], index])
		if layer.clip == null or layer.cue < -1:
			continue
		_layers.append(layer)
	_follow(0.0)


func _physics_process(delta: float) -> void:
	_follow(delta)


func _follow(delta: float) -> void:
	if Sounds.main == null or _is_over:
		return
	if play.phase == FinisherPlay.Phase.MISSED:
		_stop()
		return
	if not _has_caught and play.has_them():
		_has_caught = true
		Sounds.main.play(&"fi_start", _place())
	for layer: Layer in _layers:
		if not layer.is_done:
			_step_layer(layer, delta)


func _step_layer(layer: Layer, delta: float) -> void:
	if layer.waits < INF:
		layer.waits -= delta
		if layer.waits <= 0.0:
			_start(layer, -layer.waits)
		return
	if layer.kind == FinisherScore.Kind.RISES:
		var left: float = _time_until(layer)
		if left <= layer.clip.at:
			_start(layer, layer.clip.at - left)
	elif layer.shift < 0.0:
		var left: float = _time_until(layer)
		if left <= 0.0:
			_start(layer, -left)
	elif _has_run(layer.cue):
		layer.waits = layer.shift
		if layer.shift <= 0.0:
			_start(layer, 0.0)


func _start(layer: Layer, skipped: float) -> void:
	layer.is_done = true
	if skipped >= layer.clip.length:
		return
	if layer.kind == FinisherScore.Kind.HITS_SOMEONE:
		if play.victim == null or play.phase != FinisherPlay.Phase.HAS_THEM:
			return
		if layer.is_wet and not Gore.has_blood():
			Sounds.main.play(WET_INSTEAD, _place())
			return
	# What hits has no time to lose, but nothing to leave out either.
	var from: float = skipped if layer.kind in [FinisherScore.Kind.RISES, FinisherScore.Kind.STARTS] else 0.0
	var voice: Sounds.Voice = Sounds.main.play_at(layer.clip, _place(), 0.0, from, 1.0)
	if voice != null and layer.kind in [FinisherScore.Kind.RISES, FinisherScore.Kind.STARTS]:
		_voices.append(voice)


## A finisher that is not in the score yet sounds like the weapon.
func _on_struck(settings: Dictionary, _gap: float) -> void:
	if Sounds.main == null or play.victim == null or not _layers.is_empty():
		return
	var body: FighterBody = play.victim.body
	var blow: Blow = play._make_blow(settings)
	var sounds: FighterSounds = FighterSounds.of(body)
	if sounds != null:
		var outcome: Vitals.Outcome = Vitals.Outcome.new()
		outcome.health_lost = blow.total()
		sounds.play_impact(blow, outcome)


func _place() -> Vector2:
	var by: Vector2 = play.attacker.place()
	if play.victim != null and is_instance_valid(play.victim.body):
		by = (by + play.victim.place()) * 0.5
	return by + Vector2(0.0, -50.0)


func _stop() -> void:
	_is_over = true
	for voice: Sounds.Voice in _voices:
		voice.fade(LETS_GO)
	_voices.clear()


func _exit_tree() -> void:
	if _is_over or play._time >= play.finisher.ends_at:
		return
	_stop()


# ---- When

func _has_run(cue: int) -> bool:
	return play.phase != FinisherPlay.Phase.WINDS_UP if cue < 0 else play._next > cue


## Returns the real seconds until the moment of [param layer]. Until it catches the finisher runs faster, and
## hits on the way make it stand still.
func _time_until(layer: Layer) -> float:
	var finisher: Finisher = play.finisher
	var goal: float = finisher.catches_at if layer.cue < 0 else finisher.cues[layer.cue].time
	goal += layer.shift
	var now: float = play._time
	var left: float = goal - now
	if play.phase == FinisherPlay.Phase.WINDS_UP:
		var hurried: float = minf(goal, finisher.catches_at) - now
		left = hurried / finisher.hurry + maxf(goal - finisher.catches_at, 0.0)
	left += maxf(play._paused, 0.0)
	for index: int in range(play._next, finisher.cues.size()):
		var cue: FinisherCue = finisher.cues[index]
		if cue.time >= goal or index == layer.cue:
			break
		if cue.act == &"pause":
			left += float(cue.settings.time)
		elif cue.act == &"hit" and play.victim != null and play.phase != FinisherPlay.Phase.ALONE:
			left += float(cue.settings.get("stop", 0.05))
	return left


## Returns the number of the cue that [param moment] names, -1 for the catch and -2 if there is none.
func _find_cue(moment: String) -> int:
	if moment == "catch":
		return -1
	var words: PackedStringArray = moment.split(" ")
	var act: PackedStringArray = words[0].split(":")
	var wanted: int = 1 if words.size() < 2 or not words[1].is_valid_int() else words[1].to_int()
	for index: int in play.finisher.cues.size():
		var cue: FinisherCue = play.finisher.cues[index]
		if cue.act != act[0] or act.size() > 1 and cue.settings.get("picture", "") != act[1]:
			continue
		if words[1] in ["on", "off"] and cue.settings.get("on", false) != (words[1] == "on"):
			continue
		wanted -= 1
		if wanted == 0:
			return index
	return -2
