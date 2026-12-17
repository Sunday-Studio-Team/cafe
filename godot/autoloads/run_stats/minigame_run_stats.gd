## Completion times (in real seconds) for one minigame over one run.
class_name MinigameRunStats
extends Resource

@export var completion_times: PackedFloat32Array = PackedFloat32Array()
@export var average_time: float = 0.0
## Opened but not finished (cancelled, force closed, or the shift ended).
@export var abandoned: int = 0


func record(seconds: float) -> void:
	completion_times.append(snappedf(seconds, 0.01))


func finalize() -> void:
	average_time = snappedf(average(completion_times), 0.01)


static func average(times: PackedFloat32Array) -> float:
	if times.is_empty():
		return 0.0
	var total: float = 0.0
	for t in times:
		total += t
	return total / times.size()
