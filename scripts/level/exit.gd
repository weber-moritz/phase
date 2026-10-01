extends Node3D

@export var area: Area3D
@export var next_scene: PackedScene

func _ready() -> void:
	if area == null:
		push_error("Exit: Area3D nicht zugewiesen!")
		return
	if next_scene == null:
		push_error("Exit: next_scene nicht zugewiesen!")
	area.body_entered.connect(_on_area_body_entered)

func _on_area_body_entered(body: Node3D) -> void:
	print("EXIT feuert: ", body.name)   # TESTZEILE – nach dem Fix wieder raus
	if not body.is_in_group("player"):
		return
	if next_scene == null:
		push_error("Exit: next_scene fehlt (obwohl schon geprüft — huh?)")
		return
	get_tree().change_scene_to_packed(next_scene)
