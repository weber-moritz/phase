class_name BodyProfile
extends RefCounted

## Basis-Schema aller Zustands-Profile. Der VerletRing greift NUR auf
## diese typisierten Felder zu. WERTE stehen in den Unterklassen:
##   body_liquid_profile.gd  (flüssig)
##   body_gas_profile.gd     (gas)
##   body_solid_profile.gd   (solid)
## lerp_between() mischt zwei Profile ineinander – das ist der
## komplette Zustands-Übergang (Review-Regel: nur ring_radius als
## "echte" Größe, alles andere lerpt als Wert).

# ── Maße ──
var point_count: int = 16
var ring_radius: float = 0.5
var max_dist: float = 0.85        # Invariante: >= 1.15 * ring_radius
var self_min_dist: float = 0.0    # Anti-Falten: Nicht-Nachbarn halten Mindestabstand (0 = aus)
var squareness: float = 0.0       # 0 = Kreis-Silhouette, >0 = Richtung Würfel (Squircle)

# ── Federn ──
var stiffness_edge: float = 0.0
var stiffness_diag: float = 0.0
var stiffness_center: float = 0.0
var stiffness_area: float = 0.0
var anti_roll: float = 0.0   # tangentialer Zug zum Winkel-Slot: Anti-Raupen/-Rollen,
							 # EIGENER Parameter (früher an stiffness_center gekoppelt)

# ── Bewegung ──
var gravity: float = 0.0
var damping: float = 1.0
var push_strength: float = 0.0
var push_vertical: float = 0.0    # Gas: Input drückt auch hoch/runter (flüssig: 0 = nur horizontal, wie immer)
var max_step: float = 0.25        # Anti-Zerreißen
var floor_friction: float = 0.5
var margin: float = 0.02
var adv_trail: float = 0.9
var snap_threshold: float = 3.0
var iterations: int = 3

# ── Kern ──
var core_lookahead: float = 0.0
var core_stiffness: float = 0.0
var core_damping: float = 1.0
var core_max_speed: float = 0.35   # Review-Merge #8
var core_bias := Vector3.ZERO      # Gas: Kern-Anker über der Mitte (Review #7)

# ── Logik-Flags ──
var landing_kick: bool = false
var kick_factor: float = 0.01
var kick_max: float = 0.1
var radial_collide: bool = false   # Gas: Strahl-vom-Zentrum-Kollision (Wand-Blindspot-Fix)

# ── Shader-Feeding ──
var ripple_base: float = 0.02
var ripple_vel_factor: float = 0.012
var ripple_smooth: float = 8.0

# ── Debug ──
var debug_draw: bool = false


func lerp_between(a: BodyProfile, b: BodyProfile, t: float) -> void:
	# Füllt self als Mischung aus a (t=0) und b (t=1).
	ring_radius = lerpf(a.ring_radius, b.ring_radius, t)
	max_dist = lerpf(a.max_dist, b.max_dist, t)
	self_min_dist = lerpf(a.self_min_dist, b.self_min_dist, t)
	squareness = lerpf(a.squareness, b.squareness, t)
	stiffness_edge = lerpf(a.stiffness_edge, b.stiffness_edge, t)
	stiffness_diag = lerpf(a.stiffness_diag, b.stiffness_diag, t)
	stiffness_center = lerpf(a.stiffness_center, b.stiffness_center, t)
	stiffness_area = lerpf(a.stiffness_area, b.stiffness_area, t)
	anti_roll = lerpf(a.anti_roll, b.anti_roll, t)
	gravity = lerpf(a.gravity, b.gravity, t)
	damping = lerpf(a.damping, b.damping, t)
	push_strength = lerpf(a.push_strength, b.push_strength, t)
	push_vertical = lerpf(a.push_vertical, b.push_vertical, t)
	max_step = lerpf(a.max_step, b.max_step, t)
	floor_friction = lerpf(a.floor_friction, b.floor_friction, t)
	margin = lerpf(a.margin, b.margin, t)
	adv_trail = lerpf(a.adv_trail, b.adv_trail, t)
	snap_threshold = lerpf(a.snap_threshold, b.snap_threshold, t)
	iterations = a.iterations          # bleibt (beide 3)
	core_lookahead = lerpf(a.core_lookahead, b.core_lookahead, t)
	core_stiffness = lerpf(a.core_stiffness, b.core_stiffness, t)
	core_damping = lerpf(a.core_damping, b.core_damping, t)
	core_max_speed = lerpf(a.core_max_speed, b.core_max_speed, t)
	core_bias = a.core_bias.lerp(b.core_bias, t)
	landing_kick = b.landing_kick if t >= 0.5 else a.landing_kick
	radial_collide = b.radial_collide if t >= 0.5 else a.radial_collide
	kick_factor = lerpf(a.kick_factor, b.kick_factor, t)
	kick_max = lerpf(a.kick_max, b.kick_max, t)
	ripple_base = lerpf(a.ripple_base, b.ripple_base, t)
	ripple_vel_factor = lerpf(a.ripple_vel_factor, b.ripple_vel_factor, t)
	ripple_smooth = lerpf(a.ripple_smooth, b.ripple_smooth, t)
	debug_draw = a.debug_draw          # Debug hängt am flüssig-Profil
