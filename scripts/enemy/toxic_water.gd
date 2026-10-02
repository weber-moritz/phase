extends Node3D

## TOXIC WATER: Berührung = Tod. Die Todes-Logik (Freeze, Teleport,
## Timing) steckt im Player — hier wird nur noch getriggert.

@export var area: Area3D

func _ready() -> void:
	if area == null:
		push_error("ToxicWater: Area3D nicht zugewiesen!")
		return
	area.body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		body.call("die")   # Player regelt den Rest selbst
