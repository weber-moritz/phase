class_name BurstPipe
extends Node3D

## BURST PIPE: Strahl blockt alles außer SOLID.
## toggle() schaltet hin und her (an/aus) — aufgerufen z.B. vom Ventil.
## Temperatur bleibt unberührt. starts_broken = spritzt von Beginn an.

@export var collision: CollisionShape3D   # Blockier-Box im Strahl
@export var spray: Node3D                  # Strahl-Visual
@export var starts_broken := true          # true = Strahl an von Anfang an

var _player: Node3D
var _off := false

func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player")
	if collision == null:
		push_error("BurstPipe: Collision-Shape nicht zugewiesen!")
	_off = not starts_broken
	_apply_state()

func _physics_process(_delta: float) -> void:
	if _off or _player == null:
		return
	# Strahl an → blockt alles außer SOLID
	collision.disabled = _is_solid()

func _is_solid() -> bool:
	# ← an dein Player-State-API anpassen, falls es anders heißt!
	return _player.state == _player.State.SOLID

func toggle() -> void:
	_off = not _off
	_apply_state()

func _apply_state() -> void:
	collision.disabled = _off
	if spray:
		spray.visible = not _off
