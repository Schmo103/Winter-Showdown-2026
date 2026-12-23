extends "res://map/tools/bake.gd"
## Turns the drawings in [code]map/wyrms_rest/pieces[/code] into the pictures that map shows.
##
## Run it like the tool it extends:
## [codeblock]godot -s res://map/tools/bake_wyrms_rest.gd -- skull ribs[/codeblock]

const WYRM_AREAS: Dictionary[String, Rect2] = {
	"snow_west": Rect2(-1216, -58, 540, 110),
	"snow_hill": Rect2(-712, -108, 712, 180),
	"snow_hollow": Rect2(-34, -32, 494, 150),
	"snow_east": Rect2(522, -96, 692, 194),
	"snow_west_cave": Rect2(-1356, -176, 176, 146),
	"snow_east_cave": Rect2(1180, -246, 176, 146),
	"ribs": Rect2(-70, -352, 560, 442),
	"walk_low": Rect2(-90, -260, 200, 166),
	"walk_mid": Rect2(206, -240, 188, 174),
	"walk_high": Rect2(60, -272, 206, 126),
	"bone_bridge": Rect2(408, -112, 184, 120),
	"hunter_stand": Rect2(-664, -296, 188, 216),
	"ladder": Rect2(-18, -182, 36, 190),
	"monolith": Rect2(-362, -204, 100, 176),
	"skull": Rect2(-216, -214, 432, 246),
	"cave": Rect2(-112, -162, 224, 176),
	"neck": Rect2(-152, -110, 300, 176),
	"litter": Rect2(-70, -112, 140, 122),
	"stakes": Rect2(-84, -86, 176, 98),
	"cairn": Rect2(-66, -84, 128, 96),
}
const WYRM_HAZE: Dictionary[String, Vector2] = {
	"ribs": Vector2(0.24, 0.12),
	"skull": Vector2(0.24, 0.16),
	"neck": Vector2(0.24, 0.18),
	"hunter_stand": Vector2(0.05, 0.05),
	"monolith": Vector2(0.06, 0.06),
	"cave": Vector2(0.14, 0.1),
	"litter": Vector2(0.12, 0.12),
	"stakes": Vector2(0.12, 0.12),
	"cairn": Vector2(0.14, 0.14),
}


func _initialize() -> void:
	pieces = "res://map/wyrms_rest/pieces/%s.tres"
	textures = "res://map/wyrms_rest/textures/%s.png"
	areas = WYRM_AREAS
	haze = WYRM_HAZE
	super()
