class_name LiquidProfile
extends BodyProfile

## Werte des FLÜSSIG-Zustands.
## !! HIER DEINE GETUNTEN WERTE EINTRAGEN – mit deinen Zahlen aus der
## !! jetzigen blob_visuals.gd überschreiben, nicht meine Defaults übernehmen!

func _init() -> void:
	# ── Maße ──
	point_count = 16
	ring_radius = 0.5
	max_dist = 0.85                # Invariante: >= 1.15 * ring_radius

	# ── Federn ──
	stiffness_edge = 0.3           # Haut: runter = squishiger (Teig↔Ballon)
	stiffness_diag = 0.2           # Anti-Einknicken
	stiffness_center = 0.03        # Einwärts-Bremse zum Kern
	stiffness_area = 0.3           # Ballon-Druck: Plumpheits-Wächter
	anti_roll = 0.006              # exakt der alte Wert (center 0.03 * 0.2): unverändert

	# ── Bewegung ──
	gravity = 70.0                 # Sackkraft
	damping = 0.88                 # runter = mehr Jiggle
	push_strength = 30.0
	max_step = 0.25
	floor_friction = 0.5
	margin = 0.02
	adv_trail = 0.9
	snap_threshold = 3.0
	iterations = 3

	# ── Kern ──
	core_lookahead = 0.1
	core_stiffness = 0.15
	core_damping = 0.8
	core_max_speed = 0.35

	# ── Logik-Flags ──
	landing_kick = true
	kick_factor = 0.01
	kick_max = 0.1

	# ── Shader-Feeding ──
	ripple_base = 0.02
	ripple_vel_factor = 0.012
	ripple_smooth = 8.0

	# ── Debug ──
	debug_draw = false
