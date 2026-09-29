class_name BodyProfile
extends RefCounted

## Basis-Schema aller Zustands-Profile. Der VerletRing greift NUR auf
## diese typisierten Felder zu – deshalb stehen hier Typ-Defaults,
## die WERTE stehen in den Unterklassen:
##   body_liquid_profile.gd  (flüssig)
##   body_gas_profile.gd     (Phase 2)

# ── Maße ──
var point_count: int = 16
var ring_radius: float = 0.5
var max_dist: float = 0.85        # Invariante: >= 1.15 * ring_radius

# ── Federn ──
var stiffness_edge: float = 0.0
var stiffness_diag: float = 0.0
var stiffness_center: float = 0.0
var stiffness_area: float = 0.0

# ── Bewegung ──
var gravity: float = 0.0
var damping: float = 1.0
var push_strength: float = 0.0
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

# ── Logik-Flags ──
var landing_kick: bool = false
var kick_factor: float = 0.01
var kick_max: float = 0.1

# ── Shader-Feeding ──
var ripple_base: float = 0.02
var ripple_vel_factor: float = 0.012
var ripple_smooth: float = 8.0

# ── Debug ──
var debug_draw: bool = false
