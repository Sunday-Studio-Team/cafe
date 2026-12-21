extends CanvasLayer

@export var control_root: Control
@export var move_prompt: Control
@export var sprint_prompt: Control
@export var accept_rect: TextureRect

enum State {START, MOVE, SPRINT, END}

var current_state : State = State.START
var tween: Tween = null

func _ready() -> void:
	move_prompt.visible = true
	sprint_prompt.visible = false
	
	accept_rect.modulate.a = 0
	control_root.modulate.a = 0
	
	fade_canvas(control_root, 1.0, 0.5)
	

	#print("SaveDataManager.save_data.is_finished_movement_tutorial = ", SaveDataManager.save_data.is_finished_movement_tutorial)


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(_delta: float) -> void:
	if Global.in_ui and Global.camera_mode != Global.CameraMode.PLAYER:
		visible = false
		return
	else:
		visible = true
	
	if tween.is_running():
		return
	
	match current_state:
		State.START:
			await fade_canvas(control_root, 1.0)
			current_state = State.MOVE
		State.MOVE:
			if Global.player.velocity.length() > 0.2:
				await fade_canvas(accept_rect, 1.0, 0.25)
				
				await fade_canvas(control_root, 0.0)
				accept_rect.modulate.a = 0
				sprint_prompt.visible = true
				
				await fade_canvas(control_root, 1.0)
				current_state = State.SPRINT
		State.SPRINT:
			if Global.player.velocity.length() > 0.2 and Input.is_action_pressed(&"sprint"):
				await fade_canvas(accept_rect, 1.0, 0.25)
				
				current_state = State.END
		State.END:
			await fade_canvas(control_root, 0.0)
			Events.finished_movement_tutorial.emit()
			
			queue_free()

func fade_canvas(canvas_node: CanvasItem, alpha: float = 0.0, time: float = 1.0) -> void:
	if tween:
		tween.kill()
	
	tween = create_tween()
	tween.tween_property(canvas_node, ^"modulate:a", alpha, time)
	await tween.finished
