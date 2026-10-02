@tool
extends MeshInstance3D

## SUBDIVCUBE: Prozedural unterteilter Würfel — wellenfähig für den
## Toxic-Shader. Inspector: resolution & size, Mesh wird live gebaut.

@export_range(2, 40, 1) var resolution := 12 : set = _set_resolution
@export var size := Vector3(2.0, 2.0, 2.0) : set = _set_size

func _ready() -> void:
	_rebuild()

func _set_resolution(v: int) -> void:
	resolution = v
	_rebuild()

func _set_size(v: Vector3) -> void:
	size = v
	_rebuild()

func _rebuild() -> void:
	mesh = _build_cube()

func _build_cube() -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var half := size * 0.5
	# (Normal, U, V) je Seite — U × V = N
	var faces := [
		[Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)],
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)],
	]
	for f in faces:
		var n: Vector3 = f[0]
		var u_ax: Vector3 = f[1]
		var v_ax: Vector3 = f[2]
		var base := verts.size()
		for j in resolution + 1:
			for i in resolution + 1:
				var fu := float(i) / resolution - 0.5
				var fv := float(j) / resolution - 0.5
				verts.append(n * half + u_ax * (fu * size) + v_ax * (fv * size))
				norms.append(n)
				uvs.append(Vector2(float(i) / resolution, float(j) / resolution))
		for j in resolution:
			for i in resolution:
				var a := base + j * (resolution + 1) + i
				# gedrehte Winding → Frontfaces zeigen nach außen
				indices.append_array([a, a + resolution + 1, a + 1, \
					a + resolution + 1, a + resolution + 2, a + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am
