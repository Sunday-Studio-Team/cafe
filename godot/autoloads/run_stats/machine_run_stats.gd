## Per-machine counters for one run.
class_name MachineRunStats
extends Resource

@export var customers_queued: int = 0
@export var customers_served: int = 0
@export var customers_timed_out: int = 0
@export var drinks_remade: int = 0
@export var drinks_accepted_without_remake: int = 0
@export var ran_out_of_ingredients: int = 0
@export var refills: int = 0
@export var breakdowns: int = 0
@export var breakdown_fixes: int = 0
@export var hammer_fixes: int = 0
@export var spills: int = 0
@export var spills_cleaned: int = 0
