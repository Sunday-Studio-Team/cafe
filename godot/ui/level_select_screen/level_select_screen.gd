class_name LevelSelectScreen
extends CanvasLayer

@export var _previous_day_button: BaseButton
@export var _next_day_button: BaseButton
@export var _play_button: BaseButton
@export var _back_to_main_menu_button: BaseButton

@export var _page_spread: LevelSelectPageSpread
@export var _page_sub_viewport_a: SubViewport
@export var _level_view_a: LevelSelectLevelView
@export var _page_sub_viewport_b: SubViewport
@export var _level_view_b: LevelSelectLevelView

@export var _fake_flip_page: LevelSelectFakeFlipPage
@export var _page_flip_animation_player: AnimationPlayer
@export var _flip_to_next_animation_name: StringName

@export var _level_select_bookmark: LevelSelectBookmark

@export var _camera_animation_player: AnimationPlayer
@export var _camera_animation_name_zoom_in: StringName

@export var open_book_sound: AudioStreamPlayer
@export var page_flip_sound: AudioStreamPlayer
@export var press_play_sound: AudioStreamPlayer

var _animating: bool = false
var _finished_selection: bool = false

var _day: int = 0

var _old_page_sub_viewport: SubViewport
var _old_page_level_view: LevelSelectLevelView
var _new_page_sub_viewport: SubViewport
var _new_page_level_view: LevelSelectLevelView

func _ready() -> void:
	_previous_day_button.pressed.connect(_on_previous_day_button_pressed)
	_next_day_button.pressed.connect(_on_next_day_button_pressed)
	_play_button.pressed.connect(_on_play_button_pressed)
	_back_to_main_menu_button.pressed.connect(_on_back_to_main_menu_button_pressed)

	_old_page_sub_viewport = _page_sub_viewport_a
	_old_page_level_view = _level_view_a
	_new_page_sub_viewport = _page_sub_viewport_b
	_new_page_level_view = _level_view_b

	_page_spread.set_main_page_view(_old_page_sub_viewport)

	_fake_flip_page.visible = false

	# If coming from shift end or quitting from pause menu, go to the right day
	if Global.should_override_level_select_day:
		Global.should_override_level_select_day = false
		_day = Global.level_select_day_override
	else:
		# Load up the latest unlocked day
		_day = mini(SaveDataManager.save_data.latest_unlocked_day, Global.final_day)

	_old_page_level_view.set_splash_day(_day)
	_level_select_bookmark.set_bookmark_no_animation(_day)

	_update_prev_next_buttons()

	Global.in_level_select_menu = true

	open_book_sound.play()


func _on_play_button_pressed() -> void:
	if _finished_selection:
		return
	_finished_selection = true

	create_tween().tween_property(_play_button, "modulate:a", 0.0, 0.2)
	create_tween().tween_property(_previous_day_button, "modulate:a", 0.0, 0.2)
	create_tween().tween_property(_next_day_button, "modulate:a", 0.0, 0.2)

	press_play_sound.play()
	_camera_animation_player.play(_camera_animation_name_zoom_in)
	_level_select_bookmark.play_animation_swap_out()
	await _camera_animation_player.animation_finished
	
	# Hold on the zoomed-in splash for a bit!
	await get_tree().create_timer(1.5).timeout

	Global.in_level_select_menu = false
	Global.day = _day
	Events.scene_switch_requested.emit(SceneSwitcher.GameScene.MAIN_SCENE)


func _on_back_to_main_menu_button_pressed() -> void:
	if _finished_selection:
		return
	_finished_selection = true

	Global.in_level_select_menu = false
	# NOTE: this 2nd argument is skip_intro - the signal doesnt expect it but
	# the function in the scene switcher does . . .
	Events.scene_switch_requested.emit(SceneSwitcher.GameScene.MAIN_MENU, true)


func _update_prev_next_buttons() -> void:
	if _day == 1:
		_previous_day_button.visible = false
	else:
		_previous_day_button.visible = true

	if _day >= mini(SaveDataManager.save_data.latest_unlocked_day, Global.final_day):
		_next_day_button.visible = false
	else:
		_next_day_button.visible = true

func _on_previous_day_button_pressed() -> void:
	var new_day: int = _day - 1
	new_day = clampi(new_day, 1, mini(SaveDataManager.save_data.latest_unlocked_day, Global.final_day))
	if new_day == _day:
		return

	if _animating:
		return
	_animating = true

	_day = new_day

	page_flip_sound.play()

	await _level_select_bookmark.play_animation_swap_out()
	_new_page_level_view.set_splash_day(_day)
	_fake_flip_page.set_fake_page_view(_new_page_sub_viewport)
	_page_flip_animation_player.play_backwards(_flip_to_next_animation_name)
	# Wait a moment to avoid flicker
	await get_tree().process_frame
	await get_tree().process_frame
	_fake_flip_page.visible = true
	await _page_flip_animation_player.animation_finished
	_page_spread.set_main_page_view(_new_page_sub_viewport)
	_fake_flip_page.visible = false
	await _level_select_bookmark.play_animation_swap_in(_day)

	_swap_old_and_new_vars()
	_update_prev_next_buttons()

	_animating = false

func _on_next_day_button_pressed() -> void:
	var new_day: int = _day + 1
	new_day = clampi(new_day, 1, mini(SaveDataManager.save_data.latest_unlocked_day, Global.final_day))
	if new_day == _day:
		return

	if _animating:
		return
	_animating = true

	_day = new_day

	page_flip_sound.play()

	await _level_select_bookmark.play_animation_swap_out()
	_new_page_level_view.set_splash_day(_day)
	_fake_flip_page.set_fake_page_view(_old_page_sub_viewport)
	_page_flip_animation_player.play(_flip_to_next_animation_name)
	# Wait a moment to avoid flicker
	await get_tree().process_frame
	await get_tree().process_frame
	_fake_flip_page.visible = true
	_page_spread.set_main_page_view(_new_page_sub_viewport)
	await _page_flip_animation_player.animation_finished
	_fake_flip_page.visible = false
	await _level_select_bookmark.play_animation_swap_in(_day)

	_swap_old_and_new_vars()
	_update_prev_next_buttons()

	_animating = false

func _swap_old_and_new_vars() -> void:
	if _old_page_sub_viewport == _page_sub_viewport_a:
		_old_page_sub_viewport = _page_sub_viewport_b
		_old_page_level_view = _level_view_b
		_new_page_sub_viewport = _page_sub_viewport_a
		_new_page_level_view = _level_view_a
	else:
		_old_page_sub_viewport = _page_sub_viewport_a
		_old_page_level_view = _level_view_a
		_new_page_sub_viewport = _page_sub_viewport_b
		_new_page_level_view = _level_view_b
