extends Node3D

## START-TANK: Erster Bewegungs-Input des Spielers → Glas-Shards
## fallen gemütlich raus (Tween, keine Physik, kein Trigger).

@export var glass_model: Node3D
@export var shard_pattern := "tank_glass_0*"
@export var break_dir := Vector3(1, 0, 0)   # Flugrichtung nach draußen
@export var fly_distance := 0.7             # sanft statt 1.5
@export var fly_time := 1.3                 # langsamer = weniger explosiv

var _player: Node3D
var _broken := false

func _ready() -> void:
	if glass_model == null:
		push_error("StartTank: glass_model fehlt! (tank-Instanz reinziehen)")
		return
	_player = get_tree().get_first_node_in_group("player")

func _physics_process(_delta: float) -> void:
	if _broken or _player == null:
		return
	if _player is CharacterBody3D:
		var v := (_player as CharacterBody3D).velocity
		# Nur horizontale Bewegung — das Landen nach dem Spawn zählt nicht.
		if Vector2(v.x, v.z).length() > 0.5:
			_break()

func _break() -> void:
	_broken = true
	for mesh in glass_model.find_children(shard_pattern, "MeshInstance3D", true, false):
		var dur := randf_range(fly_time * 0.8, fly_time)
		var spin := Vector3(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6), randf_range(-0.6, 0.6))
		var offset := break_dir * randf_range(fly_distance * 0.5, fly_distance) \
			+ Vector3(randf_range(-0.2, 0.2), -randf_range(0.4, 1.0), randf_range(-0.2, 0.2))
		var t := create_tween()
		t.set_parallel(true)
		# EASE_IN: startet sanft, wird schneller — wie Fallen statt Explosion
		t.tween_property(mesh, "position", mesh.position + offset, dur) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		t.tween_property(mesh, "rotation", mesh.rotation + spin, dur)
		t.chain().tween_callback(mesh.hide)
