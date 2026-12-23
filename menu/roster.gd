class_name Roster
extends RefCounted
## The characters that can be picked for a fight: those that players made, then those that come with
## the game.

const BUILT_IN: String = "res://characters"


class Entry:
	extends RefCounted
	var name: String
	var is_saved: bool
	## Where a character of the game is.
	var path: String
	var _loaded: CharacterDefinition

	## Returns the character, or null if its file can't be read.
	func load_character() -> CharacterDefinition:
		if _loaded == null:
			if is_saved:
				_loaded = SavedCharacters.load_character(name)
			else:
				_loaded = load(path) as CharacterDefinition
		return _loaded


static func list() -> Array[Entry]:
	var entries: Array[Entry] = []
	for saved: String in SavedCharacters.list():
		var entry: Entry = Entry.new()
		entry.name = saved
		entry.is_saved = true
		entries.append(entry)
	for file: String in DirAccess.get_files_at(BUILT_IN):
		# In an exported game the files have another ending.
		var plain: String = file.trim_suffix(".remap")
		if plain.get_extension() != "tres":
			continue
		var entry: Entry = Entry.new()
		entry.path = BUILT_IN.path_join(plain)
		entry.name = plain.get_basename().capitalize()
		entries.append(entry)
	return entries
