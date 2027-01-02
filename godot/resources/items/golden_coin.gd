class_name GoldenCoin
extends RigidBody3D




#@export var explode_sound: AudioStreamPlayer3D
@export var model: Node3D
@export var expire_timer: Timer
@export var area: Area3D

var player: Player
var tippy_boss: TippyBoss


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	body_entered.connect(_on_body_entered)
	player = Global.player
	if(Global.tippy_boss!=null):
		tippy_boss = Global.tippy_boss
	else:
		tippy_boss = null	
	expire_timer.timeout.connect(golden_coin_expired)
	area.body_entered.connect(_golden_coin_check_near_tippy)


func _on_body_entered(body: PhysicsBody3D) -> void:
	
	# if we hit something solid like a wall, we fall.
	if body is StaticBody3D:
		gravity_scale = 1
		linear_damp = 1
		if tippy_boss == null:
			return
		tippy_boss.start_golden_coin_chase(self)


func golden_coin_expired()-> void:
	
	# called when the golden coin exists for too long.
	
	if tippy_boss != null: # if we are on day 5...; run this block of code
		tippy_boss.golden_coin= null
		tippy_boss.set_state(tippy_boss.State.CHASING)
		# do we need a state change...?
		
	queue_free()


func _golden_coin_check_near_tippy(_body: PhysicsBody3D)-> void:
	if tippy_boss == null:
		return
	
	#if body is TippyBoss: # then we should call some function on Tippy!
	#	print("_golden_coin_check_near_tippy; found TippyBoss")
	#	tippy_boss.grab_coin()
	#else: # do nothing.
	return
