class_name SoundLevels
extends RefCounted
## How loud each sound is in the game, in decibels compared to how owen heard it when choosing. This is the
## place to turn one up or down.
##
## The longest name that fits counts, so [code]pa_parry_c[/code] wins over [code]pa[/code].

## Whoever loses more than this share of their speed to armor is heard wearing it.
const HEAVY_ARMOR: float = 0.12
const LEVELS: Dictionary[String, float] = {
	# Swings stay under what they hit.
	"sw": -7.0,
	"hit": 0.0,
	"ar": -2.0, "ar_crack": -5.0, "ar_break": -2.0,
	"bl": -1.0, "bl_shieldbreak": 1.0,
	# The deep clang is there for every parry, one of the others rings over it.
	"pa": -2.0, "pa_parry_a": -7.0, "pa_parry_b": -7.0, "pa_parry_c": 1.0,
	"pa_glance": -6.0, "pa_ground": -4.0, "pa_stun": -8.0, "pa_draw": -8.0,
	"go": -2.0, "go_splat": -9.0, "go_drip": -20.0, "go_limbland": -10.0, "go_death": -4.0,
	"go_fall": -7.0, "go_fallarmor": -7.0, "go_fallstone": -7.0,
	"vo": -5.0, "vo_deathm": -3.0,
	# Subtle, says owen.
	"mv": -12.0, "mv_snow": -15.0, "mv_stone": -14.0, "mv_armor": -18.0, "mv_dash": -9.0,
	"mv_land": -10.0, "mv_climb": -13.0, "mv_breath": -17.0,
	"fi_start": -7.0, "fi_combo": -9.0,
	"fin": 0.0,
	# "second ones lil loud", and the menu quiet.
	"wo_bellgate_a": -11.0, "wo_bellgate_b": -16.0, "wo_wyrm": -11.0, "wo_menu": -18.0,
	"wo_bell": -15.0, "wo_fire": -16.0, "wo_raven": -17.0, "wo_dragon": -14.0, "wo_ice": -18.0,
	"mo": -6.0, "mo_offer": -17.0, "mo_buff": -9.0, "mo_lock": -14.0, "mo_low": -8.0,
	"me": -9.0, "me_move": -13.0, "me_start": 0.0, "me_ready": -7.0, "me_pause": -7.0,
	"d": -3.0, "d_roar": 0.0, "d_die": 0.0, "d_fall": -1.0, "d_wings": -11.0, "d_draw": -7.0, "d_pant": -11.0,
	"d_dig": -5.0, "d_bones": -4.0,
}

static var _found: Dictionary[String, float] = {}


static func of(name: String) -> float:
	if not _found.has(name):
		var part: String = name
		while not LEVELS.has(part) and not part.is_empty():
			part = part.left(-1)
		_found[name] = LEVELS.get(part, 0.0)
	return _found[name]
