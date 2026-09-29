extends MeshInstance3D

## Soft-Body-Blob: 16 Verlet-Punkte (Ring) + vorauseilender Kern auf der CPU.
## Der Shader morpht die Kugel auf die Ring-Silhouette.
## Reine Optik – das Movement bleibt unberührt.

const ACTION_LEFT := "move_left"
const ACTION_RIGHT := "move_right"
const ACTION_UP := "move_up"
const ACTION_DOWN := "move_down"

const POINT_COUNT := 16
const RING_RADIUS := 0.5
const STIFFNESS_EDGE := 0.3      # Haut (0.4 = Ballon-Haut, runter = Teig)
const STIFFNESS_DIAG := 0.15      # Diagonal-Streben: Anti-Einknicken/-Zerreißen
const STIFFNESS_CENTER := 0.04   # Einwärts-Bremse gegen den Kern
const STIFFNESS_AREA := 0.3      # Ballon-Druck: hält Puddle am Boden plump
const ITERATIONS := 3
const DAMPING := 0.88            # runter = mehr Jiggle, hoch = zäher Teig
const GRAVITY := 65.0            # Sackkraft: hoch = mehr Puddle
const PUSH_STRENGTH := 30.0      # Input-Druck: seitliche Kraft in Tast-Richtung
const MARGIN := 0.02
const MAX_DIST := 0.85           # HARTE Größen-Obergrenze vom Kern (fixt Wachsen)
const MAX_STEP := 0.25           # Anti-Zerreißen: max. Punkt-Bewegung pro Frame
const SNAP_THRESHOLD := 3.0     # Teleport/Respawn-Erkennung
const ADV_TRAIL := 0.9           # Basisbewegungs-Vererbung (1.0 = starr mit dabei)
const FLOOR_FRICTION := 0.5      # 0 = Punkte kleben am Boden, 1 = seifenrutschig

# ── Kern (Phase 3): zieht den Ring wie die Kugel im Ballon ──
const CORE_LOOKAHEAD := 0.1      # wie weit der Kern dem Input vorauseilt
const CORE_STIFFNESS := 0.15     # wie straff der Kern seinem Ziel folgt
const CORE_DAMPING := 0.8       # Trägheit des Kerns (runter = mehr Nachschwingen)

const DEBUG_DRAW := false        # für Tear-Test kurz auf true stellen

const RIPPLE_BASE := 0.02
const RIPPLE_VEL_FACTOR := 0.012
const RIPPLE_SMOOTH := 8.0
const KICK_FACTOR := 0.01
const KICK_MAX := 0.1

@onready var player: CharacterBody3D = get_parent()
@onready var blob_mat: ShaderMaterial = get_active_material(0)

var pos := PackedVector3Array()
var old_pos := PackedVector3Array()
var edge_length := 0.0
var diag_length := 0.0
var target_area := 0.0          # echtes 16-Eck-Maß (kein Kreis -> kein Aufblähen)
var was_on_floor := false
var fall_speed := 0.0
var last_center := Vector3.ZERO
var ripple_current := 0.02
var push_dir := 0.0

var core := Vector3.ZERO
var core_old := Vector3.ZERO

var debug_points: Array[MeshInstance3D] = []
var debug_lines: MeshInstance3D


func _ready() -> void:
	edge_length = 2.0 * RING_RADIUS * sin(PI / POINT_COUNT)
	diag_length = 2.0 * RING_RADIUS * sin(TAU / POINT_COUNT)
	target_area = 0.5 * POINT_COUNT * RING_RADIUS * RING_RADIUS * sin(TAU / POINT_COUNT)
	pos.resize(POINT_COUNT)
	old_pos.resize(POINT_COUNT)
	_reset_ring(player.global_position)
	last_center = player.global_position
	_push_ring(player.global_position)   # Shader nie mit Nullen starten lassen
	if DEBUG_DRAW:
		_setup_debug()


func _physics_process(delta: float) -> void:
	var center := player.global_position
	var disp := center - last_center

	# Teleport-/Respawn-Sicherung: Ring neu aufsetzen
	if disp.length() > SNAP_THRESHOLD:
		_reset_ring(center)
		disp = Vector3.ZERO
	last_center = center

	push_dir = Input.get_axis(ACTION_LEFT, ACTION_RIGHT)
	_update_core(center)

	_advect(disp)
	_integrate(delta)
	for _it in ITERATIONS:
		_solve_constraints(core)   # Anker ist der KERN, nicht die Spielermitte
		_solve_area()
		_solve_collisions()
	_landing_impulse(center)
	_push_ring(center)

	var ripple_target: float = RIPPLE_BASE + player.velocity.length() * RIPPLE_VEL_FACTOR
	ripple_current = lerpf(ripple_current, ripple_target, RIPPLE_SMOOTH * delta)
	blob_mat.set_shader_parameter("ripple_amount", ripple_current)

	if DEBUG_DRAW:
		_update_debug()


func _update_core(center: Vector3) -> void:
	# Kern-Ziel: Spielermitte + Input-Richtung * LOOKAHEAD.
	# Ohne Input pendelt der Kern in die Mitte zurück -> Blob wird rund.
	var dir := Vector2(
		Input.get_axis(ACTION_LEFT, ACTION_RIGHT),
		Input.get_axis(ACTION_DOWN, ACTION_UP)   # move_up = +y
	)
	var target := center
	if dir.length() > 0.1:
		target = center + Vector3(dir.x, dir.y, 0.0).normalized() * CORE_LOOKAHEAD

	# Kern ist selbst ein Verlet-Punkt mit Trägheit:
	# er schwingt dem Ziel nach statt zu snappen -> der "Zupf"-Charakter.
	var vel := (core - core_old) * CORE_DAMPING
	core_old = core
	core += vel + (target - core) * CORE_STIFFNESS


func _reset_ring(center: Vector3) -> void:
	for i in POINT_COUNT:
		var a := -PI + i * TAU / POINT_COUNT
		pos[i] = center + Vector3(cos(a), sin(a), 0.0) * RING_RADIUS
		old_pos[i] = pos[i]
	core = center
	core_old = center


func _advect(disp: Vector3) -> void:
	# Basisbewegung des Players VOR der Integration vererben:
	# kein Gummiband-Lag, die Punkte simulieren nur noch die Abweichung.
	for i in POINT_COUNT:
		pos[i] += disp
		old_pos[i] += disp * ADV_TRAIL
	core += disp
	core_old += disp


func _integrate(delta: float) -> void:
	var g := -GRAVITY * delta * delta
	var px := push_dir * PUSH_STRENGTH * delta * delta
	for i in POINT_COUNT:
		var vel := (pos[i] - old_pos[i]) * DAMPING
		# ANTI-ZERREISSEN: kein Punkt bewegt sich je mehr als MAX_STEP
		# pro Frame -> der Ring kann nicht invertieren/aufreißen.
		var vl := vel.length()
		if vl > MAX_STEP:
			vel = vel / vl * MAX_STEP
		old_pos[i] = pos[i]
		pos[i] += vel + Vector3(px, g, 0.0)


func _solve_constraints(anchor: Vector3) -> void:
	# Anker = Kern (vorauseilend), nicht mehr die starre Spielermitte.
	# Die Einwärts-Bremse spannt den Ring auf den Kern -> "Kugel zieht Ballon".
	for i in POINT_COUNT:
		var j := (i + 1) % POINT_COUNT
		var d := pos[j] - pos[i]
		var dist := d.length()
		if dist > 0.0001:
			var err := (dist - edge_length) / dist * STIFFNESS_EDGE * 0.5
			pos[i] += d * err
			pos[j] -= d * err

		var k := (i + 2) % POINT_COUNT
		var dd := pos[k] - pos[i]
		var ddist := dd.length()
		if ddist > 0.0001:
			var derr := (ddist - diag_length) / ddist * STIFFNESS_DIAG * 0.5
			pos[i] += dd * derr
			pos[k] -= dd * derr

		var c := anchor - pos[i]
		var cdist := c.length()
		if cdist > RING_RADIUS and cdist > 0.0001:
			var cerr := (cdist - RING_RADIUS) / cdist * STIFFNESS_CENTER
			pos[i] += c * cerr

		# Explosions-Sicherung (relativ zum Kern)
		var off := pos[i] - anchor
		var olen := off.length()
		if olen > MAX_DIST:
			pos[i] = anchor + off / olen * MAX_DIST


func _solve_area() -> void:
	var a := 0.0
	for i in POINT_COUNT:
		var j := (i + 1) % POINT_COUNT
		a += pos[i].x * pos[j].y - pos[j].x * pos[i].y
	a = absf(a) * 0.5

	var deficit := (target_area - a) / target_area * STIFFNESS_AREA
	if absf(deficit) < 0.001:
		return
	for i in POINT_COUNT:
		var j := (i + 1) % POINT_COUNT
		var ex := pos[j].x - pos[i].x
		var ey := pos[j].y - pos[i].y
		var el := sqrt(ex * ex + ey * ey)
		if el < 0.0001:
			continue
		var nx := ey / el * deficit * 0.5
		var ny := -ex / el * deficit * 0.5
		pos[i] += Vector3(nx, ny, 0.0)
		pos[j] += Vector3(nx, ny, 0.0)


func _solve_collisions() -> void:
	var space := get_world_3d().direct_space_state
	for i in POINT_COUNT:
		if pos[i] == old_pos[i]:
			continue
		var query := PhysicsRayQueryParameters3D.create(old_pos[i], pos[i])
		query.exclude = [player.get_rid()]
		var hit := space.intersect_ray(query)
		if not hit:
			continue
		var n: Vector3 = hit.normal
		var vel := pos[i] - old_pos[i]
		pos[i] = hit.position + n * MARGIN
		var vn := vel.dot(n)
		var slide := vel - n * vn
		old_pos[i] = pos[i] - slide * FLOOR_FRICTION


func _landing_impulse(center: Vector3) -> void:
	if not player.is_on_floor():
		fall_speed = maxf(fall_speed, -player.velocity.y)
		was_on_floor = false
		return
	if not was_on_floor:
		var kick: float = clampf(fall_speed * KICK_FACTOR, 0.0, KICK_MAX)
		for i in POINT_COUNT:
			if pos[i].y < center.y:
				old_pos[i].y = pos[i].y - kick
		fall_speed = 0.0
	was_on_floor = true


func _push_ring(center: Vector3) -> void:
	var ring_local := PackedVector3Array()
	ring_local.resize(POINT_COUNT)
	var min_y := 0.0
	var max_y := 0.0
	var min_x := 0.0
	var max_x := 0.0
	for i in POINT_COUNT:
		var p := pos[i] - center
		p.z = 0.0
		ring_local[i] = p
		if i == 0 or p.y < min_y: min_y = p.y
		if i == 0 or p.y > max_y: max_y = p.y
		if i == 0 or p.x < min_x: min_x = p.x
		if i == 0 or p.x > max_x: max_x = p.x
	blob_mat.set_shader_parameter("ring", ring_local)

	# VOLUMEN-TIEFE: z gleicht Breite UND Höhe aus (Ruhe-Maß = 1.0).
	# Flach & breit am Boden -> dicker; gestreckt in der Luft -> dünner.
	# (Vorher reagierte z nur auf die Höhe -> Zylinder-Look beim Wachsen.)
	var width: float = maxf(max_x - min_x, 0.2)
	var height: float = maxf(max_y - min_y, 0.2)
	blob_mat.set_shader_parameter("z_scale", clampf(1.0 / (width * height), 0.6, 1.6))


func _setup_debug() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.05
	sphere.height = 0.1
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.2, 0.2)
	for i in POINT_COUNT:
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
	for i in POINT_COUNT:
		debug_points[i].global_position = pos[i]
	var im: ImmediateMesh = debug_lines.mesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in POINT_COUNT:
		im.surface_add_vertex(debug_lines.to_local(pos[i]))
	im.surface_add_vertex(debug_lines.to_local(pos[0]))
	im.surface_end()
