class_name KitShelf
extends RefCounted
## Finds the part kits and the ready-made characters that a player can build a character from.
##
## A kit is known by its group and the name of its file without the ending, like
## [code]hair[/code] and [code]hero_long[/code]. That is what gets saved, so files keep working
## when the kits move to another folder. The addon's own list only works in the editor, because an
## exported game stores its resources under other names.

const KitLibrary: GDScript = preload("res://addons/character_designer/editor/tools/kit_library.gd")
const CHARACTERS_FOLDER: String = "res://characters"
## What a new character looks like at first.
const FIRST_LOOK: String = "wanderer"
## A plain body to put kits on. All kits are drawn for it.
const PLAIN_LOOK: String = "hero"
const PLAIN_PATH: String = "res://addons/character_designer/presets/hero/hero.tres"
const BODY: StringName = &"hero"

## The kits of each group by their id, once they were asked for.
static var _kits: Dictionary[StringName, Dictionary] = {}


## Returns the groups that have kits, from head to toe.
static func get_groups() -> Array[StringName]:
	var found: Array[StringName] = []
	for folder: String in KitLibrary.FOLDERS:
		for entry: String in _list(folder):
			var group: StringName = StringName(entry.trim_suffix("/"))
			if entry.ends_with("/") and not found.has(group) and not get_kits(group).is_empty():
				found.append(group)
	return KitLibrary.sort_groups(found)


## Returns the kits of [param group] by their id. Kits in [code]res://characters/kits[/code] take
## the place of the addon's with the same id.
static func get_kits(group: StringName) -> Dictionary[String, PartKit]:
	if _kits.has(group):
		return _kits[group]
	var kits: Dictionary[String, PartKit] = {}
	for folder: String in KitLibrary.FOLDERS:
		var place: String = folder.path_join(String(group))
		for file: String in _list(place):
			if file.get_extension() != "tres":
				continue
			var kit: PartKit = load(place.path_join(file)) as PartKit
			if kit != null and kit.group == group and kit.body == BODY:
				kits[file.get_basename()] = kit
	_kits[group] = kits
	return kits


## Returns the kit called [param id], or null if there is none.
static func find_kit(group: StringName, id: String) -> PartKit:
	return get_kits(group).get(id)


## Returns the id of the kit of [param group] that adds nothing, or "" if every kit adds something.
static func find_empty_kit(group: StringName) -> String:
	var kits: Dictionary[String, PartKit] = get_kits(group)
	for id: String in kits:
		if kits[id].parts.is_empty():
			return id
	return ""


## Returns the ids of the characters to start from, the plain one last.
static func get_looks() -> Array[String]:
	var looks: Array[String] = []
	for file: String in _list(CHARACTERS_FOLDER):
		if file.get_extension() == "tres":
			looks.append(file.get_basename())
	looks.append(PLAIN_LOOK)
	return looks


## Returns the character called [param id], or null if there is none that kits fit on.
static func find_look(id: String) -> CharacterDefinition:
	if not get_looks().has(id):
		return null
	var path: String = CHARACTERS_FOLDER.path_join(id + ".tres")
	var look: CharacterDefinition = load(PLAIN_PATH if id == PLAIN_LOOK else path)
	return look if look != null and look.rig != null and look.rig.body == BODY else null


## Returns what is in [param folder], with a slash after the names of folders. Empty if there is no
## such folder.
static func _list(folder: String) -> PackedStringArray:
	var entries: PackedStringArray = ResourceLoader.list_directory(folder)
	entries.sort()
	return entries
