extends TextureRect


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


## Called every frame. 'delta' is the elapsed time since the previous frame.
#func _process(delta: float) -> void:
#	if Input.is_key_pressed(KEY_ESCAPE):
#		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
#	pass


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		print(self.name + "clicked")
