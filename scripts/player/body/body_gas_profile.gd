class_name GasProfile
extends BodyProfile

## Werte des GAS-Zustands: 2x größer, schwerelos, Knete-Federn, kein Platsch.

func _init() -> void:
	# ── Maße ──
	point_count = 16
	ring_radius = 1.0            # 2x! Fläche folgt automatisch (×4)
	max_dist = 1.6                # Invariante: >= 1.15 * ring_radius
	self_min_dist = 0.35          # Anti-Falten: Nicht-Nachbarn nie näher als das

	# ── Federn ── (Knete-Design: Umfang hält, Kreis-Form wird NICHT erzwungen)
	stiffness_edge = 0.2          # STARKE Haut: der Umfang bleibt erhalten
	stiffness_diag = 0.1          # blockt scharfe Knickkanten (keine Falten-Starts), aber keine Kreis-Erzwingung
	stiffness_center = 0.0        # Abstand der Punkte zur Mitte ist EGAL
	stiffness_area = 0.05         # winzig: Volumen füllt sich nur ganz langsam wieder auf

	# ── Bewegung ──
	gravity = 0.0                # schwerelos: kein Auftrieb, kein Sinken
	damping = 0.80                # Achtung: KLEINER = stärker gedämpft. Killt Rückprall-Energie
	push_strength = 70.0          # STARK: Blob drückt sich sichtbar in die Ecke, wo du hinhältst
	push_vertical = 1.0           # auch hoch/runter drücken (Ecken unten/oben!)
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
	core_bias = Vector3(0.0, 0.15, 0.0)   # Blob hängt leicht UNTER der Mitte

	# ── Logik-Flags ──
	landing_kick = false          # Gas platscht nicht
	kick_factor = 0.0
	kick_max = 0.0
	radial_collide = true         # Wand-Blindspot-Fix: Radialstrahl ab Spielerzentrum

	# ── Shader-Feeding ──
	ripple_base = 0.12            # GROßE Schwallwellen auf der Oberfläche
	ripple_vel_factor = 0.012
	ripple_smooth = 8.0

	# ── Debug ──
	debug_draw = false
