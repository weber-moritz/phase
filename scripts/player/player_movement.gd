extends CharacterBody3D

enum State { LIQUID, GAS, SOLID }

var state := State.LIQUID
var params := {}

var coyote_timer := 0.0
var jump_buffer := 0.0
var launch_velocity := 0.0

const LIQUID_PARAMS := {"speed": 6.0, "accel": 40.0, "decel": 10.0, "air_decel": 5.0, "gravity": 15.0, "fall_mult": 1.8, "apex_mult": 0.5, "jump_velocity": 12.0}
const GAS_PARAMS := {"speed": 5.0, "accel": 25.0, "decel": 10.0, "air_decel": 10.0, "gravity": 0.0}
const SOLID_PARAMS := {"speed": 5.0, "accel": 40.0, "decel": 5.0, "air_decel": 2.0, "gravity": 18.0, "fall_mult": 1.6, "jump_velocity": 8.5}

const JUMP_CUT := 0.5
const COYOTE_TIME := 0.1
const JUMP_BUFFER := 0.12
const APEX_RATIO := 0.1


func _ready() -> void:
	_set_state(State.LIQUID)


func _physics_process(delta: float) -> void:
	# ── State-Wechsel (Debug: 1/2/3) ─────────────────────
	if Input.is_action_just_pressed("debug_1"):
		_set_state(State.LIQUID)
	if Input.is_action_just_pressed("debug_2"):
		_set_state(State.GAS)
	if Input.is_action_just_pressed("debug_3"):
		_set_state(State.SOLID)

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

		if Input.is_action_just_pressed("move_up"):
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
			if not Input.is_action_pressed("move_up"):
				velocity.y *= JUMP_CUT
			launch_velocity = velocity.y
			jump_buffer = 0.0
			coyote_timer = 0.0

		if Input.is_action_just_released("move_up") and velocity.y > 0.0:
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

	move_and_slide()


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
