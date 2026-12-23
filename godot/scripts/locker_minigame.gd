extends Node3D

@export var ani_player: AnimationPlayer
@export var presses_to_open_door: int

var presses: int 
var is_in_minigame: bool = false


func finish_minigame() -> void:
	ani_player.play("door_open")
	is_in_minigame = false


func _process(_delta) -> void:
	if is_in_minigame:
		if Input.is_action_just_pressed("open_door"):
			presses += 1
		if presses_to_open_door == presses:
			finish_minigame()
