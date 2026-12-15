extends Node2D

@onready var animationPlayer = $AnimationPlayer
@onready var animatedSprite = $AnimatedSprite2D

var animations:= ["loop_0","switch_0_30","loop_30","switch_30_60","loop_60","switch_60_99"]
var currentAnim = 0

func _ready() -> void:
	animationPlayer.play("tippy loading animation test")

func play_next_anim():
	animatedSprite.play(animations[currentAnim])
	currentAnim+=1
	if currentAnim > (animations.size() - 1):
		currentAnim = 0
	print(currentAnim)
