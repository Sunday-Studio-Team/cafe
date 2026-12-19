extends CanvasLayer

@export var control_root: Control
@export var move_prompt: Control
@export var sprint_prompt: Control

enum State {START, MOVE, SPRINT, END}

var current_state : State = State.START

func _ready() -> void:
	move_prompt.visible = true
	sprint_prompt.visible = false
	
	control_root.modulate.a = 0
	create_tween().tween_property(control_root, ^"modulate:a", 1.0, 0.5)
	print("SaveDataManager.save_data.is_finished_movement_tutorial = ", SaveDataManager.save_data.is_finished_movement_tutorial)


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(_delta: float) -> void:
	if Global.in_ui and Global.camera_mode != Global.CameraMode.PLAYER:
		visible = false
		return
	else:
		visible = true

	match current_state:
		State.START:
			await fade_control_root(1.0)
			current_state = State.MOVE
		State.MOVE:
			if Global.player.velocity.length() > 0.2:
				await fade_control_root(0.0)
				await get_tree().create_timer(0.5, false).timeout
				move_prompt.visible = false
				sprint_prompt.visible = true
				await fade_control_root(1.0)
				current_state = State.SPRINT
		State.SPRINT:
			if Input.is_action_pressed(&"sprint"):
				await fade_control_root(0.0)
				current_state = State.END
		State.END:
			Events.finished_movement_tutorial.emit()
			
			queue_free()

func fade_control_root(alpha: float = 0.0, time: float = 1.0) -> void:
	var t: Tween = create_tween()
	t.tween_property(control_root, ^"modulate:a", alpha, time)
	await t.finished
