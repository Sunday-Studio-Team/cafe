## Everything recorded about one played day/run.
## Only raw facts are recorded during play, calcs in finalize()
class_name RunStats
extends Resource

## Full recording of a single run. Totals and averages are defined in finalize();
## all other stats are tracked during gameplay

enum Outcome {
	IN_PROGRESS,
	COMPLETED,   ## time_up activated
	TUTORIAL,    ## tutorial runs end with a scene reload, never time_up
	ABANDONED,   ## left mid-shift
}

## ## Minigame relevant stats tracked -- which minigames count towards which stats
const MINIGAME_CATEGORIES := {
	"remake": ["Captcha"],
	"fix": ["Arrows", "Colors"],
	"spill": ["SpillClean"],
	"refill": ["Refill"],
	"help_desk": ["Typing"],
	"camera_disable": ["Lines"],
}

@export_group("Run")
@export var run_number: int = 0
@export var day: int = 0
@export var was_tutorial: bool = false
@export var outcome: Outcome = Outcome.IN_PROGRESS
@export var started_at: String = ""
@export var ended_at: String = ""

@export_group("Results")
@export var money_earned: float = 0.0
@export var money_goal: float = 0.0
@export var met_money_goal: bool = false
@export var final_rating: float = 0.0

@export_group("Summary")
@export var outcome_name: String = ""
@export var served_rate: float = 0.0
@export var timeout_rate: float = 0.0
@export var remake_rate: float = 0.0
@export var help_desk_helped_rate: float = 0.0
@export var sprint_share: float = 0.0

@export_group("Help desk")
@export var help_desk_customers_queued: int = 0
@export var help_desk_customers_helped: int = 0
@export var help_desk_customers_timed_out: int = 0

@export_group("Items")
@export var items_equipped: PackedStringArray = PackedStringArray()
@export var item_uses: Dictionary[String, int] = {}

@export_group("Emails")
@export var emails_read: PackedStringArray = PackedStringArray()
@export var emails_read_count: int = 0

@export_group("Movement")
@export var seconds_walking: float = 0.0
@export var seconds_sprinting: float = 0.0

@export_group("Tutorial and final day")
## Keyed by the first voice line id of each action-gated tutorial stage.
@export var tutorial_stage_seconds: Dictionary[String, float] = {}
@export var tippy_catches: int = 0

@export_group("Machines")
@export var machines: Dictionary[String, MachineRunStats] = {}
## Derived: sum of every int field across all machines.
@export var machine_totals: Dictionary[String, int] = {}

@export_group("Cameras")
@export var cameras: Dictionary[String, CameraRunStats] = {}
## Derived: sum of every int field across all cameras.
@export var camera_totals: Dictionary[String, int] = {}

@export_group("Minigames")
@export var minigames: Dictionary[String, MinigameRunStats] = {}
## Derived: average completion time per MINIGAME_CATEGORIES entry.
@export var minigame_category_averages: Dictionary[String, float] = {}

func machine(machine_name: String) -> MachineRunStats:
	if not machines.has(machine_name):
		machines[machine_name] = MachineRunStats.new()
	return machines[machine_name]


func camera(camera_name: String) -> CameraRunStats:
	if not cameras.has(camera_name):
		cameras[camera_name] = CameraRunStats.new()
	return cameras[camera_name]


func minigame(minigame_name: String) -> MinigameRunStats:
	if not minigames.has(minigame_name):
		minigames[minigame_name] = MinigameRunStats.new()
	return minigames[minigame_name]
	
## Computes every derived field
func finalize() -> void:
	machine_totals.clear()
	_sum_int_fields(machines.values(), machine_totals)
	camera_totals.clear()
	_sum_int_fields(cameras.values(), camera_totals)

	minigame_category_averages.clear()
	for minigame_stats: MinigameRunStats in minigames.values():
		minigame_stats.finalize()
	for category: String in MINIGAME_CATEGORIES:
		var times := PackedFloat32Array()
		for minigame_name: String in MINIGAME_CATEGORIES[category]:
			if minigames.has(minigame_name):
				times.append_array(minigames[minigame_name].completion_times)
		if not times.is_empty():
			minigame_category_averages[category] = MinigameRunStats.average(times)

	emails_read_count = emails_read.size()


	outcome_name = Outcome.keys()[outcome]
	var queued: int = machine_totals.get("customers_queued", 0)
	var served: int = machine_totals.get("customers_served", 0)
	served_rate = _ratio(served, queued)
	timeout_rate = _ratio(machine_totals.get("customers_timed_out", 0), queued)
	remake_rate = _ratio(machine_totals.get("drinks_remade", 0), served)
	help_desk_helped_rate = _ratio(help_desk_customers_helped, help_desk_customers_queued)
	sprint_share = _ratio(seconds_sprinting, seconds_walking + seconds_sprinting)
	money_earned = snappedf(money_earned, 0.01)
	final_rating = snappedf(final_rating, 0.01)
	seconds_walking = snappedf(seconds_walking, 0.1)
	seconds_sprinting = snappedf(seconds_sprinting, 0.1)
	for category: String in minigame_category_averages:
		minigame_category_averages[category] = snappedf(minigame_category_averages[category], 0.01)

static func _sum_int_fields(entries: Array, totals: Dictionary[String, int]) -> void:
	for entry: Resource in entries:
		for property in entry.get_property_list():
			var is_script_var: bool = (property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0
			if is_script_var and property.type == TYPE_INT:
				var key: String = property.name
				totals[key] = totals.get(key, 0) + entry.get(key)




static func _ratio(part: float, whole: float) -> float:
	return snappedf(part / whole, 0.01) if whole > 0.0 else 0.0
