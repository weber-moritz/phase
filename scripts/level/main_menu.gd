extends Control

## MAIN MENU: Titel + Play-Button. Play = erstes Level laden.

@export var level_path := "res://levels/specimen_01.tscn"   # ← dein echter Pfad!

@onready var play_button: Button = $CenterContainer/VBoxContainer/PlayButton

func _ready() -> void:
	play_button.pressed.connect(_on_play_pressed)

func _on_play_pressed() -> void:
	get_tree().change_scene_to_file(level_path)
