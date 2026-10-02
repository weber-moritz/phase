extends CharacterBody3D

enum State { LIQUID, GAS, SOLID }

var state := State.LIQUID
var params := {}

# ── TEMPERATUR-SYSTEM ──────────────────────────────────────────────
# 0 = eiskalt .. 100 = siedend. Der ZUSTAND folgt der Temperatur:
#     < 25  = SOLID,  25-75 = LIQUID,  > 75 = GAS
# Alles driftet laufend Richtung Neutral (50). Das Drift-Tempo IST das
# Zustands-Budget: volle 100 nach einer Heiß-Zone -> bei 75 zurück zu
# Wasser = ca. 30s Gas. TEMP_DRIFT anpassen = Budget anpassen.
var temperature := 50.0

const TEMP_SOLID := 25.0     # darunter friert der Blob
const TEMP_GAS := 75.0       # darüber verdampft er
const TEMP_NEUTRAL := 50.0   # Wohin alles abdriftet
const TEMP_DRIFT := 0.8      # Grad/s Richtung Neutral (~30s Zustands-Budget)
const TEMP_MOVE_HEAT := 0.04 # Grad/s pro Einheit Laufgeschwindigkeit
# TODO Kampf: pro Treffer add_temperature(2.0) o.ä. aufrufen.

# ── VERSCHMUTZUNG ──────────────────────────────────────────────
# 0 = klares Wasser, 100 = komplett dreckig -> Kaputt.
# Gleiche Architektur wie Temperatur: ein Wert, viele Schreiber.
# Dreckquellen (Zonen, Gegner, Umgebung) rufen add_pollution() auf.
# Reinigen kommt später über saubere Zonen/Mechaniken (clean()).
var pollution := 0.0
const POLLUTION_MAX := 100.0

# ── CHECKPOINT ──────────────────────────────────────────────
var checkpoint: Vector3

# static = gehört zur KLASSE, nicht zur Instanz → überlebt Szenen-Reloads.
# saved_level scoping: Checkpoint gilt nur für das Level, in dem er
# gesetzt wurde. Anderes Level → Reset auf Start-Spawn.
static var saved_checkpoint: Vector3
static var saved_level := ""

var coyote_timer := 0.0
var jump_buffer := 0.0
var launch_velocity := 0.0

const LIQUID_PARAMS := {"speed": 6.0, "accel": 40.0, "decel": 10.0, "air_decel": 5.0, "gravity": 15.0, "fall_mult": 1.8, "apex_mult": 0.8, "jump_velocity": 12.0}
const GAS_PARAMS := {"speed": 5.0, "accel": 25.0, "decel": 10.0, "air_decel": 10.0, "gravity": 0.0}
const SOLID_PARAMS := {"speed": 5.0, "accel": 40.0, "decel": 3.0, "air_decel": 2.0, "gravity": 18.0, "fall_mult": 1.6, "jump_velocity": 9}

const JUMP_CUT := 0.5
const COYOTE_TIME := 0.1
const JUMP_BUFFER := 0.12
const APEX_RATIO := 0.1

# ── TOD & RESPAWN ──────────────────────────────────────────────
# Sterben = Freeze, dann kompletter Level-Restart (Reload).
# Der Checkpoint überlebt im Statischen → Start am letzten Spawn.
const RESPAWN_DELAY := 0.5   # Freeze-Sekunden vor dem Restart
var _dying := false

const DEBUG_CHANGE_PHASE := false
const DEBUG_DIE := true
const DEBUG_POLLUTION := false  # Test-Dreck: Blob crept nach 50s garantiert

func _ready() -> void:
	var level_path := get_tree().current_scene.scene_file_path
	if saved_level != level_path:
		# Erstes Betreten dieses Levels (oder neues Level):
		# Checkpoint zurücksetzen, Start-Spawn = platzierte Position.
		saved_level = level_path
		checkpoint = global_position
		saved_checkpoint = checkpoint
	else:
		# Restart desselben Levels (nach Tod / debug_2):
		# Start am letzten Checkpoint.
		checkpoint = saved_checkpoint
		global_position = checkpoint
	_set_state(State.LIQUID)

func _physics_process(delta: float) -> void:
	if DEBUG_POLLUTION:
		add_pollution(2.0 * delta)

	if DEBUG_DIE:
		if Input.is_action_just_pressed("debug_1"):
			die()
		if Input.is_action_just_pressed("debug_2"):
			get_tree().reload_current_scene()

	# ── State-Wechsel (Debug: 1/2/3 setzen die Temperatur passend) ──
	if DEBUG_CHANGE_PHASE:
		if Input.is_action_just_pressed("debug_1"):
			temperature = TEMP_NEUTRAL
		if Input.is_action_just_pressed("debug_2"):
			temperature = 100.0
		if Input.is_action_just_pressed("debug_3"):
			temperature = 0.0

	# Checkpoint durchreichen: Stationen schreiben player.checkpoint,
	# hier wird er ins Statische gespiegelt → überlebt den Reload.
	saved_checkpoint = checkpoint

	_apply_temperature(delta)

	# ── Vertikal ──────────────────────────────────────────
	if state == State.GAS:
		var fly_input := Input.get_axis("move_down", "move_up")
		var fly_rate: float = params["accel"] if fly_input != 0.0 else params["decel"]
		velocity.y = move_toward(velocity.y, fly_input * params["speed"], fly_rate * delta)
	else:
		if is_on_floor():
			coyote_timer = COYOTE_TIME
		else:
			coyote_timer = maxf(coyote_timer - delta, 0.0)

		if Input.is_action_just_pressed("jump"):
			jump_buffer = JUMP_BUFFER
		else:
			jump_buffer = maxf(jump_buffer - delta, 0.0)

		if not is_on_floor():
			var g: float = params["gravity"]
			if velocity.y < 0.0:
				g *= params["fall_mult"]
			elif absf(velocity.y) < launch_velocity * APEX_RATIO:
				g *= params.get("apex_mult", 1.0)
			velocity.y -= g * delta

		if jump_buffer > 0.0 and coyote_timer > 0.0:
			velocity.y = params["jump_velocity"]
			if not Input.is_action_pressed("jump"):
				velocity.y *= JUMP_CUT
			launch_velocity = velocity.y
			jump_buffer = 0.0
			coyote_timer = 0.0

		if Input.is_action_just_released("jump") and velocity.y > 0.0:
			velocity.y *= JUMP_CUT
			launch_velocity *= JUMP_CUT

	# ── Horizontal ─────────────────────────────────────────
	var direction := Input.get_axis("move_left", "move_right")
	var target: float = direction * params["speed"]

	var rate: float
	if direction != 0.0:
		rate = params["accel"]
	elif is_on_floor():
		rate = params["decel"]
	else:
		rate = params["air_decel"]

	velocity.x = move_toward(velocity.x, target, rate * delta)

	# ── IMPACT-REPORT ──────────────────────────────────────
	# Geschwindigkeit VOR move_and_slide festhalten – das ist die echte
	# Anprall-Geschwindigkeit (nach der Kollision ist sie genullt).
	# Alles, was wir dieses Frame getroffen haben, kriegt on_impact()
	# gerufen – brüchige Plattformen (und später alles Mögliche)
	# lauschen darauf.
	var pre_velocity := velocity
	move_and_slide()
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var hit_node := col.get_collider()
		if hit_node and hit_node.has_method("on_impact"):
			hit_node.on_impact(state, pre_velocity, col.get_normal())


func add_temperature(amount: float) -> void:
	# ÖFFENTLICHER EINGRIFFSPUNKT. Temperatur-Zonen rufen das jeden Frame
	# auf (add_temperature(rate * delta)), Kampf/Treffer genauso.
	temperature = clampf(temperature + amount, 0.0, 100.0)


func add_pollution(amount: float) -> void:
	# ÖFFENTLICHER EINGRIFFSPUNKT für alle Dreck-Quellen.
	pollution = clampf(pollution + amount, 0.0, POLLUTION_MAX)
	if pollution >= POLLUTION_MAX:
		die()


func clean(amount: float) -> void:
	# ÖFFENTLICHER EINGRIFFSPUNKT für spätere Wasch-Mechaniken
	# (Klarwasser-Zonen, Regentropfen, Checkpoints).
	pollution = clampf(pollution - amount, 0.0, POLLUTION_MAX)


func die() -> void:
	# Guard: Todes-Quellen (Wasser, Pollution, später mehr) rufen das
	# theoretisch jeden Frame – einmal sterben reicht.
	if _dying:
		return
	_dying = true
	# 💀 Juice-Hook: Todes-Sound / Screen-Tint / Fizz
	# (Audio-Player braucht später Process Mode "Always", sonst friert er mit ein)
	get_tree().paused = true
	get_tree().create_timer(RESPAWN_DELAY, true).timeout.connect(_respawn)


func _respawn() -> void:
	# Restart: alles frisch (Pollution, Temperatur, Velocity, Puzzle).
	# _ready() setzt uns danach an den letzten Checkpoint.
	get_tree().paused = false
	get_tree().reload_current_scene()


func _apply_temperature(delta: float) -> void:
	# 1) Drift Richtung Neutral – das ist das "Abkühlen" über Zeit.
	temperature = move_toward(temperature, TEMP_NEUTRAL, TEMP_DRIFT * delta)
	# 2) Reibung: Laufen wärmt den Blob.
	temperature = minf(temperature + absf(velocity.x) * TEMP_MOVE_HEAT * delta, 100.0)
	# 3) Zustands-Bänder: Wechsel nur, wenn die Grenze wirklich über-
	#    schritten wurde (kein Flattern, da Drift weiter in dieselbe
	#    Richtung läuft).
	if temperature <= TEMP_SOLID and state != State.SOLID:
		_set_state(State.SOLID)
	elif temperature >= TEMP_GAS and state != State.GAS:
		_set_state(State.GAS)
	elif temperature > TEMP_SOLID and temperature < TEMP_GAS and state != State.LIQUID:
		_set_state(State.LIQUID)


func _set_state(new_state: State) -> void:
	state = new_state
	set_collision_mask_value(2, state == State.SOLID)

	# ── Params ─────────────────────────────────────────────
	match state:
		State.LIQUID: params = LIQUID_PARAMS
		State.GAS:    params = GAS_PARAMS
		State.SOLID:  params = SOLID_PARAMS

	# ── Tint ───────────────────────────────────────────────
	match state:
		State.LIQUID: $Sprite3D.modulate = Color(0.3, 0.5, 1.0)
		State.GAS:    $Sprite3D.modulate = Color(0.7, 0.85, 1.0, 0.6)
		State.SOLID:  $Sprite3D.modulate = Color(1.0, 1.0, 1.0)
