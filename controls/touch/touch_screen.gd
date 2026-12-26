class_name TouchScreen
extends RefCounted
## Says whether fingers are what this device is made for, as on a phone or a tablet.
##
## A laptop whose screen can also be touched does not count, because its mouse comes first.

## How high a small button is at least where fingers have to hit it.
const SMALL_BUTTON: float = 40.0

static var _is_main: bool = _find_out()
static var _is_apple: bool = _ask_browser("'standalone' in navigator")


static func is_main() -> bool:
	return _is_main


## Says whether it is an iPhone or iPad with the game in a browser. A finger that moves down ends
## fullscreen there.
static func is_apple() -> bool:
	return _is_main and _is_apple


## Says whether only an icon on the Home Screen gets rid of the bar of the browser. Browsers on
## iPhones have no fullscreen.
static func needs_home_screen() -> bool:
	return is_apple() and _ask_browser(
		"!document.fullscreenEnabled && !document.webkitFullscreenEnabled"
		+ " && !navigator.standalone && !matchMedia('(display-mode: standalone)').matches"
	)


## Says whether the browser can show the game without anything around it.
static func has_fullscreen() -> bool:
	return not OS.has_feature("web") or _ask_browser(
		"document.fullscreenEnabled || document.webkitFullscreenEnabled"
	)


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
		return _ask_browser("matchMedia('(pointer: coarse)').matches")
	return OS.has_feature("mobile")


static func _ask_browser(question: String) -> bool:
	# A yes from the browser comes as 1 here.
	return OS.has_feature("web") and JavaScriptBridge.eval("Number(!!(%s))" % question, true) == 1
