class_name SuddenDeathSounds
extends Node
## Nightfall of [SuddenDeath], and the ground that breaks where a skeleton climbs out of it.

var _sudden_death: SuddenDeath


func _init(of: SuddenDeath) -> void:
	_sudden_death = of


func _ready() -> void:
	_sudden_death.began.connect(_on_began)
	_sudden_death._crowd.rose.connect(_on_rose)


func _on_began() -> void:
	if Sounds.main != null:
		Sounds.main.tell(&"d_night")


func _on_rose(place: Vector2) -> void:
	if Sounds.main != null:
		Sounds.main.play(&"d_dig", place)
