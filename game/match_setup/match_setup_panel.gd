class_name MatchSetupPanel
extends VBoxContainer

## The host's match options, shown inside the multiplayer template's lobby menus. Add the controls to match_setup_panel.tscn and read them in settings().


func settings() -> MatchSettings:
	return MatchSettings.new()
