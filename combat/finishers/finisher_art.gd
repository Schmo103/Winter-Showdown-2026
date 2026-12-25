class_name FinisherArt
extends RefCounted
## The pictures that finishers are made of: things drawn in the fighters' ink
## ([code]pieces/[/code], baked by [code]combat/tools/bake_props.gd[/code]) and painted magic
## (made by [code]combat/tools/paint_finishers.py[/code]).

const PICTURES: String = "res://combat/finishers/pictures/%s.png"
const RING: String = "res://combat/effects/ring.png"
## Picture pixels per unit of the baked things. They are drawn at their real size.
const DETAIL: float = 3.0
## What part of each thing is in its picture, seen from the point it is placed by, and how
## many drawings it has. One with several is made of the pieces name_1, name_2 and so on.
const THINGS: Dictionary[String, Rect2] = {
	"bell": Rect2(-64, -146, 128, 156),
	"king_hammer": Rect2(-64, -156, 128, 162),
	"rock": Rect2(-32, -29, 64, 58),
	"chip": Rect2(-10, -9, 20, 18),
	"stone": Rect2(-42, -90, 84, 100),
	"blade": Rect2(-22, -110, 44, 118),
	"skewer": Rect2(-22, -146, 44, 154),
	"skewer_clean": Rect2(-22, -146, 44, 154),
	"pistol": Rect2(-14, -12, 36, 27),
	"ice_back": Rect2(-54, -124, 108, 134),
	"ice_front": Rect2(-40, -54, 80, 66),
	"ice_spike": Rect2(-20, -38, 40, 46),
	"shard": Rect2(-10, -12, 20, 22),
	"wolf_body": Rect2(-52, -100, 118, 80),
	"wolf_tail": Rect2(-66, -18, 72, 36),
	"wolf_head": Rect2(-20, -32, 58, 54),
	"wolf_jaw": Rect2(-3, -6, 38, 26),
	"wolf_fore": Rect2(-18, -14, 34, 62),
	"wolf_hind": Rect2(-22, -14, 38, 66),
	"twinblade": Rect2(-16, -64, 32, 128),
	"spear": Rect2(-12, -72, 24, 144),
	"flail_ball": Rect2(-12, -5, 24, 24),
	"fist": Rect2(-9, -4, 18, 27),
	"link": Rect2(-6, -4, 12, 8),
}
const DRAWINGS: Dictionary[String, int] = {
	"chip": 3, "stone": 5, "blade": 3, "skewer": 3, "skewer_clean": 3, "ice_spike": 2, "shard": 3, "link": 2,
}
## How many frames each painted picture has. They are square, side by side.
const PAINTED: Dictionary[String, int] = {
	"smoke": 5, "dust": 5, "soul_puff": 5, "storm_puff": 5, "fire_puff": 5, "frost_puff": 5, "flame": 6,
	"soul_flame": 6, "orb": 3, "muzzle": 3, "burst": 3, "bolt": 5, "stroke": 4, "ring": 4,
}
## Flames grow up from the point they are placed by, and a shot starts there.
const STANDING: Array[String] = ["flame", "soul_flame"]
const POINTING: Array[String] = ["muzzle"]

static var _pictures: Dictionary[String, Texture2D] = {}


## Returns the picture of [param thing], with all its frames in a row.
static func find(thing: String) -> Texture2D:
	if not _pictures.has(thing):
		_pictures[thing] = load(RING if thing == "ring" else PICTURES % thing)
	return _pictures[thing]


static func count_frames(thing: String) -> int:
	return PAINTED.get(thing, DRAWINGS.get(thing, 1))


## Returns what a frame of [param thing] covers around the point it is placed by. Something baked has its own
## size, and [param size] makes it bigger or smaller. Something painted is [param size] wide.
static func area_of(thing: String, size: float) -> Rect2:
	if THINGS.has(thing):
		var area: Rect2 = THINGS[thing]
		return Rect2(area.position * size, area.size * size)
	var place: Vector2 = Vector2(-0.5, -0.5)
	if thing in STANDING:
		place = Vector2(-0.5, -0.9)
	elif thing in POINTING:
		place = Vector2(0.0, -0.5)
	return Rect2(place * size, Vector2.ONE * size)
