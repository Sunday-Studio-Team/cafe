## Autoload (registered as "RunStatsTracker").
## Listens to gameplay events on the Events bus and records them into a
## RunStats resource: Each run is saved as a JSON file in user://run_history/,
## and each shift also adds a row to runs_v#.csv there.
extends Node

const RUN_HISTORY_DIR: String = "user://run_history"

## resource that is replaced on the next main_scene_ready and never saved.
var _run: RunStats = RunStats.new()
var _recording: bool = false
var _shift_started: bool = false
var _shift_started_at: float = 0.0
## Real seconds of unpaused play. Unaffected by Engine.time_scale, 
## needed bc the barista guide lowers during the remake minigame.
var _clock: float = 0.0
var _open_minigame: String = ""
var _open_minigame_started_at: float = 0.0
var _tutorial_stage_started_at: Dictionary[String, float] = {}
## Customer instance id -> name of the machine they queued at, 
## so the existing order_* signals (which only carry the customer) can be attributed.
var _customer_machine: Dictionary[int, String] = {}
var _emails_read_at_start: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE

	# Run lifecycle
	Events.main_scene_ready.connect(_begin_run)
	Events.shift_started.connect(_on_shift_started)
	Events.time_up.connect(_end_run.bind(RunStats.Outcome.COMPLETED))
	Events.scene_switch_requested.connect(func(_scene): _end_run_early())
	Events.quit_game_requested.connect(_end_run_early)

	# Machines
	Events.machine_customer_queued.connect(_on_machine_customer_queued)
	Events.order_served.connect(func(c: Customer): _machine_of(c).customers_served += 1)
	Events.order_remade.connect(func(c: Customer): _machine_of(c).drinks_remade += 1)
	Events.order_accepted.connect(func(c: Customer): _machine_of(c).drinks_accepted_without_remake += 1)
	Events.machine_customer_timed_out.connect(func(m: Machine): _machine(m).customers_timed_out += 1)
	Events.machine_ran_out_of_ingredients.connect(func(m: Machine): _machine(m).ran_out_of_ingredients += 1)
	Events.machine_refilled.connect(func(m: Machine): _machine(m).refills += 1)
	Events.machine_broke_down.connect(func(m: Machine): _machine(m).breakdowns += 1)
	Events.machine_fixed.connect(_on_machine_fixed)
	Events.machine_spilled.connect(func(m: Machine): _machine(m).spills += 1)
	Events.machine_spill_cleaned.connect(func(m: Machine): _machine(m).spills_cleaned += 1)

	# Help desk
	Events.help_desk_customer_queued.connect(func(): _run.help_desk_customers_queued += 1)
	Events.help_desk_customer_helped.connect(func(): _run.help_desk_customers_helped += 1)
	Events.help_desk_customer_timed_out.connect(func(): _run.help_desk_customers_timed_out += 1)

	# Cameras
	Events.camera_caught_player.connect(_on_camera_caught_player)
	Events.camera_disabled.connect(_on_camera_disabled)

	# Minigames
	Events.minigame_active.connect(_on_minigame_opened)
	Events.minigame_end.connect(_on_minigame_finished)
	Events.minigame_cancelled.connect(_on_minigame_abandoned)
	Events.force_close_minigame.connect(_on_minigame_abandoned)

	# Items, Tippy, tutorial
	Events.item_activated.connect(_on_item_activated)
	Events.tippy_boss_kidnapped_player.connect(func(): _run.tippy_catches += 1)
	Events.tutorial_stage_started.connect(_on_tutorial_stage_started)
	Events.tutorial_stage_completed.connect(_on_tutorial_stage_completed)
	
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_end_run_early()


func _process(delta: float) -> void:
	if Engine.time_scale > 0.0:
		_clock += delta / Engine.time_scale


func _physics_process(delta: float) -> void:
	if not _recording or not _shift_started or Global.in_ui:
		return
	if not is_instance_valid(Global.player):
		return
	var player: Player = Global.player
	# Same "actually moving" test the security cameras use.
	if player.get_last_motion() == Vector3.ZERO:
		return
	if player.is_sprinting():
		_run.seconds_sprinting += delta
	else:
		_run.seconds_walking += delta
		
		

# --- Run lifecycle ---

func _begin_run() -> void:
	_end_run_early() # never silently drop a run that wasn't closed

	_run = RunStats.new()
	_run.day = Global.day
	_run.was_tutorial = Global.playing_tutorial
	_run.started_at = Time.get_datetime_string_from_system(false, true)
	_emails_read_at_start = Global.read_emails.size()
	_customer_machine.clear()
	_tutorial_stage_started_at.clear()
	_open_minigame = ""
	_shift_started = false
	_recording = true


func _on_shift_started() -> void:
	_shift_started = true
	_shift_started_at = _clock
	# Snapshot here rather than at scene load: the loadout can change in the break room.
	var item_ids := PackedStringArray()
	for item: Item in Global.owned_items:
		item_ids.append(item.item_id)
	_run.items_equipped = item_ids


## Leaving a run without time_up: a tutorial ending, a restart, a quit.
func _end_run_early() -> void:
	if not _recording:
		return
	if _run.was_tutorial:
		_end_run(RunStats.Outcome.TUTORIAL)
	elif _shift_started:
		_end_run(RunStats.Outcome.ABANDONED)
	else:
		# Left from the break room before playing: nothing worth saving.
		_recording = false


func _end_run(outcome: RunStats.Outcome) -> void:
	if not _recording:
		return # e.g. a second time_up
	_recording = false

	if _open_minigame != "":
		_on_minigame_abandoned()

	_run.outcome = outcome
	_run.ended_at = Time.get_datetime_string_from_system(false, true)
	_run.shift_seconds = _clock - _shift_started_at if _shift_started else 0.0
	_run.money_earned = Global.daily_cafe_money
	_run.money_goal = Stats.current.daily_profit_goals_each_day.get(Global.day, 0.0)
	_run.met_money_goal = _run.money_earned >= _run.money_goal
	_run.final_rating = Global.employee_rating

	# Global.read_emails accumulates across days, so only take this run's part.
	var emails := PackedStringArray()
	for email: EmailData in Global.read_emails.slice(_emails_read_at_start):
		emails.append(email.resource_path.get_file())
	_run.emails_read = emails

	_run.finalize()
	_save(_run)
	
func _save(run: RunStats) -> void:
	var dir_error: Error = DirAccess.make_dir_recursive_absolute(RUN_HISTORY_DIR)
	if dir_error != OK:
		push_error("RunStatsTracker: could not create %s (error %d)" % [RUN_HISTORY_DIR, dir_error])
		return
	_write_json(run)
	if run.outcome != RunStats.Outcome.TUTORIAL:
		_append_csv_row(run)


## Named like 2026-12-05_19-51-54_day4_tutorial.json: sorts by date and says what it is when shared.
## Happy to change this to something else, but I thought I'd get pedantic
func _write_json(run: RunStats) -> void:
	var file_name: String = "%s_day%d_%s.json" % [
		run.started_at.replace(":", "-").replace(" ", "_"), run.day, run.outcome_name()]
	var path: String = RUN_HISTORY_DIR.path_join(file_name)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("RunStatsTracker: could not write %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return
	file.store_string(JSON.stringify(run.to_dict(), "\t", false))
	print("RunStatsTracker: saved %s" % path)


## One row per shift. A new schema version starts a new file, so a file's rows should (god I hope) always match its header.
func _append_csv_row(run: RunStats) -> void:
	var path: String = RUN_HISTORY_DIR.path_join("runs_v%d.csv" % RunStats.SCHEMA_VERSION)
	var is_new_file: bool = not FileAccess.file_exists(path)
	var file := FileAccess.open(path, FileAccess.WRITE if is_new_file else FileAccess.READ_WRITE)
	if file == null:
		push_error("RunStatsTracker: could not write %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return
	var row: Dictionary = run.to_csv_row()
	file.seek_end()
	if is_new_file:
		file.store_csv_line(PackedStringArray(row.keys()))
	file.store_csv_line(PackedStringArray(row.values().map(func(value): return str(value))))
	
	
# --- Machines ---

func _machine(machine: Machine) -> MachineRunStats:
	return _run.machine(String(machine.name))


func _machine_of(customer: Customer) -> MachineRunStats:
	return _run.machine(_customer_machine.get(customer.get_instance_id(), "Unknown"))


func _on_machine_customer_queued(machine: Machine, customer: Customer) -> void:
	_customer_machine[customer.get_instance_id()] = String(machine.name)
	_machine(machine).customers_queued += 1


func _on_machine_fixed(machine: Machine, by_hammer: bool) -> void:
	var stats: MachineRunStats = _machine(machine)
	stats.breakdown_fixes += 1
	if by_hammer:
		stats.hammer_fixes += 1


# --- Cameras ---

func _on_camera_caught_player(camera: SecurityCam3D, reason: StringName) -> void:
	var stats: CameraRunStats = _run.camera(String(camera.name))
	match reason:
		&"sprinting":
			stats.caught_sprinting += 1
		&"remaking":
			stats.caught_remaking += 1


func _on_camera_disabled(camera: SecurityCam3D, method: StringName) -> void:
	var stats: CameraRunStats = _run.camera(String(camera.name))
	match method:
		&"whipped_cream":
			stats.whipped_creamed += 1
		&"minigame":
			stats.disabled_by_minigame += 1


# --- Minigames ---

func _on_minigame_opened(minigame_name: String) -> void:
	_open_minigame = minigame_name
	_open_minigame_started_at = _clock


func _on_minigame_finished() -> void:
	# Empty when a minigame emits minigame_end twice (the spill minigame can).
	if _open_minigame == "":
		return
	_run.minigame(_open_minigame).record(_clock - _open_minigame_started_at)
	_open_minigame = ""


func _on_minigame_abandoned() -> void:
	if _open_minigame == "":
		return
	_run.minigame(_open_minigame).abandoned += 1
	_open_minigame = ""


# --- Items and tutorial ---

func _on_item_activated(item: Item) -> void:
	_run.item_uses[item.item_id] = _run.item_uses.get(item.item_id, 0) + 1


func _on_tutorial_stage_started(stage_id: String) -> void:
	_tutorial_stage_started_at[stage_id] = _clock


func _on_tutorial_stage_completed(stage_id: String) -> void:
	if not _tutorial_stage_started_at.has(stage_id):
		return
	var seconds: float = _clock - _tutorial_stage_started_at[stage_id]
	_run.tutorial_stage_seconds[stage_id] = _run.tutorial_stage_seconds.get(stage_id, 0.0) + seconds
