class_name SolidProfile
extends BodyProfile

## Werte des SOLID-Zustands: Schnee-Knete auf Würfel-Silhouette.
## 0 springy, Dellen füllen sich langsam, kein Wabern.

func _init() -> void:
	# ── Maße ──
	point_count = 16
	ring_radius = 0.5
	max_dist = 0.7            # Invariante bei squareness>0: >= 1.2 * ring_radius (Ecken ragen 1.19x raus!)
	self_min_dist = 0.2        # Anti-Falten
	squareness = 0.8          # leicht weichere Würfel-Silhouette (Schneeball statt Lego)

	# ── Federn ── (ECHTER SAND: keine Form-Erinnerung beim Verformen.
	# Dellen BLEIBEN sitzen, der Würfel kommt nur ganz träge zurück.)
	stiffness_edge = 0.06         # sehr lose Kohäsion
	stiffness_diag = 0.03
	stiffness_center = 0.01       # SEHR träge Form-Rückkehr – Verformung hält deutlich länger
	stiffness_area = 0.005        # kaum Volumen-Zwang
	anti_roll = 0.002             # exakt der alte Wert (center 0.01 * 0.2): unverändert

	# ── Bewegung ──
	gravity = 6.0                # leicht – sackt kaum noch unter eigenem Gewicht
	damping = 0.5                # stärkste Absorption: kaum Rückfeder-Rest
	push_strength = 0.0          # solid verformt sich NICHT durch Haltedirection
	push_vertical = 0.0
	max_step = 0.25
	floor_friction = 0.95        # WIRKLICH rutschig (0.95 = 95% der Bewegung bleiben). 0.0 wäre MAX-Grip!
	margin = 0.02
	adv_trail = 1.0             # KEIN Nachzieh-Lag: solid verschiebt sich starr mit
	snap_threshold = 3.0
	iterations = 3

	# ── Kern ──
	core_lookahead = 0.05
	core_stiffness = 0.45         # Anker folgt STRAMM – kein nachschwingender Kern
	core_damping = 0.6            # und absorbiert dabei selbst
	core_max_speed = 0.35
	core_bias = Vector3.ZERO     # solid = exakt zentriert

	# ── Logik-Flags ──
	landing_kick = false          # KEIN Platsch-Kick – die Delle entsteht durchs Aufprallen selbst
	kick_factor = 0.0
	kick_max = 0.0
	radial_collide = true         # gleiche Wand-Sicherheit wie Gas

	# ── Shader-Feeding ──
	ripple_base = 0.012            # leichte Schleich-Wellen: kein starres Rutschen
	ripple_vel_factor = 0.006      # bei Bewegung minimal stärker
	ripple_smooth = 8.0

	# ── Debug ──
	debug_draw = false
