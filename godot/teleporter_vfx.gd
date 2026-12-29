class_name TeleporterVFX
extends Node3D

@onready var anim: AnimatedSprite3D = $AnimatedSprite3D

@export var _teleporter_vfx_animation_sprite_frames_uid: StringName
var _sprite_frames_token: ResourceBackgroundLoaderToken


func _ready() -> void:
	Events.items_updated.connect(_on_items_updated)

	anim.hide()
	anim.animation_finished.connect(_on_burst_finished)

func _exit_tree() -> void:
	_uncache_resources()

func play_effect(animation_name: String) -> void:
	stop_effect()
	if _sprite_frames_token == null:
		return
	anim.sprite_frames = Global.resource_background_loader.get_resource(_sprite_frames_token)
	anim.show()
	anim.play(animation_name)

func stop_effect() -> void:
	anim.stop()
	anim.hide()
	anim.set_frame_and_progress(0, 0.0)
	if anim.sprite_frames != null:
		anim.sprite_frames = null


func _on_burst_finished() -> void:
	anim.hide()


func _on_items_updated() -> void:
	_uncache_resources()

	# Cache the sprite frames if the teleporter's equipped.
	for owned_item in Global.owned_items:
		if owned_item.item_id == "teleporter":
			_sprite_frames_token = Global.resource_background_loader.cache_resource(_teleporter_vfx_animation_sprite_frames_uid)
			break


func _uncache_resources() -> void:
	Global.resource_background_loader.uncache_resource(_sprite_frames_token)
	_sprite_frames_token = null

	if anim.sprite_frames != null:
		anim.sprite_frames = null
