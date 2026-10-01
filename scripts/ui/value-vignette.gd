extends Control

## Vollbild-Vignette für einen Zustandswert: färbt den Bildschirmrand
## weich ein, je höher der Wert. Gleiche Architektur wie value_bar.gd:
## Player über Group "player" finden, EINE konfigurierbare Zahl lesen,
## Präsentation macht das Element selbst.
##
## Szenen-Aufbau (value_vignette.tscn, Root = Control mit DIESEM Skript):
##   ValueVignette (Control)  – Anchor-Preset "Full Rect" (Füllt Bildschirm),
##                              Mouse Filter auf "Ignore" stellen!
##   └─ VignetteRect (ColorRect) – Anchor "Full Rect", Farbe egal,
##      ShaderMaterial mit value_vignette.gdshader dran

@export var value_property := "pollution"   # Player-Variable
@export var value_max := 100.0
@export var edge_color := Color(0.35, 0.28, 0.12, 0.6)   # Schlamm-Braun
@export var softness := 0.45                              # 0.45 = breit & weich

var _player: Node

@onready var vignette_rect: ColorRect = $VignetteRect


func _ready() -> void:
	# Statische Parameter einmal setzen, nur intensity läuft laufend mit.
	vignette_rect.material.set_shader_parameter("edge_color", edge_color)
	vignette_rect.material.set_shader_parameter("softness", softness)


func _process(_delta: float) -> void:
	# Lazy-Suche wie immer: robust gegen Baum-Reihenfolge.
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
		if _player == null:
			return
	if not (value_property in _player):
		return

	var ratio: float = clampf(float(_player.get(value_property)) / value_max, 0.0, 1.0)
	vignette_rect.material.set_shader_parameter("intensity", ratio)
