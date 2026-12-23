class_name SavedCharacters
extends RefCounted
## The characters that players made and saved on this computer.
##
## Each is a small text file in [constant FOLDER], outside the project, so it works in an exported
## game and in a browser. The characters that come with the game are in [code]res://characters[/code]
## and not listed here.

const FOLDER: String = "user://characters"
## After the name, so that no name clashes with one that Windows keeps for itself.
const FILE_ENDING: String = "_fighter.json"


## Returns the names of all saved characters in alphabetical order.
static func list() -> Array[String]:
	var names: Array[String] = []
	if not DirAccess.dir_exists_absolute(FOLDER):
		return names
	for file: String in DirAccess.get_files_at(FOLDER):
		if file.ends_with(FILE_ENDING):
			var recipe: CharacterRecipe = _read(FOLDER.path_join(file))
			if recipe != null and _path_of(recipe.display_name).get_file() == file:
				names.append(recipe.display_name)
	names.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	return names


## Returns whether a character is saved as [param character_name]. Capitals make no difference.
static func has(character_name: String) -> bool:
	return FileAccess.file_exists(_path_of(character_name))


## Returns the character called [param character_name] with its weapon and shield, ready to give to a
## [DamageableCharacter]. Null if there is none or its file can't be read.
static func load_character(character_name: String) -> CharacterDefinition:
	var recipe: CharacterRecipe = load_recipe(character_name)
	return recipe.build() if recipe != null else null


## Returns what was chosen for the character called [param character_name], to change it. Null if
## there is none or its file can't be read.
static func load_recipe(character_name: String) -> CharacterRecipe:
	return _read(_path_of(character_name))


## Saves [param recipe] under its name, in place of the character that has that name.
static func save(recipe: CharacterRecipe) -> Error:
	if CharacterRecipe.clean_name(recipe.display_name) == "":
		return ERR_INVALID_PARAMETER
	var error: Error = DirAccess.make_dir_recursive_absolute(FOLDER)
	if error != OK:
		return error
	# Written next to the old file first, so that a crash doesn't cost the character.
	var path: String = _path_of(recipe.display_name)
	var draft: String = path + ".new"
	var file: FileAccess = FileAccess.open(draft, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(recipe.to_data(), "\t"))
	error = file.get_error()
	file.close()
	if error != OK:
		return error
	return DirAccess.rename_absolute(draft, path)


## Deletes the character called [param character_name] for good.
static func delete(character_name: String) -> Error:
	return DirAccess.remove_absolute(_path_of(character_name))


static func _path_of(character_name: String) -> String:
	var plain: String = CharacterRecipe.clean_name(character_name).to_lower().validate_filename()
	return FOLDER.path_join(plain + FILE_ENDING)


static func _read(path: String) -> CharacterRecipe:
	if not FileAccess.file_exists(path):
		return null
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		push_warning("%s is not a saved character." % path)
		return null
	return CharacterRecipe.from_data(json.data)
