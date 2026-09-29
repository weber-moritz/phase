extends Node3D

## Body-Controller: orchestriert EINEN VerletRing, füttert die Renderer,
## hält die Player-Kopplung (Input, Fallgeschwindigkeit, Bodenkontakt).
## Phase 0 = reiner Refactor: nur flüssig, Verhalten identisch zur alten
## blob_visuals.gd. State-Wiring + Gas kommen in Phase 2.

# Collider (ab Phase 2/3 benutzt – jetzt schon im Inspector verdrahten)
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

var ring := VerletRing.new()
var profile := LiquidProfile.new()

var last_center := Vector3.ZERO
var was_on_floor := false
var fall_speed := 0.0
var ripple_current := 0.02

var debug_points: Array[MeshInstance3D] = []
var debug_lines: MeshInstance3D


func _ready() -> void:
	ring.setup(profile.point_count)
	ring.reset(player.global_position, profile)
	last_center = player.global_position
	_push_material()   # Shader nie mit Nullen starten lassen
	if profile.debug_draw:
		_setup_debug()


func _physics_process(delta: float) -> void:
	var center := player.global_position
	var disp := center - last_center

	# Teleport-/Respawn-Sicherung
	if disp.length() > profile.snap_threshold:
		ring.teleport(center, profile)
		disp = Vector3.ZERO
	last_center = center

	var push_dir := Input.get_axis(ACTION_LEFT, ACTION_RIGHT)
	var input_dir := Vector2(
		Input.get_axis(ACTION_LEFT, ACTION_RIGHT),
		Input.get_axis(ACTION_DOWN, ACTION_UP)   # move_up = +y
	)

	ring.derive_measures(profile)   # Maße JE FRAME aus Radius neu (Review-Regel)
	ring.update_core(center, input_dir, profile)
	ring.advect(disp, profile)
	ring.integrate(delta, push_dir, profile)

	var space_state := get_world_3d().direct_space_state
	for _it in profile.iterations:
		ring.solve_constraints(profile)
		ring.solve_area(profile)
		ring.solve_collisions(space_state, player.get_rid(), profile)

	_landing_impulse(center)
	_push_material()

	# Ripple folgt der Spielergeschwindigkeit
	var ripple_target: float = profile.ripple_base + player.velocity.length() * profile.ripple_vel_factor
	ripple_current = lerpf(ripple_current, ripple_target, profile.ripple_smooth * delta)
	liquid_mat.set_shader_parameter("ripple_amount", ripple_current)

	if profile.debug_draw:
		_update_debug()


func _landing_impulse(center: Vector3) -> void:
	# Player-Kopplung (Fall-Speed, Bodenkontakt) wohnt HIER, nicht im Ring.
	if not player.is_on_floor():
		fall_speed = maxf(fall_speed, -player.velocity.y)
		was_on_floor = false
		return
	if not was_on_floor:
		if profile.landing_kick:
			var kick: float = clampf(fall_speed * profile.kick_factor, 0.0, profile.kick_max)
			ring.apply_landing_kick(center, kick)
		fall_speed = 0.0
	was_on_floor = true


func _push_material() -> void:
	ring.build_output(player.global_position)
	liquid_mat.set_shader_parameter("ring", ring.ring_local)
	# Volumen-Tiefe: z gleicht Breite UND Höhe aus
	liquid_mat.set_shader_parameter("z_scale", clampf(1.0 / (ring.out_width * ring.out_height), 0.6, 1.6))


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
