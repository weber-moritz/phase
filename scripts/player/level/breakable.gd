extends StaticBody3D

## Brüchige Plattform:
##   - EIS fällt drauf (Fall-Geschwindigkeit > min_fall_speed)  -> bricht
##   - EIS läuft mit Schwung dagegen (> min_run_speed)          -> bricht
##   - Wasser/Gas: passiert nichts (nur Eis ist schwer/hart genug)
##
## Der PLAYER meldet den Aufprall selbst (on_impact, siehe player.gd):
## Er kennt als einziger die Geschwindigkeit VOR der Kollision.
## Kein Sensor-Area mehr nötig – die Szene ist nur noch:
##
##   BreakablePlatform (StaticBody3D, DIESES Skript)
##   ├─ CollisionShape3D   (BoxShape3D – die echte Plattform)
##   ├─ <Visual>            (ins Feld "Visual" ziehen, z.B. Node3D-Bau)

const STATE_SOLID := 2   # wie State.SOLID im Player-Controller

@export var min_fall_speed := 2.0   # senkrechte Aufprall-Geschwindigkeit
@export var min_run_speed := 3.0    # horizontale Ramm-Geschwindigkeit
## Der Node, der beim Bruch unsichtbar wird. Im Inspector zuweisen!
@export var visual: Node3D

var _broken := false


func on_impact(body_state: int, vel: Vector3, normal: Vector3) -> void:
	# Vom Player nach jedem move_and_slide() gerufen, pro Kollision einmal.
	# vel = Geschwindigkeit VOR dem Aufprall, normal = Fläche, die wir trafen.
	if _broken:
		return
	if body_state != STATE_SOLID:
		return   # NUR Eis ist schwer genug (Wasser/Gas sollen nichts hier)

	# Oben getroffen (normal zeigt nach oben) -> draufgefallen.
	if normal.y > 0.5 and vel.y < -min_fall_speed:
		_break_now()
	# Seitlich getroffen -> gerannt.
	elif absf(normal.x) > 0.5 and absf(vel.x) > min_run_speed:
		_break_now()


func _break_now() -> void:
	_broken = true
	# Vorläufig: still deaktivieren (kein Animations-Aufwand).
	for c in get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", true)
	if visual:
		visual.visible = false
	# TODO später: Bruch-Partikel, Mesh-Trümmer, Respawn-Timer.


func reset() -> void:
	# Für Respawn/Checkpoint-Rücksetzung: Plattform wiederherstellen.
	_broken = false
	for c in get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", false)
	if visual:
		visual.visible = true
