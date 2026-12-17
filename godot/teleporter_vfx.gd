class_name TeleporterVFX
extends Node3D

@onready var anim: AnimatedSprite3D = $AnimatedSprite3D


func _ready() -> void:
	anim.hide()
	anim.animation_finished.connect(_on_burst_finished)


func play_effect() -> void:
	anim.stop()
	anim.animation = &"teleporter_comic_vfx"
	anim.set_frame_and_progress(0, 0.0)
	anim.show()
	anim.play()


func stop_effect() -> void:
	anim.stop()
	anim.hide()
	anim.set_frame_and_progress(0, 0.0)


func _on_burst_finished() -> void:
	anim.hide()
