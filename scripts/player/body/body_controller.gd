extends Node3D

## Body-Controller v2: orchestriert EINEN VerletRing für ALLE Zustände.
## Liest den Zustand vom Player, lerpt die Profile ineinander, füttert
## das jeweils sichtbare Material und swapped die Collider.
## Die Player-Bewegung selbst bleibt unberührt (nur Lese-Zugriff).

# ── STATE-WIRING: AN DEIN BEWEGUNGS-SKRIPT ANPASSEN! ──
# NICHT VERWECHSELN – zwei verschiedene Rollen:
#   STATE_VAR = der NAME der Zustands-Variable im Player-Skript (String,
#               als Schlüssel für player.get()). "state" passt bei dir schon.
#   STATE_GAS = der WERT, den die Variable im Gas-Zustand HAT.
#               Dein state ist ein int -> hier muss die ZAHL rein.
#               Falscher Wert = kein Crash, aber Gas schaltet nie um.
# Wert unbekannt? Debug-Print unten in _physics_process einkommentieren,
# Gas-Taste drücken, Zahl aus der Konsole ablesen, hier eintragen.
const STATE_VAR := "state"
const STATE_GAS := 1
const STATE_BLEND := 2.5         # Übergangs-Geschwindigkeit (~1s gesamt)

# Collider – im Inspector auf die Shapes am Player ziehen
@export var collision_liquid: CollisionShape3D
@export var collision_gas: CollisionShape3D

const ACTION_LEFT := "move_left"
const ACTION_RIGHT := "move_right"
const ACTION_UP := "move_up"
const ACTION_DOWN := "move_down"

@onready var player: CharacterBody3D = get_parent()
@onready var body_liquid: MeshInstance3D = $body_liquid
@onready var body_gas: MeshInstance3D = $body_gas
@onready var liquid_mat: ShaderMaterial = body_liquid.get_active_material(0) as ShaderMaterial
@onready var gas_mat: ShaderMaterial = body_gas.get_active_material(0) as ShaderMaterial

var ring := VerletRing.new()
var liquid_profile := LiquidProfile.new()
var gas_profile := GasProfile.new()
var current := BodyProfile.new()      # die Mischung, die der Ring pro Frame sieht

var gas_amount := 0.0                # 0 = flüssig, 1 = gas (der Fade-Percent)
var _collider_target := -1.0         # -1 = noch nicht gesetzt
var last_center := Vector3.ZERO
var was_on_floor := false
var fall_speed := 0.0
var ripple_current := 0.02

var debug_points: Array[MeshInstance3D] = []
var debug_lines: MeshInstance3D


func _ready() -> void:
	if gas_mat == null:
		push_warning("body_controller: body_gas hat kein ShaderMaterial – Gas bleibt unsichtbar.")
	var start_gas := _is_gas_state()
	gas_amount = 1.0 if start_gas else 0.0
	current.lerp_between(liquid_profile, gas_profile, gas_amount)

	ring.setup(current.point_count)
	ring.reset(player.global_position, current)
	last_center = player.global_position
	_update_fades()
	_update_colliders(gas_amount)
	_push_material()   # Shader nie mit Nullen starten lassen
	if current.debug_draw:
		_setup_debug()


func _is_gas_state() -> bool:
	# Typ-sicher: crasht nie, egal ob state int, String oder Enum ist.
	# (int == String ist in GDScript ein harter Fehler – deshalb über str().)
	var raw: Variant = player.get(STATE_VAR)
	return str(raw) == str(STATE_GAS)


func _physics_process(delta: float) -> void:
	var center := player.global_position
	var disp := center - last_center

	# Teleport-/Respawn-Sicherung
	if disp.length() > current.snap_threshold:
		ring.teleport(center, current)
		disp = Vector3.ZERO
	last_center = center

	# ── Zustand + Blend ──
	var is_gas := _is_gas_state()
	# Gas-Wert unbekannt? Nächste Zeile einkommentieren, Gas-Taste drücken,
	# Zahl aus der Konsole ablesen -> oben in STATE_GAS eintragen.
	#print("[body_controller] player.state: ", player.get(STATE_VAR))
	var target := 1.0 if is_gas else 0.0
	gas_amount = lerpf(gas_amount, target, clampf(STATE_BLEND * delta, 0.0, 1.0))
	current.lerp_between(liquid_profile, gas_profile, gas_amount)

	_update_fades()
	_update_colliders(target)

	# ── Ring-Simulation mit der gemischten Profil ──
	var push_dir := Input.get_axis(ACTION_LEFT, ACTION_RIGHT)
	var input_dir := Vector2(
		Input.get_axis(ACTION_LEFT, ACTION_RIGHT),
		Input.get_axis(ACTION_DOWN, ACTION_UP)   # move_up = +y
	)

	ring.derive_measures(current)   # Maße JE FRAME aus Radius neu (Review-Regel)
	ring.update_core(center, input_dir, current)
	ring.advect(disp, current)
	# Squish-Kraft: in die Richtung, die du HÄLTST. y-Anteil nur bei Gas
	# (push_vertical lerpt bei flüssig auf 0 -> Wasser unverändert).
	ring.integrate(delta, Vector2(push_dir, input_dir.y * current.push_vertical), current)

	var space_state := get_world_3d().direct_space_state
	for _it in current.iterations:
		ring.solve_constraints(current)
		ring.solve_area(current)
		ring.solve_collisions(space_state, player.get_rid(), current, center)

	_landing_impulse(center)
	_push_material()

	# Ripple folgt der Spielergeschwindigkeit – nur ans SICHTBARE Material
	var ripple_target: float = current.ripple_base + player.velocity.length() * current.ripple_vel_factor
	ripple_current = lerpf(ripple_current, ripple_target, current.ripple_smooth * delta)
	if body_liquid.visible:
		liquid_mat.set_shader_parameter("ripple_amount", ripple_current)
	if body_gas.visible and gas_mat:
		gas_mat.set_shader_parameter("ripple_amount", ripple_current)

	if current.debug_draw:
		_update_debug()


func _update_fades() -> void:
	# Sequenzieller Fade (Review-Merge #3): nie beide Meshes gleichzeitig sichtbar.
	# GeometryInstance3D.transparency fadet das GANZE Mesh – der Wasser-Shader
	# bleibt unangetastet und eingefroren.
	body_liquid.transparency = clampf(gas_amount * 2.0, 0.0, 1.0)
	body_liquid.visible = gas_amount < 0.5
	if gas_mat:
		body_gas.visible = gas_amount >= 0.5
		body_gas.transparency = clampf(1.0 - (gas_amount - 0.5) * 2.0, 0.0, 1.0)


func _update_colliders(target: float) -> void:
	# Nur beim Ziel-Wechsel, nicht jeden Frame. set_deferred, weil Shape-Änderungen
	# erst den NÄCHSTEN Physik-Frame greifen (Review-Merge #5).
	if target == _collider_target:
		return
	_collider_target = target
	if collision_liquid:
		collision_liquid.set_deferred("disabled", target > 0.5)
	if collision_gas:
		collision_gas.set_deferred("disabled", target < 0.5)
	# HINWEIS Phase 3: gas -> flüssig in enger Stelle kann in Wände clippen.
	# Dann kommt hier der ShapeCast3D-Check vor dem Re-Enable der Box rein.


func _landing_impulse(center: Vector3) -> void:
	# Player-Kopplung (Fall-Speed, Bodenkontakt) wohnt HIER, nicht im Ring.
	if not player.is_on_floor():
		fall_speed = maxf(fall_speed, -player.velocity.y)
		was_on_floor = false
		return
	if not was_on_floor:
		if current.landing_kick:
			var kick: float = clampf(fall_speed * current.kick_factor, 0.0, current.kick_max)
			ring.apply_landing_kick(center, kick)
		fall_speed = 0.0
	was_on_floor = true


func _push_material() -> void:
	ring.build_output(player.global_position)

	# Radius-bewusste z-Tiefe: gleicht Breite UND Höhe aus, skaliert mit.
	# (Bei flüssig r=0.5 identisch zum alten 1/(w*h)-Wert – Regression-safe.)
	var r := current.ring_radius
	var z := 8.0 * r * r * r / (ring.out_width * ring.out_height)
	var zc := clampf(z, 1.2 * r, 3.2 * r)

	if body_liquid.visible:
		liquid_mat.set_shader_parameter("ring", ring.ring_local)
		liquid_mat.set_shader_parameter("z_scale", zc)

	if body_gas.visible and gas_mat:
		gas_mat.set_shader_parameter("ring", ring.ring_local)
		gas_mat.set_shader_parameter("z_scale", zc)
		# Nebel-Dichte (Review-Merge #6): gequetschte Fläche -> dickerer Fog.
		# pow(..., 1.5): leichte Quetschung ignoriert, starke deutlich sichtbar.
		var ratio := ring.target_area / maxf(ring.current_area, ring.target_area * 0.2)
		gas_mat.set_shader_parameter("density", clampf(pow(ratio, 1.5), 1.0, 2.5))


func _setup_debug() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.05
	sphere.height = 0.1
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.2, 0.2)
	for i in ring.point_count:
		var m := MeshInstance3D.new()
		m.mesh = sphere
		m.material_override = mat
		m.top_level = true
		add_child(m)
		debug_points.append(m)
	debug_lines = MeshInstance3D.new()
	debug_lines.mesh = ImmediateMesh.new()
	debug_lines.material_override = mat
	debug_lines.top_level = true
	add_child(debug_lines)


func _update_debug() -> void:
	for i in ring.point_count:
		debug_points[i].global_position = ring.pos[i]
	var im: ImmediateMesh = debug_lines.mesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in ring.point_count:
		im.surface_add_vertex(debug_lines.to_local(ring.pos[i]))
	im.surface_add_vertex(debug_lines.to_local(ring.pos[0]))
	im.surface_end()
