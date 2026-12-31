extends Node2D

@export var comic_panel_array: Array[Texture2D] = []
@export var comic_panel_2d_sprite_renderer: Sprite2D
@export var next_panel_button: TextureButton
@export var anim_player: AnimationPlayer
@export var camera: Camera2D

var current_panel_index: int = 0
var shake_strength: float = 0.0
var DECAY_RATE: float = 5.0


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	Global.in_ending_comic = true
	next_panel_button.pressed.connect(
		func():
		if anim_player.assigned_animation == "Page 1 Panel 1":
			anim_player.play()
			await anim_player.animation_finished
			anim_player.play("Page 3")
		elif anim_player.assigned_animation == "Page 3":
			anim_player.play()
			await anim_player.animation_finished
			anim_player.play("Page 4")
		elif anim_player.assigned_animation == "Page 4":
			anim_player.play()
			await anim_player.animation_finished
			anim_player.play("Page 5")
		elif anim_player.assigned_animation == "Page 5":
			anim_player.play()
			await  anim_player.animation_finished
			anim_player.play("Page 6")
		elif anim_player.assigned_animation == "Page 6":
			anim_player.play()
			await anim_player.animation_finished
			anim_player.play("Page 7")
		elif anim_player.assigned_animation == "Page 7":
			anim_player.play()
			await anim_player.animation_finished
			anim_player.play("Page 8")
		elif anim_player.assigned_animation == "Page 8":
			anim_player.play()
			await anim_player.animation_finished
			anim_player.play("Page 9")
		elif anim_player.assigned_animation == "Page 9":
			anim_player.play()
			await anim_player.animation_finished
			anim_player.play("Page 10")
		elif anim_player.assigned_animation == "Page 10":
			Events.scene_switch_requested.emit(SceneSwitcher.GameScene.MAIN_MENU, true)
	)

	next_panel_button.mouse_entered.connect(
		func():
			var t := create_tween().set_parallel()
			t.tween_property(next_panel_button, "offset_transform_scale", Vector2.ONE * 1.1, 0.1)
			t.tween_property(next_panel_button, "offset_transform_rotation", deg_to_rad(-1), 0.1),
	)
	next_panel_button.mouse_exited.connect(
		func():
			var t := create_tween().set_parallel()
			t.tween_property(next_panel_button, "offset_transform_scale", Vector2.ONE, 0.1)
			t.tween_property(next_panel_button, "offset_transform_rotation", deg_to_rad(1), 0.1),
	)
	#_update_comic_panel_image()
	
func _process(delta) -> void:
	shake_strength = lerp(shake_strength, 0.0, DECAY_RATE * delta)
	camera.offset = get_random_offset()
	
func apply_shake() -> void:
	shake_strength = 10
	
func pause() -> void:
	anim_player.pause()

func get_random_offset() -> Vector2:
	return Vector2(
		randf_range(-shake_strength, shake_strength),
		randf_range(-shake_strength, shake_strength)
	)

func _exit_tree() -> void:
	Global.in_ending_comic = false


#func _on_button_pressed() -> void:
	#current_panel_index = current_panel_index + 1
	#_update_comic_panel_image()
#
#
#func _update_comic_panel_image() -> void:
	#var loaded_comic_panel: Texture2D = comic_panel_array[current_panel_index]
	#comic_panel_2d_sprite_renderer.texture = loaded_comic_panel
