class_name MatchSettings
extends RefCounted

## What the host chose for a match. The multiplayer template's lobby menus send this to every peer as a Dictionary (Lobby.match_settings).
## Empty for now: add a variable here, and to to_dict() and from_dict(), for each option such as map or rounds to win.


func to_dict() -> Dictionary:
	return {}


static func from_dict(_data : Dictionary) -> MatchSettings:
	return MatchSettings.new()
