extends Node3D

@export var area: Area3D        # ← Area hier reinziehen (Inspector)
@export var respawn: Marker3D  # ← Respawn-Marker hier reinziehen

func _ready() -> void:
	if area == null:
		push_error("Filtration: Area3D nicht zugewiesen!")
		return
	area.body_entered.connect(_on_area_body_entered)

func _on_area_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		body.checkpoint = respawn.global_position
		body.clean(body.POLLUTION_MAX)
		body.add_temperature(body.TEMP_NEUTRAL - body.temperature)
