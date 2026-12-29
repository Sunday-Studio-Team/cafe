class_name Teleporter
extends Area3D

@export var destination: Marker3D
@export var use_sound: AudioStreamPlayer
@export var teleporter_vfx: TeleporterVFX

@export var teleporter_animator: AnimationPlayer
@export var open_animation: StringName = &"Opens"
@export var close_animation: StringName = &"Close"
@export var closedidle_animation: StringName = &"ClosedIdle"

func _ready() -> void:
	body_entered.connect(_on_body_entered)

	# connecting proximity area callbacks for triggering open/close and vfx anims
	var proximity := $ProximityArea as Area3D
	if not proximity.body_entered.is_connected(_on_proximity_area_body_entered):
		proximity.body_entered.connect(_on_proximity_area_body_entered)
	if not proximity.body_exited.is_connected(_on_proximity_area_body_exited):
		proximity.body_exited.connect(_on_proximity_area_body_exited)
	
	teleporter_animator.animation_finished.connect(_on_teleporter_animation_finished)
	teleporter_animator.play(closedidle_animation)
	
	_enable_or_disable_based_on_if_we_have_the_item()
	Events.items_updated.connect(_enable_or_disable_based_on_if_we_have_the_item)


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		use_sound.play()
		body.global_position = destination.global_position
		body.velocity = Vector3.ZERO
		body.reset_physics_interpolation()


func _enable_or_disable_based_on_if_we_have_the_item() -> void:
	var we_have_the_item := false

	if Global.owned_items.any(
			func(item: Item) -> bool:
			return item.item_id == "teleporter"
	):
		we_have_the_item = true

	if we_have_the_item:
		visible = true
		monitoring = true
	else:
		visible = false
		monitoring = false

func _on_proximity_area_body_entered(body: Node3D) -> void:
	if not body is Player:
		return

	teleporter_animator.play(open_animation)

func _on_proximity_area_body_exited(body: Node3D) -> void:
	if not body is Player:
		return

	teleporter_vfx.stop_effect()
	teleporter_animator.play(close_animation)

func _on_teleporter_animation_finished(animation_name: StringName) -> void:
	if animation_name == open_animation:
		teleporter_vfx.play_effect("teleporter_comic_vfx")
