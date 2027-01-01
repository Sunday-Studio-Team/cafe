class_name OpenClosedSign
extends Node3D

@export var interactable: Interactable
@export var animation_player: AnimationPlayer
@export var shift_start_triggered_sound: AudioStreamPlayer3D
@export var notice_particles: GPUParticles3D

func _enter_tree() -> void:
	interactable.interacted.connect(_on_sign_interacted)

	Events.flipped_open_sign.connect(_on_flipped_open_sign)
	
	Events.finished_movement_tutorial.connect(_finished_movement_tutorial)
	
	#print(name, " SaveDataManager.save_data.is_finished_movement_tutorial = ", SaveDataManager.save_data.is_finished_movement_tutorial)
	if Global.day == 1 and Global.playing_tutorial:
		notice_particles.emitting = Global.tutorial_day_1_movement_tutorial_done
	else:
		notice_particles.emitting = true

func set_enabled(enabled: bool) -> void:
	interactable.visible = enabled
	
	#print(name, " SaveDataManager.save_data.is_finished_movement_tutorial = ", SaveDataManager.save_data.is_finished_movement_tutorial)
	if Global.day == 1 and Global.playing_tutorial:
		notice_particles.emitting = Global.tutorial_day_1_movement_tutorial_done
	else:
		notice_particles.emitting = true

func _on_sign_interacted() -> void:
	if not notice_particles.emitting: 
		return
	
	Events.flipped_open_sign.emit()

func _on_flipped_open_sign() -> void:
	interactable.visible = false
	notice_particles.emitting = interactable.visible
	animation_player.play(&"open")
	shift_start_triggered_sound.play()
	await animation_player.animation_finished
	Events.shift_start_requested.emit()

func _finished_movement_tutorial() -> void:
	Global.tutorial_day_1_movement_tutorial_done = true
	#print("SaveDataManager.save_data.is_finished_movement_tutorial = ", SaveDataManager.save_data.is_finished_movement_tutorial)
	
	interactable.visible = true
	notice_particles.emitting = interactable.visible
