class_name QuickMath
extends RefCounted
## Finds the compiled math of [code]native[/code], which does the same as the scripts for cloth many times
## faster. There is none for some systems, such as the web, and then the scripts do it themselves.

## Has to be the version of the library, see [code]native/src/quick_cloth.cpp[/code].
const VERSION: int = 1
const LIBRARY: StringName = &"QuickCloth"

## The library, or null. Tests may take it away.
static var library: RefCounted = _find()


static func _find() -> RefCounted:
	if not ClassDB.class_exists(LIBRARY):
		return null
	var found: RefCounted = ClassDB.instantiate(LIBRARY)
	return found if found != null and found.call(&"version") == VERSION else null
