extends Area3D

const LIFETIME := 6.0

var _vel := Vector3.ZERO
var _age := 0.0
var _pollution := 15.0

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func launch(dir: Vector3, speed: float, pollution: float) -> void:
	_vel = dir.normalized() * speed
	_pollution = pollution

func _physics_process(delta: float) -> void:
	global_position += _vel * delta
	_age += delta
	if _age >= LIFETIME:
		queue_free()

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		if body.state == body.State.SOLID:
			pass  # Eis absorbiert keinen Dreck — Projektil zerspringt
		else:
			body.add_pollution(15.0)  # TODO: vom Turret übergeben statt hardcode
	queue_free()  # nach jedem Treffer weg — Spieler ODER Wand
