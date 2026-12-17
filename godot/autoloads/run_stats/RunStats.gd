## Everything recorded about one played day ("run").
## Raw facts are recorded during play; totals are computed in finalize(),
## and to_dict() builds the JSON layout that gets saved.
class_name RunStats
extends Resource

## Bump this whenever the JSON layout changes, so old and new files can be told apart.
const SCHEMA_VERSION: int = 1

enum Outcome {
	IN_PROGRESS,
	COMPLETED,   ## time_up activated
	TUTORIAL,    ## tutorial runs end with a scene reload, never time_up
	ABANDONED,   ## left mid-shift
}

## Which minigames count towards which stat.
const MINIGAME_CATEGORIES := {
	"remake": ["Captcha"],
	"fix": ["Arrows", "Colors"],
	"spill": ["SpillClean"],
	"refill": ["Refill"],
	"help_desk": ["Typing"],
	"camera_disable": ["Lines"],
}

@export_group("Run")
@export var day: int = 0
@export var was_tutorial: bool = false
@export var outcome: Outcome = Outcome.IN_PROGRESS
@export var started_at: String = ""
@export var ended_at: String = ""
@export var shift_seconds: float = 0.0

@export_group("Results")
@export var money_earned: float = 0.0
@export var money_goal: float = 0.0
@export var met_money_goal: bool = false
@export var final_rating: float = 0.0

@export_group("Help desk")
@export var help_desk_customers_queued: int = 0
@export var help_desk_customers_helped: int = 0
@export var help_desk_customers_timed_out: int = 0

@export_group("Items")
@export var items_equipped: PackedStringArray = PackedStringArray()
@export var item_uses: Dictionary[String, int] = {}

@export_group("Emails")
@export var emails_read: PackedStringArray = PackedStringArray()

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


func outcome_name() -> String:
	return String(Outcome.keys()[outcome]).to_lower()


## Computes the totals. Call once, right before saving.
func finalize() -> void:
	machine_totals = _sum_int_fields(MachineRunStats.new(), machines.values())
	camera_totals = _sum_int_fields(CameraRunStats.new(), cameras.values())


## The saved JSON layout. Tutorial runs only record their stage times;
## every other run writes every section, zeros included.
func to_dict() -> Dictionary:
	var data := {
		"schema_version": SCHEMA_VERSION,
		"run": {
			"day": day,
			"outcome": outcome_name(),
			"started_at": started_at,
			"ended_at": ended_at,
			"shift_seconds": _round(shift_seconds, 1),
		},
	}
	if outcome == Outcome.TUTORIAL:
		var stages := {}
		for stage_id: String in tutorial_stage_seconds:
			var short_id: String = stage_id.get_slice("_repeat", 0).trim_prefix("voice_line_")
			stages[short_id] = _round(tutorial_stage_seconds[stage_id], 2)
		data["tutorial_stages"] = stages
		return data

	var queued: int = machine_totals.get("customers_queued", 0)
	var served: int = machine_totals.get("customers_served", 0)
	var timed_out: int = machine_totals.get("customers_timed_out", 0)
	var remade: int = machine_totals.get("drinks_remade", 0)

	data["results"] = {
		"money_earned": _round(money_earned, 2),
		"money_goal": money_goal,
		"met_money_goal": met_money_goal,
		"final_rating": _round(final_rating, 2),
	}
	data["machine_customers"] = {
		"queued": queued,
		"served": served,
		"timed_out": timed_out,
		"unresolved": queued - served - timed_out,
		"served_rate": _ratio(served, queued),
		"timeout_rate": _ratio(timed_out, queued),
	}
	data["drinks"] = {
		"remade": remade,
		"accepted_without_remake": machine_totals.get("drinks_accepted_without_remake", 0),
		"remake_rate": _ratio(remade, served),
	}
	data["help_desk"] = {
		"queued": help_desk_customers_queued,
		"helped": help_desk_customers_helped,
		"timed_out": help_desk_customers_timed_out,
		"helped_rate": _ratio(help_desk_customers_helped, help_desk_customers_queued),
	}
	data["machine_upkeep"] = {}
	for key: String in ["ran_out_of_ingredients", "refills", "breakdowns", "breakdown_fixes", "hammer_fixes", "spills", "spills_cleaned"]:
		data["machine_upkeep"][key] = machine_totals.get(key, 0)
	data["minigames"] = _minigame_summary()
	data["camera_totals"] = camera_totals
	data["cameras"] = _per_entity(cameras)
	data["items"] = {"equipped": Array(items_equipped), "uses": item_uses}
	data["movement"] = {
		"seconds_walking": _round(seconds_walking, 1),
		"seconds_sprinting": _round(seconds_sprinting, 1),
		"sprint_share": _ratio(seconds_sprinting, seconds_walking + seconds_sprinting),
	}
	data["emails_read"] = Array(emails_read)
	data["tippy_catches"] = tippy_catches
	data["machines"] = _per_entity(machines)
	return data


## One flat row for runs_v#.csv: run info, every summary section, and each
## minigame category's average and abandon count. Not for tutorial runs.
func to_csv_row() -> Dictionary:
	var data := to_dict()
	var row := {}
	for key: String in data["run"]:
		row[key] = data["run"][key]
	for section: String in ["results", "machine_customers", "drinks", "help_desk", "machine_upkeep", "camera_totals", "movement"]:
		for key: String in data[section]:
			row["%s_%s" % [section, key]] = data[section][key]
	for category: String in data["minigames"]:
		row["%s_average_seconds" % category] = data["minigames"][category]["average_seconds"]
		row["%s_abandoned" % category] = data["minigames"][category]["abandoned"]
	row["items_equipped"] = ";".join(items_equipped)
	row["tippy_catches"] = tippy_catches
	return row


func _minigame_summary() -> Dictionary:
	var summary := {}
	for category: String in MINIGAME_CATEGORIES:
		var names: Array = MINIGAME_CATEGORIES[category]
		var times := PackedFloat32Array()
		var abandoned: int = 0
		var by_minigame := {}
		for minigame_name: String in names:
			var stats: MinigameRunStats = minigames.get(minigame_name)
			if stats == null:
				continue
			times.append_array(stats.completion_times)
			abandoned += stats.abandoned
			by_minigame[minigame_name] = _round(MinigameRunStats.average(stats.completion_times), 2)
		var sorted_times: Array = Array(times)
		sorted_times.sort()
		var block := {
			"completed": times.size(),
			"abandoned": abandoned,
			"average_seconds": _round(MinigameRunStats.average(times), 2),
			"fastest_seconds": _round(sorted_times.front(), 2) if not times.is_empty() else 0.0,
			"slowest_seconds": _round(sorted_times.back(), 2) if not times.is_empty() else 0.0,
		}
		if names.size() > 1:
			block["by_minigame"] = by_minigame
		block["times_seconds"] = _times_to_list(times)
		summary[category] = block
	return summary


static func _times_to_list(times: PackedFloat32Array) -> Array:
	var list: Array = []
	for t in times:
		list.append(_round(t, 2))
	return list


## Every int field of each entity, keyed by name, in alphabetical name order.
static func _per_entity(entities: Dictionary) -> Dictionary:
	var result := {}
	var names: Array = entities.keys()
	names.sort()
	for entity_name: String in names:
		result[entity_name] = int_fields(entities[entity_name])
	return result


## Every int field of a stats resource, by name, in declaration order.
static func int_fields(entry: Resource) -> Dictionary[String, int]:
	var fields: Dictionary[String, int] = {}
	for property in entry.get_property_list():
		var is_script_var: bool = (property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0
		if is_script_var and property.type == TYPE_INT:
			fields[property.name] = entry.get(property.name)
	return fields


## Starts from a blank resource so every key exists, even with no entries.
static func _sum_int_fields(blank: Resource, entries: Array) -> Dictionary[String, int]:
	var totals := int_fields(blank)
	for entry: Resource in entries:
		var fields := int_fields(entry)
		for key: String in fields:
			totals[key] += fields[key]
	return totals


static func _ratio(part: float, whole: float) -> float:
	return _round(part / whole, 2) if whole > 0.0 else 0.0


## roundf then divide, rather than snappedf, so 0.35 is stored as 0.35
## and not 0.35000000000000003.
static func _round(value: float, decimals: int) -> float:
	var scale: float = pow(10.0, decimals)
	return roundf(value * scale) / scale
