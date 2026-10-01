extends Node3D

## LEVER: Interaktions-Trigger, der eine Temp-Zone HEAT ↔ COOL flippt.

@export var arm: Node3D              # Arm-Node aus der GLB (Ursprung am Scharnier)
@export var zone: Area3D             # TemperatureChanger-Instanz im Level
@export var interaction_area: Area3D # kleine Area um den Hebel = Reichweite

const FLIP_TIME := 0.35              # Notizen: TRANS_BACK = "Clonk"
const ARM_ANGLE := 0.6               # Kippwinkel +/- (Bogenmaß)

var _armed := false                   # Spieler in Reichweite?
var _on := false                      # Hebel-Stellung

func _ready() -> void:
	if interaction_area == null:
		push_error("Lever: Interaction-Area nicht zugewiesen!")
		return
	interaction_area.body_entered.connect(_on_body_entered)
	interaction_area.body_exited.connect(_on_body_exited)

	# Startposition: Hebel steht auf "Aus" — passend zum Startzustand _on = false
	if arm:
		arm.rotation.z = -ARM_ANGLE

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_armed = true

func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_armed = false

func _physics_process(_delta: float) -> void:
	if _armed and Input.is_action_just_pressed("interact"):
		_flip()

func _flip() -> void:
	_on = not _on
	if zone and zone.has_method("flip"):
		zone.flip()
	var target := ARM_ANGLE if _on else -ARM_ANGLE
	var t := create_tween()
	t.tween_property(arm, "rotation:z", target, FLIP_TIME).set_trans(Tween.TRANS_BACK)
