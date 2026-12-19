class_name OpenClosedSign
extends Node3D

@export var interactable: Interactable
@export var animation_player: AnimationPlayer
@export var shift_start_triggered_sound: AudioStreamPlayer3D
@export var notice_particles: GPUParticles3D

func _ready() -> void:
	interactable.interacted.connect(_on_sign_flipped)
	Events.finished_movement_tutorial.connect(_finished_movement_tutorial)
	
	interactable.visible = SaveDataManager.save_data.is_finished_movement_tutorial
	notice_particles.emitting = interactable.visible
	

func set_enabled(enabled: bool) -> void:
	interactable.visible = enabled


func _on_sign_flipped() -> void:
	if not interactable.visible: 
		return
	
	Events.flipped_open_sign.emit()

	interactable.visible = false
	notice_particles.emitting = interactable.visible
	animation_player.play(&"open")
	shift_start_triggered_sound.play()
	await animation_player.animation_finished
	Events.shift_start_requested.emit()

func _finished_movement_tutorial() -> void:
	SaveDataManager.save_data.is_finished_movement_tutorial = true
	#print("SaveDataManager.save_data.is_finished_movement_tutorial = ", SaveDataManager.save_data.is_finished_movement_tutorial)
	
	interactable.visible = true
	notice_particles.emitting = interactable.visible
