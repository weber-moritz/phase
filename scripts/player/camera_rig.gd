extends Node3D

@export var follow_speed := 5.0
@export var offset := Vector3(0.0, 2.0, 7.0)

var _target: Node3D

func _ready() -> void:
	_target = get_tree().get_first_node_in_group("player")

func _process(delta: float) -> void:
	if _target == null:
		return
	position = position.lerp(_target.position + offset, follow_speed * delta)
