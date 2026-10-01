extends Node3D

@export var vision: Area3D
@export var muzzle: Marker3D
@export var projectile_scene: PackedScene
@export var pollution_per_hit := 15.0
@export var head: Node3D
@export var projectile_speed := 8.0
@export var lock_delay := 0.5     # Kopf friert ein, dann kommt der Schuss

const FIRE_COOLDOWN := 1.5
const TURN_SPEED := 5.0
const HEAD_REST_ANGLE := 0.0
const HEAD_MODEL_OFFSET := PI

var target: Node3D = null
var cooldown := 0.0
var locked_pos := Vector3.ZERO
var windup := 0.0

func _ready() -> void:
	if vision == null:
		push_error("Turret: Vision-Area nicht zugewiesen!")
		return
	vision.body_entered.connect(_on_vision_body_entered)
	vision.body_exited.connect(_on_vision_body_exited)

func _on_vision_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		target = body

func _on_vision_body_exited(body: Node3D) -> void:
	if body == target:
		target = null

func _physics_process(delta: float) -> void:
	cooldown = maxf(cooldown - delta, 0.0)

	# ── Windup: Kopf eingefroren, Schuss kommt gleich ──
	if windup > 0.0:
		windup -= delta
		if windup <= 0.0:
			_fire()
			cooldown = FIRE_COOLDOWN
		return  # kein Tracking, solange der Schuss lädt

	# ── Normal: Kopf folgt dem Ziel ──
	if head:
		var angle := HEAD_REST_ANGLE
		if target:
			var dir := target.global_position - head.global_position
			angle = atan2(dir.y, dir.x) + HEAD_MODEL_OFFSET
		head.rotation.z = lerp_angle(head.rotation.z, angle, TURN_SPEED * delta)

	# ── Windup starten: Position JETZT einfrieren ──
	if target and cooldown == 0.0:
		locked_pos = target.global_position + Vector3.UP * 0.3
		windup = lock_delay

func _fire() -> void:
	if projectile_scene == null or muzzle == null:
		push_error("Turret: Muzzle oder Projectile-Szene fehlt!")
		return
	var p := projectile_scene.instantiate()
	get_tree().current_scene.add_child(p)
	p.global_position = muzzle.global_position
	p.launch(muzzle.global_position.direction_to(locked_pos), projectile_speed, pollution_per_hit)
