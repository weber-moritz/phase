extends CanvasLayer

## LEVEL INTRO: Schwarzer Screen + Levelname, 2s halten, 1s ausfaden,
## dann Steuerung freigeben (Pause lösen) und selbst verschwinden.
## WICHTIG: Process Mode = "Always" im Inspector — sonst friert das
## Intro bei seiner eigenen Pause mit ein und kommt nie wieder los.

const HOLD_TIME := 2.0   # Sekunden voll sichtbar
const FADE_TIME := 1.0    # Sekunden Ausblenden

var _t := 0.0
var _fading := false

@onready var rect: ColorRect = $ColorRect
@onready var label: Label = $Label

func _ready() -> void:
	# Levelname aus dem Dateinamen:
	# "res://levels/specimen_01.tscn" → "specimen_01"
	label.text = get_tree().current_scene.scene_file_path.get_file().get_basename()
	get_tree().paused = true   # Player eingefroren bis Fade fertig

func _process(delta: float) -> void:
	_t += delta
	if not _fading:
		if _t >= HOLD_TIME:
			_fading = true
		return
	var a := 1.0 - (_t - HOLD_TIME) / FADE_TIME
	if a <= 0.0:
		get_tree().paused = false
		queue_free()   # Overlay komplett weg
		return
	rect.color.a = a
	label.modulate.a = a
