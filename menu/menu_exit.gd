class_name MenuExit
extends Node
## Goes back to the main menu with Escape or Start. For scenes without a pause menu.


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ControlLayout.PAUSE) and not event.is_echo():
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file(VersusSetup.MENU)
