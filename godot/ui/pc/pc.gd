class_name PC_UI
extends Control

@export var email_button: Button
@export var shop_button: Button
@export var email_app: PCApp
@export var exit_button: Button
@export var screen_content_container: Control
## regular game hud
@export var ui: CanvasLayer
@export var unread_label: Label
@export var click_sound: AudioStreamPlayer
@export var interact_sound: AudioStreamPlayer

var new_shop_items := true


func _ready() -> void:
	Global.pc_ui = self

	email_button.pressed.connect(_on_email_button_pressed)
	shop_button.pressed.connect(_on_shop_button_pressed)
	exit_button.pressed.connect(exit)
	visibility_changed.connect(_on_visibility_changed)

	# Wait until everything else is ready, as main needs to set per day stuff.
	await get_tree().process_frame

	set_unread_count()

	# connecting all click sounds to any buttons that show up in the pc
	for button: Button in find_children("*", "Button"):
		button.pressed.connect(
				func():
					if not button == exit_button:
						click_sound.play()
		)

	email_app.email_viewer.email_shown.connect(
			func(email_viewer):
				if email_viewer.active_custom_email_view != null:
					for button: TextureButton in email_viewer.active_custom_email_view.find_children("*",
							"TextureButton"):
						button.pressed.connect(
								func():
									click_sound.play()
						)
	)

	for email_app_list_item in email_app.email_app_list_items:
		email_app_list_item.email_pressed.connect(
				func(_email_app_list_item: EmailAppListItem) -> void:
					click_sound.play()
		)


func _unhandled_input(event: InputEvent) -> void:
	if (event.is_action_pressed(&"pause") or event.is_action_pressed(&"interact")) and Global.in_pc_ui:
		var in_app := false

		for app in [email_app]:
			if app.visible:
				in_app = true

		if not in_app:
			exit()
			get_viewport().set_input_as_handled()


func _on_visibility_changed() -> void:
	if visible:
		interact_sound.play()
		screen_content_container.offset_transform_scale.y = 0
		var t := create_tween()
		t.tween_property(self, "modulate", Color.WHITE, 0.25).from(Color.TRANSPARENT)
		t.tween_property(screen_content_container, "offset_transform_scale:y", 1, 0.2).from(0)


func _process(_delta: float) -> void:
	Global.in_pc_ui = visible
	if visible:
		exit_button.text = "[%s]\nEXIT" % OS.get_keycode_string(SaveDataManager.get_options_data().pause_exit_menu_action_physical_keycode)


func exit() -> void:
	var t := create_tween()
	t.tween_property(screen_content_container, "offset_transform_scale:y", 0, 0.2)
	t.tween_property(self, "modulate", Color.TRANSPARENT, 0.25)
	await t.finished

	email_app.hide()
	Global.desk.pc_interaction_camera_exit_transition()
	Events.pc_state_change.emit(false)
	hide()


func _on_email_button_pressed() -> void:
	email_app.show()


func _on_shop_button_pressed() -> void:
	new_shop_items = false


func set_unread_count():
	unread_label.visible = false
	unread_label.text = str(Global.unread_email_count)
	if Global.unread_email_count != 0:
		unread_label.visible = true
