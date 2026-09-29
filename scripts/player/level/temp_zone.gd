@tool
extends Area3D

## Temperatur-Zone, beliebig skalierbar:
##   - Erwärmt/kühlt jeden Körper MIT add_temperature()-Methode (den Player),
##     solange er drin ist – kontinuierlich, nicht instant.
##   - heat_rate bestimmt die Wirkung: 20°/s heißt, ein Zustandswechsel
##     (25° Bandbreite) braucht ~1.3s Verweildauer. Schnelles Durchrennen
##     wärmt nur teilweise – mehrere Durchgänge summieren sich.
##   - Die sichtbare Zone (ROT = Heat, BLAU = Cool) ist ein Sklave des
##     Colliders: wird automatisch erzeugt, folgt live in Größe und Position.
##
## Zustands-Logik wohnt IM PLAYER (Temperatur-Bänder) – die Zone schaltet
## nichts selbst, sie macht nur heiß/kalt.

enum Kind { HEAT, COOL }

@export var kind: Kind = Kind.HEAT:
	set(v):
		kind = v
		_apply_zone_style()   # Farbe sofort mitwechseln (auch im Editor)

@export_range(0.0, 1.0, 0.01) var zone_alpha := 0.14:
	set(v):
		zone_alpha = v
		_apply_zone_style()

@export_range(0.0, 60.0, 0.5) var heat_rate := 20.0:
	set(v):
		heat_rate = maxf(v, 0.0)

const HEAT_COLOR := Color(1.0, 0.22, 0.08)
const COOL_COLOR := Color(0.2, 0.55, 1.0)

var _visual: MeshInstance3D
var _inside: Array[Node3D] = []


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_build_visual()


func _process(_delta: float) -> void:
	# Box folgt dem Collider live – auch beim Skalieren im Editor.
	_sync_visual()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	# Kontinuierliche Wirkung auf alle Körper drin (meist: der Player).
	var amount: float = heat_rate * delta
	if kind == Kind.COOL:
		amount = -amount
	for b in _inside:
		if is_instance_valid(b) and b.has_method("add_temperature"):
			b.add_temperature(amount)


func _on_body_entered(body: Node3D) -> void:
	if not _inside.has(body):
		_inside.append(body)


func _on_body_exited(body: Node3D) -> void:
	_inside.erase(body)


func _find_collider() -> CollisionShape3D:
	for c in get_children():
		if c is CollisionShape3D:
			return c
	return null


func _build_visual() -> void:
	# Visual wiederverwenden, falls vorhanden (Szenen-Instanzen!).
	_visual = get_node_or_null("zone_visual") as MeshInstance3D
	if _visual == null:
		_visual = MeshInstance3D.new()
		_visual.name = "zone_visual"
		_visual.mesh = BoxMesh.new()
		_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_visual)
		if Engine.is_editor_hint():
			_visual.owner = null   # Editor-Node NICHT in die Szene speichern
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	_visual.material_override = mat
	_apply_zone_style()


func _apply_zone_style() -> void:
	if _visual == null or Engine.is_editor_hint() and not is_inside_tree():
		return
	var mat := _visual.material_override as StandardMaterial3D
	if mat == null:
		return
	var col := HEAT_COLOR if kind == Kind.HEAT else COOL_COLOR
	mat.albedo_color = Color(col.r, col.g, col.b, zone_alpha)
	mat.emission = Color(col.r, col.g, col.b)
	mat.emission_energy_multiplier = 0.35   # sanft leuchten statt Neon


func _sync_visual() -> void:
	if _visual == null:
		return
	var col := _find_collider()
	if col == null:
		return
	var box := col.shape as BoxShape3D
	if box == null:
		return   # nur Boxen synchronisiert
	# Effektive Größe = Shape-Größe * Node-Skalierung (beide Workflows).
	(_visual.mesh as BoxMesh).size = box.size * col.scale
	_visual.position = col.position
	_visual.visible = col.visible
