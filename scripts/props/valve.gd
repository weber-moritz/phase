extends Node3D

## VALVE: Jeder E-Druck flippt die zugeordneten Pipes an/aus.
## Rad dreht bei jedem Druck in die andere Richtung.

@export var wheel: Node3D
@export var interaction_area: Area3D
@export var pipes: Array[Node3D] = []   # BurstPipe-Instanzen aus dem SZENE-BAUM reinziehen

const TURN_TIME := 0.6
const TURNS := 3.0

var _armed := false
var _busy := false          # solange das Rad dreht: kein Doppel-Trigger
var _dir := 1.0             # Drehrichtung wechselt pro Druck

func _ready() -> void:
	if interaction_area == null:
		push_error("Valve: Interaction-Area nicht zugewiesen!")
		return
	interaction_area.body_entered.connect(_on_body_entered)
	interaction_area.body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_armed = true

func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_armed = false

func _physics_process(_delta: float) -> void:
	if _armed and not _busy and Input.is_action_just_pressed("interact"):
		_flip()

func _flip() -> void:
	_busy = true
	_dir = -_dir   # her und her: rechtsrum, linksrum, rechtsrum …
	var t := create_tween()
	t.tween_property(wheel, "rotation:z", wheel.rotation.z + TAU * TURNS * _dir, TURN_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_callback(_flip_pipes)

func _flip_pipes() -> void:
	for pipe in pipes:
		pipe.call("toggle")
	_busy = false
