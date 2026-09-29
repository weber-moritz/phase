class_name VerletRing
extends RefCounted

## Reine Verlet-Physik: Ring-Punkte + Kern.
## Kennt weder Player noch Input noch States – alles kommt als Parameter.
## Besitzt seine Arrays selbst (kein Copy-on-Write-Problem).

var point_count := 16
var pos := PackedVector3Array()
var old_pos := PackedVector3Array()
var core := Vector3.ZERO
var core_old := Vector3.ZERO

# Abgeleitete Maße: JE FRAME aus p.ring_radius neu berechnet (Review-Regel #2)
var edge_length := 0.0
var diag_length := 0.0
var target_area := 0.0

# TATSÄCHLICH gemessene Ringfläche (nach solve_area) –
# der Controller lernt daraus die Gas-Dichte (Quetschung).
var current_area := 0.0

# Ausgabe für den Controller (build_output)
var ring_local := PackedVector3Array()
var out_width := 1.0
var out_height := 1.0


func setup(count: int) -> void:
	point_count = count
	pos.resize(point_count)
	old_pos.resize(point_count)


func derive_measures(p: BodyProfile) -> void:
	# Nur ring_radius ist "echt" – Kanten/Diagonalen/Fläche sind abgeleitet.
	edge_length = 2.0 * p.ring_radius * sin(PI / point_count)
	diag_length = 2.0 * p.ring_radius * sin(TAU / point_count)
	# Würfel-Silhouette braucht mehr Umfang UND Fläche als der Kreis
	# (Squircle ~1.12x Umfang, ~1.18x Fläche). Ohne das ziehen die
	# Kanten- und Flächen-Federn die Ecken zurück in den Kreis.
	var factor := lerpf(1.0, 1.12, p.squareness)
	edge_length *= factor
	diag_length *= factor
	target_area = 0.5 * point_count * p.ring_radius * p.ring_radius * sin(TAU / point_count)
	target_area *= lerpf(1.0, 1.18, p.squareness)
	current_area = target_area


func reset(center: Vector3, p: BodyProfile) -> void:
	derive_measures(p)
	for i in point_count:
		var a := -PI + i * TAU / point_count
		pos[i] = center + Vector3(cos(a), sin(a), 0.0) * p.ring_radius
		old_pos[i] = pos[i]
	core = center
	core_old = center


func teleport(center: Vector3, p: BodyProfile) -> void:
	reset(center, p)


func update_core(center: Vector3, input_dir: Vector2, p: BodyProfile) -> void:
	# Kern-Ziel: Spielermitte + core_bias (Gas: Kern-Anker über der Mitte, Review #7)
	# + Input-Richtung * LOOKAHEAD. Ohne Input ruht der Kern im Bias-Punkt.
	var target := center + p.core_bias
	if input_dir.length() > 0.1:
		target += Vector3(input_dir.x, input_dir.y, 0.0).normalized() * p.core_lookahead

	var vel := (core - core_old) * p.core_damping
	# Review-Merge #8: dauerhafter Kern-Speed-Cap gegen Übergangs-Zucken
	var vl := vel.length()
	if vl > p.core_max_speed:
		vel = vel / vl * p.core_max_speed
	core_old = core
	core += vel + (target - core) * p.core_stiffness


func advect(disp: Vector3, p: BodyProfile) -> void:
	# Spieler-Bewegung auf pos voll, auf old_pos × adv_trail
	for i in point_count:
		pos[i] += disp
		old_pos[i] += disp * p.adv_trail
	core += disp
	core_old += disp


func integrate(delta: float, push_dir: Vector2, p: BodyProfile) -> void:
	# push_dir: x = links/rechts (wie immer), y = hoch/runter (Gas: push_vertical > 0).
	# Bei flüssig ist push_dir.y immer 0 -> identisches Verhalten wie vorher.
	var g := -p.gravity * delta * delta
	var pf := push_dir * p.push_strength * delta * delta
	for i in point_count:
		var vel := (pos[i] - old_pos[i]) * p.damping
		# ANTI-ZERREISSEN: kein Punkt bewegt sich je mehr als max_step pro Frame
		var vl := vel.length()
		if vl > p.max_step:
			vel = vel / vl * p.max_step
		old_pos[i] = pos[i]
		pos[i] += vel + Vector3(pf.x, pf.y + g, 0.0)


func solve_constraints(p: BodyProfile) -> void:
	for i in point_count:
		# Nachbar-Constraint: die "Haut"
		var j := (i + 1) % point_count
		var d := pos[j] - pos[i]
		var dist := d.length()
		if dist > 0.0001:
			var err := (dist - edge_length) / dist * p.stiffness_edge * 0.5
			pos[i] += d * err
			pos[j] -= d * err

		# Diagonal-Strebe (i, i+2): Anti-Einknicken/-Zerreißen
		var k := (i + 2) % point_count
		var dd := pos[k] - pos[i]
		var ddist := dd.length()
		if ddist > 0.0001:
			var derr := (ddist - diag_length) / ddist * p.stiffness_diag * 0.5
			pos[i] += dd * derr
			pos[k] -= dd * derr

		# Form-Bremse: Anker ist der KERN.
		# squareness = 0 -> Kreis-Zielradius, exakt altes Verhalten (nur Bremse).
		# > 0 -> Squircle-Zielradius, rein UND raus (Würfel-Silhouette).
		var c := core - pos[i]
		var cdist := c.length()
		if cdist > 0.0001:
			var rad := _shape_radius(p, c / cdist)
			var cerr := (cdist - rad) / cdist * p.stiffness_center
			if p.squareness > 0.0:
				pos[i] += c * cerr
			elif cdist > rad:
				pos[i] += c * cerr

			# ANTI-ROLL für ALLE Zustände: tangentialer Zug zum festen Winkel-Platz.
			# Das Mesh rotiert nie mit -> der Ring darf also auch nicht rollen.
			# Rein tangential (keine radiale Komponente!). EIGENER Parameter
			# anti_roll – entkoppelt von stiffness_center: Gas darf formlos
			# bleiben (center = 0) OHNE zu raupen/rollen.
			var theta := -PI + TAU * i / point_count
			var idir := Vector3(cos(theta), sin(theta), 0.0)
			var ideal := core + idir * _shape_radius(p, idir)
			var corr := ideal - pos[i]
			var tangent := Vector3(-c.y, c.x, 0.0) / cdist
			pos[i] += tangent * corr.dot(tangent) * p.anti_roll

		# Explosions-Sicherung (Invariante: max_dist >= 1.15 * ring_radius)
		# WEICH statt hart: Der Überschuss wird nur ANTEILIG abgebaut –
		# der Punkt wird elastisch zurückgebremst, nicht zum Kern GESNAPPT.
		# (Hartes Klemmen erzeugte beim großen weichen Gas sichtbare Rucke
		# Richtung Kern, sobald Punkte an Wänden auseinanderströmten.)
		var off := pos[i] - core
		var olen := off.length()
		if olen > p.max_dist:
			var excess := olen - p.max_dist
			pos[i] = core + off / olen * (olen - excess * 0.3)

	# ── Anti-Selbstüberschneidung (Gas): Nicht-Nachbarn drängen sich weg ──
	# Verhindert, dass der Ring IN SICH FALTE, ohne Kreis-Form zu erzwingen.
	# Nachbarn (±1) und Diagonalen (±2) sind ausgenommen – die machen die Springs.
	if p.self_min_dist > 0.0:
		for i in point_count:
			for j in range(i + 2, point_count):
				var gap := j - i
				if gap >= point_count - 2:
					continue   # Wrap-Nachbarn/Diagonale am Ring-Ende
				var d := pos[j] - pos[i]
				var dist := d.length()
				if dist < p.self_min_dist and dist > 0.0001:
					var corr := (p.self_min_dist - dist) * 0.5
					var dir := d / dist
					pos[i] -= dir * corr
					pos[j] += dir * corr


func _shape_radius(p: BodyProfile, dir: Vector3) -> float:
	# Ziel-Abstand vom Kern je Richtung. squareness mischt Kreis und Squircle
	# (x^4 + y^4 = ring_radius^4): Kantenmitten bleiben bei ring_radius,
	# die "Ecken" (45°) ragen bis 1.19 * ring_radius raus.
	# WICHTIG: bei squareness > 0 muss max_dist >= 1.2 * ring_radius sein!
	if p.squareness <= 0.0:
		return p.ring_radius
	var q := pow(pow(abs(dir.x), 4.0) + pow(abs(dir.y), 4.0), 0.25)
	var squircle := p.ring_radius / maxf(q, 0.0001)
	return lerpf(p.ring_radius, squircle, p.squareness)


func solve_area(p: BodyProfile) -> void:
	# Schuhband-Fläche vs. 16-Eck-Zielfläche (NICHT PI*r²!)
	var a := 0.0
	for i in point_count:
		var j := (i + 1) % point_count
		a += pos[i].x * pos[j].y - pos[j].x * pos[i].y
	a = absf(a) * 0.5
	current_area = a   # Messwert fürs Gas-Feed (vor dem Early-Return!)

	var deficit := (target_area - a) / target_area * p.stiffness_area
	if absf(deficit) < 0.001:
		return
	for i in point_count:
		var j := (i + 1) % point_count
		var ex := pos[j].x - pos[i].x
		var ey := pos[j].y - pos[i].y
		var el := sqrt(ex * ex + ey * ey)
		if el < 0.0001:
			continue
		var nx := ey / el * deficit * 0.5
		var ny := -ex / el * deficit * 0.5
		pos[i] += Vector3(nx, ny, 0.0)
		pos[j] += Vector3(nx, ny, 0.0)


func solve_collisions(space_state: PhysicsDirectSpaceState3D, player_rid: RID, p: BodyProfile, center: Vector3) -> void:
	for i in point_count:
		if p.radial_collide:
			# GAS-Modus: Strahl vom Spielerzentrum zum Punkt.
			# Das Zentrum ist dank des kleinen Gas-Colliders IMMER wandfrei –
			# deshalb findet dieser Strahl auch Punkte, die schon IN einer
			# Wand stecken. (Der alte Vorwärts-Strahl war dort blind: advect
			# zieht pos UND old_pos gemeinsam in die Wand, der Strahl lag
			# komplett im Wandinneren -> kein Treffer -> Punkt blieb drin.)
			var radial := PhysicsRayQueryParameters3D.create(center, pos[i])
			radial.exclude = [player_rid]
			var radial_hit := space_state.intersect_ray(radial)
			if radial_hit:
				_snap_to_surface(i, radial_hit, p)
			continue

		# FLÜSSIG-Modus: unverändert (Regression-Schutz).
		if pos[i] == old_pos[i]:
			continue
		var query := PhysicsRayQueryParameters3D.create(old_pos[i], pos[i])
		query.exclude = [player_rid]
		var hit := space_state.intersect_ray(query)
		if not hit:
			continue
		_snap_to_surface(i, hit, p)


func _snap_to_surface(i: int, hit: Dictionary, p: BodyProfile) -> void:
	# Gemeinsame Auflösung eines Treffers für beide Modi:
	# Punkt auf Wandfläche + margin, Normalen-Anteil der Bewegung killen,
	# Tangential-Anteil mit floor_friction behalten (gleiten statt kleben).
	var n: Vector3 = hit.normal
	var vel := pos[i] - old_pos[i]
	pos[i] = hit.position + n * p.margin
	var vn := vel.dot(n)
	var slide := vel - n * vn
	old_pos[i] = pos[i] - slide * p.floor_friction


func apply_landing_kick(center: Vector3, kick: float) -> void:
	for i in point_count:
		if pos[i].y < center.y:
			old_pos[i].y = pos[i].y - kick


func build_output(center: Vector3) -> void:
	# Ring relativ zum Spielerzentrum + Bounding-Box (für Uniforms)
	ring_local.resize(point_count)
	var min_y := 0.0
	var max_y := 0.0
	var min_x := 0.0
	var max_x := 0.0
	for i in point_count:
		var pt := pos[i] - center
		pt.z = 0.0
		ring_local[i] = pt
		if i == 0 or pt.y < min_y: min_y = pt.y
		if i == 0 or pt.y > max_y: max_y = pt.y
		if i == 0 or pt.x < min_x: min_x = pt.x
		if i == 0 or pt.x > max_x: max_x = pt.x
	out_width = maxf(max_x - min_x, 0.2)
	out_height = maxf(max_y - min_y, 0.2)
