class_name SoundBank
extends RefCounted
## All sounds of the game, out of one locked file.
##
## Their license allows them in games but not as sound files that anyone can take, and this
## repository is public. So they are never in it one by one, see sound/README.md.
##
## A sound has a key, such as [code]hit_axe[/code]. Under it are one or more choices that owen
## approved, a, b and c, each with a few variations. [method pick] takes another one every time, except
## for menus, see [constant ALWAYS].

const FILE: String = "res://sound/sounds.pack"
const LOCK: String = "bloodrime, not for taking apart"
const OPTIONS: String = "abc"
## Menus always sound the same, so owen wants. This is the choice that plays, and the place to swap one.
const ALWAYS: Dictionary[StringName, String] = {
	&"me_move": "a",  # tiny ice tick
	&"me_ok": "c",  # sword tap
	&"me_back": "a",  # soft low knock
	&"me_no": "a",  # locked bolt
	&"me_char": "b",  # quick swish
	&"me_ready": "b",  # quick freeze
	&"me_unready": "a",  # thin ice breaks
	&"me_pause": "b",  # freeze
	&"me_start": "c",  # drum and blade
	&"mo_offer": "a",  # icy shimmer
	&"mo_buff": "b",  # forged steel
	&"wo_menu": "a",  # calm winter wind
}


## One recording.
class Clip:
	extends RefCounted
	var name: String
	## Seconds from its start to the moment that has to fall together with what is seen: the hit, or
	## the loudest point of a rush of air.
	var at: float = 0.0
	var length: float = 0.0
	var _from: int = 0
	var _size: int = 0
	## 0 for Ogg Vorbis, otherwise it is short and kept in a form that costs next to nothing to play.
	var _rate: int = 0
	var _is_stereo: bool = false
	var _stream: AudioStream


var _clips: Dictionary[String, Clip] = {}
## The clips of each key, by choice.
var _choices: Dictionary[StringName, Dictionary] = {}
var _last: Dictionary[StringName, Clip] = {}
var _data: PackedByteArray = []


func _init() -> void:
	var file: FileAccess = FileAccess.open_encrypted_with_pass(FILE, FileAccess.READ, LOCK)
	if file == null:
		push_warning("No sounds: %s" % error_string(FileAccess.get_open_error()))
		return
	var index: Dictionary = JSON.parse_string(file.get_pascal_string())
	_data = file.get_buffer(file.get_length() - file.get_position())
	for name: String in index:
		var entry: Dictionary = index[name]
		var clip: Clip = Clip.new()
		clip.name = name
		clip.at = entry.at
		clip.length = entry.length
		clip._from = int(entry.from)
		clip._size = int(entry.size)
		clip._rate = int(entry.get("rate", 0))
		clip._is_stereo = entry.get("stereo", false)
		_clips[name] = clip
		_sort_in(clip)


func has(key: StringName) -> bool:
	return _choices.has(key)


## Returns the clip called [param name], or null.
func find(name: String) -> Clip:
	return _clips.get(name)


## Returns a clip of [param key] that is not the one from last time, or null if there is none. Every
## choice comes as often as the others. [param option] asks for one of them, such as "a". Of those that
## need more than [param most] seconds to get to their moment, only the quickest is taken.
func pick(key: StringName, option: String = "", most: float = INF) -> Clip:
	var choices: Dictionary = _choices.get(key, {})
	if choices.is_empty():
		return null
	if option.is_empty():
		option = ALWAYS.get(key, "")
	var letters: Array = choices.keys() if option.is_empty() else [option]
	letters.shuffle()
	var known: Array[Clip] = []
	for letter: String in letters:
		known.assign(choices.get(letter, []).filter(
			func(clip: Clip) -> bool: return clip.at <= most
		))
		if not known.is_empty():
			break
	if known.is_empty():
		var quickest: Clip = null
		for clips: Array in choices.values():
			for clip: Clip in clips:
				quickest = clip if quickest == null or clip.at < quickest.at else quickest
		return quickest
	if known.size() > 1:
		known.erase(_last.get(key))
	_last[key] = known.pick_random()
	return _last[key]


func get_stream(clip: Clip) -> AudioStream:
	if clip._stream != null:
		return clip._stream
	var bytes: PackedByteArray = _data.slice(clip._from, clip._from + clip._size)
	if clip._rate == 0:
		var long: AudioStreamOggVorbis = AudioStreamOggVorbis.load_from_buffer(bytes)
		clip._stream = long
	else:
		var short: AudioStreamWAV = AudioStreamWAV.new()
		short.format = AudioStreamWAV.FORMAT_QOA
		short.mix_rate = clip._rate
		short.stereo = clip._is_stereo
		short.data = bytes
		clip._stream = short
	return clip._stream


## The names are a key, a choice and a number: hit_axe_b2. Those of finishers are asked for by name.
func _sort_in(clip: Clip) -> void:
	var cut: int = clip.name.rfind("_")
	var letter: String = clip.name.substr(cut + 1, 1)
	if not OPTIONS.contains(letter):
		return
	var key: StringName = StringName(clip.name.left(cut))
	if not _choices.has(key):
		_choices[key] = {}
	if not _choices[key].has(letter):
		_choices[key][letter] = []
	_choices[key][letter].append(clip)
