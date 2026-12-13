class_name Player
extends CharacterBody3D

# (for footstep stuff)
const STRIDE_LENGTH := 1.25

# throwing garbage velocity
const GARBAGE_FORWARD_VELOCITY := 20.0
const GARBAGE_UPWARD_VELOCITY := 2.0 # keep it small; ~2ish

## this is where we'll spawn if we have the 'spawn_in_main_room_instead_of_office' feature tag
@export var main_room_spawn_point: Marker3D
@export var camera: CameraController
@export var aiming_ray: RayCast3D
@export var movement_enabled: bool = true
## the parent of both the bag meshes
@export var ingredients_bag: Node3D
@export var default_ingredients_bag_model: Node3D
@export var large_ingredients_bag_model: Node3D
@export var throw_trash_sound: AudioStreamPlayer
@export var bag_pickup_sound: AudioStreamPlayer3D
@export var footstep_sound: AudioStreamPlayer
# to spawn when we drop the bag
@export var ingredients_bag_scene: PackedScene
@export var customer_trash_scenes: Dictionary[String, PackedScene]
@export var footstep_sfx_lockout_timer: Timer
@export var free_cam_visualizer: Node3D
@export var roller_skates_dust_particles: GPUParticles3D
@export var keychain_animation_player: AnimationPlayer
@export var tippy_tablet_3d: TippyTablet3D
@export var tippy_tablet_normal_position_rotation: Node3D
@export var tippy_tablet_up_front_position_rotation: Node3D
@export var trash_models: Dictionary[String, Node3D]

var player_status_effects: PlayerStatusEffects

var _walk_move_speed: float
var _sprint_move_speed: float
var _current_move_speed: float
var _is_sprinting: bool = false
var mouse_sens := 0.1
var customer_trash: Node3D

## vars for footstep sounds
var pos_last_physics_frame: Vector3
var dist_travelled_since_last_step: float

var holding_interactable: bool = false
var has_xl_bag_item: bool = false

var fake_vel_follow_speed: float = 1.25
var fake_velocity: Vector3
var fov_tween: Tween

# we add on top of the ray distance to avoid weird stuff with big interactables
# (whose 'position's may be further away from us than their interactable hitbox)
# NOTE: if we start getting weird flickering while holding interactables, we
# might have to increase this a bit more
@onready var max_interact_dist: float = abs(aiming_ray.target_position.length()) + 1.25
@onready var spawn_position := global_position


func _ready() -> void:
	Global.player = self
	player_status_effects = PlayerStatusEffects.new(self)
	Events.items_updated.connect(_on_items_updated)
	Events.play_viewmodel_animation.connect(_on_play_viewmodel_animation)
	Events.viewmodel_animation_finished.connect(_viewmodel_animation_finished)
	_on_items_updated()

	free_cam_visualizer.visible = false

	# the aiming ray is a child of the camera (not a direct child of the player)
	# so just enabling exclude_parent doesnt work
	aiming_ray.add_exception(self)

	ingredients_bag.visibility_changed.connect(
			func():
				if ingredients_bag.visible:
					# so we can tween the scale up when it shows
					ingredients_bag.scale = Vector3.ZERO
	)
	Events.bag_pickup_animation_grabbed.connect(
			func():
				bag_pickup_sound.play()

				await Events.viewmodel_animation_finished
				
				items_visible(true)

				var t := create_tween().set_parallel()
				t.tween_property(ingredients_bag, "scale", Vector3.ONE, 0.25)
	)
	for trash in trash_models.values():
		customer_trash = trash

		customer_trash.visibility_changed.connect(
			func():
				if customer_trash.visible:
					customer_trash.scale = Vector3.ZERO
		)
		Events.trash_pickup_animation_grabbed.connect(
			func():
				bag_pickup_sound.play()
				await Events.viewmodel_animation_finished
				
				items_visible(true)
				
				var t := create_tween().set_parallel()
				t.tween_property(customer_trash, "scale", Vector3.ONE, 0.25)
	)
	Events.trash_throw_animation_released.connect(
		func():
			drop_trash()
			# scuffed 'animation' of trash appearing when we grab it
			await Events.viewmodel_animation_finished
			
			var t := create_tween().set_parallel()
			t.tween_property(customer_trash, "scale", Vector3.ONE, 0.25)
	)
	customer_trash.visible = false

	if OS.has_feature("spawn_in_main_room_instead_of_office"):
		if (
				main_room_spawn_point == null # in case we ever load the player in a scene other than main or something
				or Global.playing_tutorial # idk how the tutorial cutscene works so it could potentially causes issues with that
		):
			return

		global_transform = main_room_spawn_point.global_transform
		reset_physics_interpolation()

func _physics_process(delta: float) -> void:
	player_status_effects.process_status_effects(delta)

	handle_hovered_interactable()
	handle_sprint(delta)
	handle_movement(delta)

	# TODO: move this
	var has_roller_skates: bool = false
	for item in Global.owned_items:
		if item.item_id == "roller_skates":
			has_roller_skates = true
			break
	fake_velocity = fake_velocity.move_toward(velocity, fake_vel_follow_speed)
	if has_roller_skates:
		roller_skates_dust_particles.emitting = velocity.length() > 2.5
		camera.camera_effects.fov = lerp(90, 150, clampf((fake_velocity.length()) / _current_move_speed, 0, 1))
	else:
		roller_skates_dust_particles.emitting = false
		camera.camera_effects.fov = lerp(90, 100, clampf((fake_velocity.length() - _walk_move_speed) / _walk_move_speed, 0, 2))

	handle_gravity(delta)
	handle_footstep_sounds()
	handle_keychain_swing_animation()
	handle_floating_cursor()
	move_and_slide()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"drop") and not Global.in_ui:
		if Global.holding_trash:
			Global.holding_trash = false
			Events.play_viewmodel_animation.emit("throw_trash")
		
		if Global.holding_ingredients:
			Global.holding_ingredients = false
			
			var bag_to_drop: RigidBody3D = ingredients_bag_scene.instantiate()
			Global.main_scene.add_child(bag_to_drop)
			bag_to_drop.global_position = camera.global_position + transform.basis * Vector3.FORWARD / 2
			bag_to_drop.apply_impulse(transform.basis * Vector3.FORWARD * 2)
		
		items_visible(false)

func override_position_rotation(override_position: Vector3, override_rotation: Vector3) -> void:
	global_position = override_position
	global_rotation.y = override_rotation.y
	camera.global_rotation.x = override_rotation.x
	camera.sync_rotation_from_player()
	reset_physics_interpolation()


func is_sprinting() -> bool:
	return _is_sprinting


# this is what decides whether to show the mouse
# (for hovering the tablet ui for more info etc) when holding alt
func handle_floating_cursor() -> void:
	if Input.is_action_pressed("show_cursor"):
		Global.showing_floating_cursor = true
	else:
		Global.showing_floating_cursor = false


func handle_movement(delta: float) -> void:
	if (
			not movement_enabled
			or holding_interactable
			or Global.in_ui
			or Global.camera_mode not in [Global.CameraMode.PLAYER, Global.CameraMode.LOCKED_TO_POINT]
	):
		velocity = Vector3.ZERO
		return

	var accel: float = Stats.current.player_accel
	var decel: float = Stats.current.player_decel

	# get the input direction (literally a Vector2 of the WASD/stick direction in x and y)
	var input_dir_2d := Input.get_vector("move_left", "move_right", "move_forward", "move_back")

	# create a Vector3 of the the input_dir in 3D space
	var input_dir_3d := Vector3(input_dir_2d.x, 0, input_dir_2d.y)

	# multiply our input direction by our transform to get our rotated move direction in 3D space
	var move_dir_3d := transform.basis * input_dir_3d

	# get current velocity without Y so we dont do anything that messes with any gravity
	var horizontal_velocity: Vector3 = Vector3(velocity.x, 0, velocity.z)

	if move_dir_3d.length() > 0.2:
		horizontal_velocity = horizontal_velocity.move_toward(
				move_dir_3d * _current_move_speed,
				accel * delta,
		)
	else:
		horizontal_velocity = horizontal_velocity.move_toward(Vector3.ZERO, decel * delta)

	# apply our horizontal velocity (but leave Y alone, the gravity func will handle that)
	velocity = Vector3(horizontal_velocity.x, velocity.y, horizontal_velocity.z)


func handle_gravity(delta: float) -> void:
	velocity.y += get_gravity().y * delta


func handle_hovered_interactable() -> void:
	holding_interactable = false
	var hovered_interactable: Interactable = Global.hovered_interactable

	# if we're somehow hovering an interactable which has been disabled,
	# deleted or moved far away, fix that
	if hovered_interactable != null:
		if (
				not hovered_interactable.visible
				or not hovered_interactable.is_inside_tree()
				or hovered_interactable.global_position.distance_to(camera.global_position) > max_interact_dist
		):
			Global.hovered_interactable = null

	var collider: Object = aiming_ray.get_collider()
	if collider is Interactable and collider.visible:
		Global.hovered_interactable = collider
	else:
		Global.hovered_interactable = null

	if Global.in_ui:
		Global.hovered_interactable = null


func handle_sprint(_delta: float) -> void:
	var has_roller_skates: bool = false
	for item in Global.owned_items:
		if item.item_id == "roller_skates":
			has_roller_skates = true
			break

	if Input.is_action_pressed("sprint") and !has_roller_skates:
		_is_sprinting = true
		_current_move_speed = _sprint_move_speed
	else:
		_is_sprinting = false
		_current_move_speed = _walk_move_speed


func handle_footstep_sounds() -> void:
	# idk why but the footstep sounds spam if when we fast forward in cutscenes
	# etc without this
	if Engine.time_scale != 1:
		return

	if get_last_motion() == Vector3.ZERO:
		dist_travelled_since_last_step = 0
		# here we play a sound just as we start walking
		if velocity.length() > 0.2 and footstep_sfx_lockout_timer.is_stopped():
			footstep_sound.play()
			footstep_sfx_lockout_timer.start()
	else:
		dist_travelled_since_last_step += global_position.distance_to(pos_last_physics_frame)

	# and here we play one if we've gone a set distance since we started walking
	if dist_travelled_since_last_step >= STRIDE_LENGTH:
		if footstep_sfx_lockout_timer.is_stopped():
			footstep_sound.play()
			footstep_sfx_lockout_timer.start()
		dist_travelled_since_last_step = 0

	pos_last_physics_frame = global_position

#func update_items_visibility() -> void:
#	#print("Global.in_ui : ", Global.in_ui)
#	#print("Global.holding_ingredients : ", Global.holding_ingredients)
#	#print("has_xl_bag_item : ", has_xl_bag_item)
#	
#	if not Global.in_ui:
#		customer_trash.visible = Global.holding_trash
#		
#		ingredients_bag.visible = Global.holding_ingredients
#		default_ingredients_bag_model.visible = not has_xl_bag_item
#		large_ingredients_bag_model.visible = has_xl_bag_item
#	else:
#		turn_off_items()

func _on_play_viewmodel_animation(_animation_name: String) -> void:
	items_visible(false)

func _viewmodel_animation_finished() -> void:
	items_visible(true)

func items_visible(is_true: bool = true) -> void:
	if is_true:
		customer_trash.visible = Global.holding_trash
		
		ingredients_bag.visible = Global.holding_ingredients
		default_ingredients_bag_model.visible = not has_xl_bag_item
		large_ingredients_bag_model.visible = has_xl_bag_item
	else:
		#print("items should be turned off")
		customer_trash.visible = false
			
		default_ingredients_bag_model.visible = false
		large_ingredients_bag_model.visible = false

func tilt_camera() -> void:
	const TILT_AMOUNT := 0.25

	var local_velocity: Vector3 = basis.transposed() * velocity
	camera.rotation_degrees.z = - local_velocity.x * TILT_AMOUNT


func drop_trash() -> void:
	throw_trash_sound.play()
	var trash_to_drop: RigidBody3D = customer_trash_scenes[Global.trash_in_hand].instantiate()
	Global.main_scene.add_child(trash_to_drop)
	trash_to_drop.global_position = camera.global_position + transform.basis * Vector3.FORWARD / 2
	trash_to_drop.apply_impulse(transform.basis * Vector3.FORWARD * GARBAGE_FORWARD_VELOCITY)
	trash_to_drop.apply_impulse(transform.basis * Vector3.UP * GARBAGE_UPWARD_VELOCITY)
	Global.holding_trash = false
	Global.trash_in_hand = ""

	if Global.holding_trash and not Global.in_ui and trash_models.has(Global.trash_in_hand):
		if customer_trash != trash_models[Global.trash_in_hand]:
			customer_trash.visible = false
			customer_trash = trash_models[Global.trash_in_hand]
			return
		customer_trash.visible = true
	else:
		customer_trash.visible = false


func _on_items_updated() -> void:
	player_status_effects.recalculate_status_effects()

	has_xl_bag_item = false
	for item: Item in Global.owned_items:
		if item.item_id == "nice_spoon":
			has_xl_bag_item = true
			break


func flash_red():
	camera.camera_effects.flash_screen_red()


func handle_keychain_swing_animation() -> void:
	if keychain_animation_player != null:
		if get_last_motion().length() > 0:
			keychain_animation_player.play("KittyChainSwing")
		else:
			keychain_animation_player.play("IdleSway")
