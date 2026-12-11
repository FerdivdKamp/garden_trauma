extends Node3D


func _ready() -> void:
	$Camera.look_at(Vector3(0, 0.85, 0))
	$Robot/AnimationPlayer.play(&"Walk")
