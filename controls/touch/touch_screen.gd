class_name TouchScreen
extends RefCounted
## Says whether fingers are what this device is made for, as on a phone or a tablet.
##
## A laptop whose screen can also be touched does not count, because its mouse comes first.

## How high a small button is at least where fingers have to hit it.
const SMALL_BUTTON: float = 40.0

static var _is_main: bool = _find_out()


static func is_main() -> bool:
	return _is_main


## Returns how many units of the interface a point is, which is about as big on every phone and tablet.
static func get_point(viewport: Viewport) -> float:
	var shown: float = viewport.get_visible_rect().size.y
	var high: float = float(DisplayServer.window_get_size().y)
	return shown / maxf(high / maxf(DisplayServer.screen_get_scale(), 0.1), 1.0)


## Makes [param button] high enough for a finger, on a phone or a tablet.
static func make_room(button: Button) -> void:
	if _is_main:
		button.custom_minimum_size.y = SMALL_BUTTON


static func _find_out() -> bool:
	if OS.has_feature("web"):
		# A yes from the browser comes as 1 here.
		return JavaScriptBridge.eval("Number(matchMedia('(pointer: coarse)').matches)", true) == 1
	return OS.has_feature("mobile")
