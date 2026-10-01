extends Control

## Generischer Werte-Balken: findet den Player automatisch (Group "player"),
## liest EINE konfigurierbare Zahl und füllt sich mit Farbmischung.
## Pro Instanz einstellbar – deshalb zwei Instanzen statt zwei Skripte:
##   - Pollution-Bar: value_property = "pollution", blau -> braun, keine Zonen
##   - Heat-Bar:       value_property = "temperature", blau -> rot, Zonen AN
## Später als Vignette: dieses Element löschen, neues rein – das HUD drumrum
## und der Player ändern sich nicht.
##
## Szenen-Aufbau (value_bar.tscn, Root = Control mit DIESEM Skript):
##   ValueBar (Control)
##   ├─ BG       (ColorRect, z.B. 220x22, dunkel, halbtransparent)
##   ├─ Fill     (ColorRect, 2px eingerückt, Farbe egal – Skript färbt)
##   └─ ZoneMarks (Control, optional) – zwei dünne ColorRects bei 25%/75%
##       ├─ Mark25  (2px breit, volle Höhe, helle Farbe)
##       └─ Mark75  (2px breit, volle Höhe, helle Farbe)
##     (Positionen gelten für BG-Breite 220: Mark25 bei x=55, Mark75 bei x=165)

@export var value_property := "pollution"   # Player-Variable, die gelesen wird
@export var value_max := 100.0
@export var fill_gradient: Gradient   # Farbverlauf leer -> voll, im Inspector editierbar.
									  # Heat-Vorschlag: 0.0 tiefblau, 0.25 eis-cyan,
									  # 0.50 klares Wasser-Blau, 0.75 orange, 1.0 rot
@export var show_zone_marks := false   # Heat: Marker bei 25%/75% (Band-Grenzen)

var _player: Node
var _gradient: Gradient

@onready var bg: ColorRect = $BG
@onready var fill: ColorRect = $Fill
@onready var zone_marks: Control = get_node_or_null("ZoneMarks")


func _ready() -> void:
	# Zonen-Marker nur anzeigen, wenn diese Instanz sie braucht.
	if zone_marks:
		zone_marks.visible = show_zone_marks
	# Gradient-Schutz: ohne Zuweisung im Inspector wäre es null.
	_gradient = fill_gradient if fill_gradient != null else Gradient.new()


func _process(_delta: float) -> void:
	# Lazy-Suche wie gehabt: robust gegen Baum-Reihenfolge.
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
		if _player == null:
			return
	if not (value_property in _player):
		return   # Player kennt den Wert nicht: still abwarten

	var ratio: float = clampf(float(_player.get(value_property)) / value_max, 0.0, 1.0)
	fill.size.x = bg.size.x * ratio
	fill.color = _gradient.sample(ratio)
