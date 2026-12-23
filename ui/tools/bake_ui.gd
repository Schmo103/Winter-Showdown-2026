extends "res://map/tools/bake.gd"
## Turns the drawings in [code]ui/pieces[/code] into the pictures the interface shows.
##
## Run it like the tool it extends:
## [codeblock]godot -s res://ui/tools/bake_ui.gd -- title plank[/codeblock]

const UI_AREAS: Dictionary[String, Rect2] = {
	"title": Rect2(-6, -6, 640, 284),
	"menu_plank_1": Rect2(-4, -2, 408, 68),
	"menu_plank_2": Rect2(-4, -2, 408, 68),
	"menu_plank_3": Rect2(-4, -2, 408, 68),
	"rib": Rect2(-10, -6, 190, 660),
	"chain": Rect2(0, 5, 18, 224),
	"plank": Rect2(0, 0, 220, 40),
	"slab": Rect2(0, 0, 360, 280),
	"tile": Rect2(0, 0, 100, 104),
	"snow_cap": Rect2(0, 0, 400, 36),
	"hilt": Rect2(-4, 0, 64, 44),
	"ribbon": Rect2(0, 0, 32, 40),
	"blade_hot": Rect2(-2, 0, 242, 32),
	"blade_cold": Rect2(-2, 0, 242, 32),
	"links": Rect2(-4, 0, 242, 18),
	"bell": Rect2(0, 0, 24, 28),
	"jaw": Rect2(-4, -6, 348, 72),
	"tooth": Rect2(0, 0, 21, 31),
	"streamer": Rect2(-2, 0, 624, 100),
	"cloth": Rect2(0, 0, 240, 380),
	"pole": Rect2(0, 0, 280, 32),
	"ledge": Rect2(-4, 0, 288, 64),
	"rune": Rect2(0, 0, 264, 108),
	"knob": Rect2(0, 0, 24, 28),
	"rod": Rect2(0, 0, 200, 14),
}


func _initialize() -> void:
	pieces = "res://ui/pieces/%s.tres"
	textures = "res://ui/pictures/%s.png"
	areas = UI_AREAS
	haze = {}
	super()
